// Beginner (N5) grammar in teaching order. Examples are [written, spaced kana, English].
// Drills are [kana sentence with one ＿, English, right answer, wrong, wrong].

class Lesson {
  final String id, title, pattern, explain;
  final List<List<String>> examples, drills;
  const Lesson(this.id, this.title, this.pattern, this.explain, this.examples, this.drills);
}

const jaLessons = [
  Lesson('sounds', 'Small kana and long sounds', 'きゃ · っ · ー', 'A small ゃ ゅ ょ joins the kana before it into one beat (き + ゃ = kya). A small っ is a silent beat that doubles the next consonant. Holding a vowel one beat longer can change the word.', [
    ['きって', 'きって', 'stamp'],
    ['きょう', 'きょう', 'today'],
    ['おばあさん', 'おばあさん', 'grandmother (おばさん is aunt)'],
  ], [
    ['が＿こう', 'school', 'っ', 'つ', 'ゆ'],
    ['し＿しん', 'photo', 'ゃ', 'や', 'よ'],
    ['コ＿ヒー', 'coffee', 'ー', 'っ', 'オ'],
  ]),
  Lesson('desu', 'X is Y', 'X は Y です', 'は (read "wa") marks what you are talking about. です closes a polite statement. Japanese has no "a" or "the".', [
    ['私は学生です。', 'わたし は がくせい です。', 'I am a student.'],
    ['これは本です。', 'これ は ほん です。', 'This is a book.'],
    ['今日は日曜日です。', 'きょう は にちようび です。', 'Today is Sunday.'],
  ], [
    ['わたし ＿ アンナ です。', "I'm Anna.", 'は', 'を', 'で'],
    ['ちち は いしゃ ＿。', 'My father is a doctor.', 'です', 'ます', 'を'],
    ['これ ＿ みず です。', 'This is water.', 'は', 'に', 'へ'],
  ]),
  Lesson('ka', 'Asking questions', '〜ですか', 'Add か to the end of a polite sentence to make it a question. The word order does not change, and a question word sits where the answer would go.', [
    ['学生ですか。', 'がくせい です か。', 'Are you a student?'],
    ['これは何ですか。', 'これ は なん です か。', 'What is this?'],
    ['トイレはどこですか。', 'トイレ は どこ です か。', 'Where is the toilet?'],
  ], [
    ['せんせい です ＿。', 'Are you a teacher?', 'か', 'よ', 'を'],
    ['えき は ＿ です か。', 'Where is the station?', 'どこ', 'だれ', 'いつ'],
    ['これ は ＿ です か。', 'How much is this?', 'いくら', 'どこ', 'だれ'],
  ]),
  Lesson('no', 'Whose and which', 'A の B', 'の links two nouns, a bit like "’s" or "of". The main thing comes last: 日本語の先生 is a teacher of Japanese.', [
    ['私の名前はアンナです。', 'わたし の なまえ は アンナ です。', 'My name is Anna.'],
    ['日本語の本です。', 'にほんご の ほん です。', "It's a Japanese-language book."],
    ['大学の先生です。', 'だいがく の せんせい です。', "I'm a university teacher."],
  ], [
    ['これ は わたし ＿ かさ です。', 'This is my umbrella.', 'の', 'を', 'か'],
    ['にほんご ＿ せんせい です。', "I'm a Japanese teacher.", 'の', 'で', 'を'],
    ['ともだち ＿ くるま です。', "It's my friend's car.", 'の', 'は', 'に'],
  ]),
  Lesson('kosoado', 'This, that, over there', 'これ・それ・あれ', 'こ is near me, そ is near you, あ is far from both, ど asks which. これ stands alone; この goes before a noun. The places are ここ, そこ, あそこ, どこ.', [
    ['それは何ですか。', 'それ は なん です か。', 'What is that (by you)?'],
    ['この本は面白いです。', 'この ほん は おもしろい です。', 'This book is interesting.'],
    ['駅はあそこです。', 'えき は あそこ です。', 'The station is over there.'],
  ], [
    ['＿ ほん は わたし の です。', 'This book is mine.', 'この', 'これ', 'ここ'],
    ['トイレ は ＿ です。', 'The toilet is over there.', 'あそこ', 'あの', 'この'],
    ['＿ は なん です か。', 'What is that over there?', 'あれ', 'あの', 'どの'],
  ]),
  Lesson('masu', 'Doing things', 'X を 〜ます', 'を (read "o") marks the thing the verb acts on. The verb comes last. ます is the polite present, used for habits and the future.', [
    ['水を飲みます。', 'みず を のみます。', 'I drink water.'],
    ['毎朝パンを食べます。', 'まいあさ パン を たべます。', 'I eat bread every morning.'],
    ['映画を見ます。', 'えいが を みます。', "I'll watch a film."],
  ], [
    ['ほん ＿ よみます。', 'I read a book.', 'を', 'に', 'の'],
    ['コーヒー を ＿。', 'I drink coffee.', 'のみます', 'よみます', 'ききます'],
    ['おんがく を ＿。', 'I listen to music.', 'ききます', 'たべます', 'のみます'],
  ]),
  Lesson('past', 'Past and negative', 'ます・ません・ました', 'One verb stem makes four polite forms: たべます (eat), たべません (don’t eat), たべました (ate), たべませんでした (didn’t eat).', [
    ['昨日、映画を見ました。', 'きのう、えいが を みました。', 'I watched a film yesterday.'],
    ['お酒は飲みません。', 'おさけ は のみません。', "I don't drink alcohol."],
    ['朝ご飯を食べませんでした。', 'あさごはん を たべませんでした。', "I didn't eat breakfast."],
  ], [
    ['きのう、てがみ を ＿。', 'I wrote a letter yesterday.', 'かきました', 'かきます', 'かきません'],
    ['にく は ＿。', "I don't eat meat.", 'たべません', 'たべました', 'たべます'],
    ['きのう は ぜんぜん ＿。', "I didn't sleep at all yesterday.", 'ねませんでした', 'ねます', 'ねません'],
  ]),
  Lesson('nide', 'When and where', '時間 に ・ 場所 で', 'に marks a point in time. で marks the place where an action happens. Words like 今日, 明日 and 毎日 take no に.', [
    ['七時に起きます。', 'しちじ に おきます。', 'I get up at seven.'],
    ['図書館で勉強します。', 'としょかん で べんきょう します。', 'I study at the library.'],
    ['日曜日にうちで料理します。', 'にちようび に うち で りょうり します。', 'On Sunday I cook at home.'],
  ], [
    ['ろくじ ＿ かえります。', 'I go home at six.', 'に', 'で', 'を'],
    ['カフェ ＿ コーヒー を のみます。', 'I drink coffee at a café.', 'で', 'を', 'の'],
    ['どようび ＿ あいましょう。', "Let's meet on Saturday.", 'に', 'を', 'で'],
  ]),
  Lesson('he', 'Going, and with whom', '場所 へ ・ 人 と', 'へ (read "e") points toward a place; に works too. と means "together with". で names the means: バスで, by bus.', [
    ['日本へ行きます。', 'にほん へ いきます。', "I'm going to Japan."],
    ['友達と映画を見ます。', 'ともだち と えいが を みます。', 'I watch a film with a friend.'],
    ['バスで会社へ行きます。', 'バス で かいしゃ へ いきます。', 'I go to work by bus.'],
  ], [
    ['がっこう ＿ いきます。', 'I go to school.', 'へ', 'を', 'の'],
    ['かぞく ＿ りょこう します。', 'I travel with my family.', 'と', 'を', 'へ'],
    ['でんしゃ ＿ いきます。', "I'll go by train.", 'で', 'を', 'の'],
  ]),
  Lesson('aru', 'There is', 'X が あります / います', 'Use あります for things and います for people and animals. が introduces what exists, and に marks where.', [
    ['机の上に本があります。', 'つくえ の うえ に ほん が あります。', 'There is a book on the desk.'],
    ['公園に犬がいます。', 'こうえん に いぬ が います。', 'There is a dog in the park.'],
    ['時間がありません。', 'じかん が ありません。', "I don't have time."],
  ], [
    ['へや に ねこ が ＿。', 'There is a cat in the room.', 'います', 'あります', 'です'],
    ['えき の まえ に ぎんこう が ＿。', 'There is a bank in front of the station.', 'あります', 'います', 'します'],
    ['きょうしつ ＿ がくせい が います。', 'There are students in the classroom.', 'に', 'を', 'の'],
  ]),
  Lesson('mo', 'Also, and', 'X も ・ X と Y', 'も means "too" and takes the place of は, が or を. と joins nouns into a complete list. It does not join sentences.', [
    ['私も学生です。', 'わたし も がくせい です。', "I'm a student too."],
    ['パンと卵を食べます。', 'パン と たまご を たべます。', 'I eat bread and eggs.'],
    ['コーヒーも飲みます。', 'コーヒー も のみます。', 'I drink coffee too.'],
  ], [
    ['あに は いしゃ です。あね ＿ いしゃ です。', 'My brother is a doctor. My sister is too.', 'も', 'を', 'の'],
    ['いぬ ＿ ねこ が います。', 'There are a dog and a cat.', 'と', 'を', 'で'],
    ['A：すし が すき です。 B：わたし ＿ すき です。', '“I like sushi.” “Me too.”', 'も', 'を', 'の'],
  ]),
  Lesson('iadj', 'い-adjectives', '高い → 高くない → 高かった', 'These end in い and change by themselves: drop い and add くない (not), かった (was) or くなかった (was not). いい is irregular: よくない, よかった.', [
    ['この店は安いです。', 'この みせ は やすい です。', 'This shop is cheap.'],
    ['今日は寒くないです。', 'きょう は さむくない です。', "It isn't cold today."],
    ['旅行は楽しかったです。', 'りょこう は たのしかった です。', 'The trip was fun.'],
  ], [
    ['きのう は ＿ です。', 'It was hot yesterday.', 'あつかった', 'あつい でした', 'あつくない'],
    ['この ほん は ＿ です。', "This book isn't interesting.", 'おもしろくない', 'おもしろいない', 'おもしろじゃない'],
    ['てんき は ＿ です。', 'The weather was good.', 'よかった', 'いかった', 'いい でした'],
  ]),
  Lesson('naadj', 'な-adjectives', '静かな町 · 静かです', 'These behave like nouns: put な before a noun, and use です / でした / じゃないです after it. きれい and ゆうめい end in い but belong here.', [
    ['静かな町です。', 'しずかな まち です。', "It's a quiet town."],
    ['この花はきれいです。', 'この はな は きれい です。', 'This flower is pretty.'],
    ['昨日は暇じゃなかったです。', 'きのう は ひま じゃなかった です。', "I wasn't free yesterday."],
  ], [
    ['ゆうめい ＿ てら です。', "It's a famous temple.", 'な', 'の', 'い'],
    ['ここ は ＿ です。', "It isn't convenient here.", 'べんり じゃない', 'べんりくない', 'べんりい じゃない'],
    ['きのう は ひま ＿。', 'I was free yesterday.', 'でした', 'かった です', 'ます'],
  ]),
  Lesson('suki', 'Likes and skills', 'X が 好きです', '好き, 嫌い, 上手, 下手 and わかる mark their object with が, not を. To like doing something, add のが after the verb.', [
    ['音楽が好きです。', 'おんがく が すき です。', 'I like music.'],
    ['日本語が少し分かります。', 'にほんご が すこし わかります。', 'I understand a little Japanese.'],
    ['泳ぐのが好きです。', 'およぐ の が すき です。', 'I like swimming.'],
  ], [
    ['ねこ ＿ すき です。', 'I like cats.', 'が', 'を', 'に'],
    ['えいご ＿ わかります か。', 'Do you understand English?', 'が', 'に', 'で'],
    ['よむ ＿ が すき です。', 'I like reading.', 'の', 'を', 'に'],
  ]),
  Lesson('tai', 'Wanting to', 'stem + たいです', 'Swap ます for たい to say what you want to do: いきます → いきたい. To want a thing, use X がほしいです.', [
    ['日本へ行きたいです。', 'にほん へ いきたい です。', 'I want to go to Japan.'],
    ['水が飲みたいです。', 'みず が のみたい です。', 'I want to drink water.'],
    ['新しい靴がほしいです。', 'あたらしい くつ が ほしい です。', 'I want new shoes.'],
  ], [
    ['すし を ＿ です。', 'I want to eat sushi.', 'たべたい', 'たべるたい', 'たべますたい'],
    ['きょうと へ ＿ です。', 'I want to go to Kyoto.', 'いきたい', 'いくたい', 'いってたい'],
    ['くるま が ＿ です。', 'I want a car.', 'ほしい', 'たい', 'ほしたい'],
  ]),
  Lesson('mashou', 'Inviting and suggesting', '〜ませんか・〜ましょう', 'ませんか invites politely ("won’t you?"). ましょう says "let’s". ましょうか offers help or asks for a plan.', [
    ['一緒に行きませんか。', 'いっしょ に いきません か。', 'Would you like to go together?'],
    ['休みましょう。', 'やすみましょう。', "Let's rest."],
    ['手伝いましょうか。', 'てつだいましょう か。', 'Shall I help?'],
  ], [
    ['コーヒー を ＿ か。', 'Would you like to have a coffee?', 'のみません', 'のみました', 'のみませんでした'],
    ['A：あそび ませんか。 B：いい です ね。＿。', "“Want to hang out?” “Sure, let's.”", 'あそびましょう', 'あそびません', 'あそびました'],
    ['まど を あけましょう ＿。', 'Shall I open the window?', 'か', 'よ', 'ね'],
  ]),
  Lesson('te', 'Please do', 'て-form + ください', 'The て-form links verbs and makes requests. 〜る verbs: たべる → たべて. う verbs change by ending: う・つ・る → って, む・ぶ・ぬ → んで, く → いて, ぐ → いで, す → して. Irregular: する → して, くる → きて, いく → いって.', [
    ['ちょっと待ってください。', 'ちょっと まって ください。', 'Please wait a moment.'],
    ['名前を書いてください。', 'なまえ を かいて ください。', 'Please write your name.'],
    ['この本を読んでください。', 'この ほん を よんで ください。', 'Please read this book.'],
  ], [
    ['ゆっくり ＿ ください。', 'Please speak slowly.', 'はなして', 'はなって', 'はないて'],
    ['ここ で ＿ ください。', 'Please wait here.', 'まって', 'まちて', 'まいて'],
    ['みず を ＿ ください。', 'Please drink some water.', 'のんで', 'のみて', 'のって'],
  ]),
  Lesson('teiru', 'Ongoing and allowed', 'て います・て もいいです', 'て-form + います is something happening now or a lasting state (住んでいます, I live). て + もいいですか asks permission.', [
    ['雨が降っています。', 'あめ が ふって います。', "It's raining."],
    ['東京に住んでいます。', 'とうきょう に すんで います。', 'I live in Tokyo.'],
    ['写真を撮ってもいいですか。', 'しゃしん を とって も いい です か。', 'May I take a photo?'],
  ], [
    ['いま、ほん を ＿ います。', "I'm reading a book now.", 'よんで', 'よみて', 'よって'],
    ['ここ に すわって ＿ いい です か。', 'May I sit here?', 'も', 'を', 'が'],
    ['ベルリン に すんで ＿。', 'I live in Berlin.', 'います', 'あります', 'です'],
  ]),
];
