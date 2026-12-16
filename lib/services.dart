import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'lang.dart';

/// Switches content, progress, voice, translator and the daily call to another language.
Future<void> switchLanguage(Lang to) async {
  await Content.i.load(to); // first, so no screen ever sees new progress with old words
  Store.i.setLang(to.code);
  Translator.i.reset();
  await Voice.i.useLanguage();
  await CallAlarm.i.schedule();
}

// ───────────────────────── Voice: TTS + STT ─────────────────────────

class Voice {
  static final Voice i = Voice._();
  Voice._();

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();
  bool _sttReady = false;
  List<LocaleName> _locales = [];
  List<Map<String, String>> voices = []; // of the active language
  final ValueNotifier<bool> speaking = ValueNotifier(false);

  Future<void> init() async {
    await _tts.awaitSpeakCompletion(true);
    if (Platform.isIOS) await _tts.setSharedInstance(true);
    _tts.setStartHandler(() => speaking.value = true);
    _tts.setCompletionHandler(() => speaking.value = false);
    _tts.setCancelHandler(() => speaking.value = false);
    _tts.setErrorHandler((_) => speaking.value = false);
    await useLanguage();
  }

  Future<void> useLanguage() async {
    await _tts.stop();
    await _tts.setLanguage(lang.tts);
    voices = [];
    try {
      final all = await _tts.getVoices as List? ?? [];
      voices = [
        for (final v in all)
          if ('${v['locale']}'.toLowerCase().startsWith(lang.code)) {'name': '${v['name']}', 'locale': '${v['locale']}'}
      ];
      voices.sort((a, b) => a['name']!.compareTo(b['name']!));
    } catch (_) {}
    await applyVoice();
  }

  Future<void> applyVoice() async {
    final name = Store.i.voiceName;
    final v = voices.where((v) => v['name'] == name).firstOrNull ??
        voices.where((v) => v['locale']!.toLowerCase().contains(lang.tts.toLowerCase()) && !v['name']!.contains('network')).firstOrNull;
    if (v != null) await _tts.setVoice(v);
  }

  String get _sttLocale {
    final want = lang.tts.replaceAll('-', '_');
    String norm(LocaleName l) => l.localeId.toLowerCase().replaceAll('-', '_');
    return (_locales.where((l) => norm(l) == want.toLowerCase()).firstOrNull ??
                _locales.where((l) => norm(l).startsWith(lang.code)).firstOrNull)
            ?.localeId ??
        want;
  }

  /// Rate 0.5 is natural speed on Android and iOS.
  Future<void> say(String text, {double? speed}) async {
    await _tts.stop();
    // Speech recognition changes the audio session; without this iOS can play through the earpiece.
    if (Platform.isIOS) {
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playAndRecord,
          [IosTextToSpeechAudioCategoryOptions.defaultToSpeaker, IosTextToSpeechAudioCategoryOptions.allowBluetooth]);
    }
    await _tts.setSpeechRate((0.5 * (speed ?? Store.i.speed)).clamp(0.1, 1.0));
    await _tts.speak(text);
  }

  Future<void> stop() async {
    await _tts.stop();
    speaking.value = false;
  }

  Future<bool> ensureMic() async {
    if (!(await Permission.microphone.request()).isGranted) return false;
    if (!_sttReady) {
      _sttReady = await _stt.initialize(onError: (_) {}, onStatus: (_) {});
      if (_sttReady) _locales = await _stt.locales();
    }
    return _sttReady;
  }

  /// Listens once in the active language. Calls [onPartial] while the learner talks and
  /// completes with the final transcript ('' if nothing was understood).
  Future<String> listen({void Function(String)? onPartial, void Function(double)? onLevel}) async {
    if (!await ensureMic()) return '';
    await stop();
    final done = Completer<String>();
    var last = '';
    void finish() {
      if (!done.isCompleted) done.complete(last);
    }

    _stt.statusListener = (s) {
      if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) {
        Future.delayed(const Duration(milliseconds: 300), finish);
      }
    };
    _stt.errorListener = (_) => finish();
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        last = r.recognizedWords;
        onPartial?.call(last);
        if (r.finalResult) finish();
      },
      onSoundLevelChange: onLevel,
      listenOptions: SpeechListenOptions(
        localeId: _sttLocale,
        partialResults: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 3),
        listenFor: const Duration(seconds: 40),
        cancelOnError: true,
      ),
    );
    return done.future;
  }

  Future<void> stopListening() => _stt.stop();
  Future<void> cancelListening() => _stt.cancel();
}

// ───────────────────────── On-device translation to and from English ─────────────────────────

class Translator {
  static final Translator i = Translator._();
  Translator._();

  final _mgr = OnDeviceTranslatorModelManager();
  final _translators = <String, OnDeviceTranslator>{};
  final ValueNotifier<String> status = ValueNotifier('unknown'); // unknown|missing|downloading|ready|error

  TranslateLanguage get _target => lang == Lang.ja ? TranslateLanguage.japanese : TranslateLanguage.german;

  OnDeviceTranslator _make(TranslateLanguage from, TranslateLanguage to) => _translators.putIfAbsent(
      '${from.bcpCode}-${to.bcpCode}', () => OnDeviceTranslator(sourceLanguage: from, targetLanguage: to));

  void reset() => status.value = 'unknown';

  Future<bool> ready() async {
    final ok = await _mgr.isModelDownloaded(_target.bcpCode);
    status.value = ok ? 'ready' : 'missing';
    return ok;
  }

  Future<bool> download() async {
    status.value = 'downloading';
    try {
      final ok = await _mgr.downloadModel(_target.bcpCode, isWifiRequired: false);
      status.value = ok ? 'ready' : 'error';
      return ok;
    } catch (_) {
      status.value = 'error';
      return false;
    }
  }

  /// English into the language being learned.
  Future<String> fromEnglish(String english) async {
    if (status.value != 'ready' && !await ready()) {
      if (!await download()) throw Exception(tr('Übersetzungsmodell konnte nicht geladen werden', 'Could not download the translation model'));
    }
    return _make(TranslateLanguage.english, _target).translateText(english.trim());
  }

  /// Subtitles for lines the caller improvises (no-throw; null if unavailable).
  Future<String?> toEnglish(String text) async {
    try {
      if (status.value != 'ready' && !await ready()) return null;
      return await _make(_target, TranslateLanguage.english).translateText(text.trim());
    } catch (_) {
      return null;
    }
  }
}

// ───────────────────────── Daily 19:00 "incoming call" ─────────────────────────

typedef CallTap = void Function(bool answeredDirectly);

class CallAlarm {
  static final CallAlarm i = CallAlarm._();
  CallAlarm._();

  static const _id = 1900;
  final plugin = FlutterLocalNotificationsPlugin();
  CallTap? onTap;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Returns true when the app was cold-started by the call notification.
  Future<bool> init() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {}
    await plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@drawable/ic_notification'),
        iOS: DarwinInitializationSettings(
          // Asked later by requestPermissions, like on Android.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory('call', actions: [
              DarwinNotificationAction.plain('decline', tr('Ablehnen', 'Decline')),
              DarwinNotificationAction.plain('answer', tr('Annehmen', 'Answer'),
                  options: {DarwinNotificationActionOption.foreground}),
            ]),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.actionId == 'decline') return;
        onTap?.call(r.actionId == 'answer');
      },
    );
    final launch = await plugin.getNotificationAppLaunchDetails();
    return (launch?.didNotificationLaunchApp ?? false) && launch?.notificationResponse?.actionId != 'decline';
  }

  Future<void> requestPermissions() async {
    await plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, sound: true);
    await _android?.requestNotificationsPermission();
    if (!(await _android?.canScheduleExactNotifications() ?? true)) {
      await _android?.requestExactAlarmsPermission();
    }
    await _android?.requestFullScreenIntentPermission();
  }

  NotificationDetails get _details => NotificationDetails(
        iOS: const DarwinNotificationDetails(categoryIdentifier: 'call', presentSound: true),
        android: AndroidNotificationDetails(
          'anruf_call_v1',
          tr('Täglicher Anruf', 'Daily call'),
          channelDescription: tr('Lena ruft dich jeden Abend für dein Deutschtraining an.', 'Yuki calls you every evening for your Japanese practice.'),
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.call,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: true,
          timeoutAfter: 60000,
          playSound: true,
          sound: const UriAndroidNotificationSound('content://settings/system/ringtone'),
          audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 800, 1000, 800, 1000]),
          additionalFlags: Int32List.fromList([4]), // FLAG_INSISTENT: keep ringing
          actions: [
            AndroidNotificationAction('decline', tr('Ablehnen', 'Decline'), cancelNotification: true),
            AndroidNotificationAction('answer', tr('Annehmen', 'Answer'), showsUserInterface: true, cancelNotification: true),
          ],
        ),
      );

  Future<void> schedule() async {
    await plugin.cancel(id: _id);
    if (!Store.i.dailyCall) return;
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, Store.i.callHour, Store.i.callMinute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await plugin.zonedSchedule(
      id: _id,
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      title: '${lang.caller} 📞',
      body: tr('Eingehender Anruf – dein Deutschtraining', 'Incoming call: your Japanese practice'),
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Rings in 10 seconds, to test the call on the lock screen.
  Future<void> testRing() async {
    final at = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10));
    await plugin.zonedSchedule(
      id: _id + 1,
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      title: '${lang.caller} 📞',
      body: tr('Testanruf', 'Test call'),
    );
  }
}
