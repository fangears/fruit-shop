import 'dart:math';

enum Fruit {
  apple('apple', '苹果', 'an apple'),
  banana('banana', '香蕉', 'a banana'),
  orange('orange', '橙子', 'an orange'),
  pear('pear', '梨', 'a pear'),
  grapes('grapes', '葡萄', 'some grapes'),
  strawberry('strawberry', '草莓', 'a strawberry'),
  peach('peach', '桃子', 'a peach'),
  watermelon('watermelon', '西瓜', 'some watermelon'),
  pineapple('pineapple', '菠萝', 'a pineapple'),
  mango('mango', '芒果', 'a mango'),
  cherry('cherry', '樱桃', 'a cherry'),
  kiwi('kiwi', '猕猴桃', 'a kiwi'),
  lemon('lemon', '柠檬', 'a lemon'),
  coconut('coconut', '椰子', 'a coconut'),
  blueberries('blueberries', '蓝莓', 'some blueberries'),
  papaya('papaya', '木瓜', 'a papaya'),
  plum('plum', '李子', 'a plum'),
  pomegranate('pomegranate', '石榴', 'a pomegranate'),
  dragonFruit('dragon fruit', '火龙果', 'a dragon fruit'),
  avocado('avocado', '牛油果', 'an avocado');

  const Fruit(this.english, this.chinese, this.serving);

  final String english;
  final String chinese;
  final String serving;

  String get image => 'assets/fruit/$name.webp';
  String get wordAudio => 'sounds/words/$name.m4a';
}

enum CustomerKind { rabbit, fox, bear }

enum OrderPhrase {
  ask('Can I have {fruit}, please?'),
  like("I'd like {fruit}, please."),
  looking("I'm looking for {fruit}.");

  const OrderPhrase(this.template);
  final String template;

  String line(Fruit fruit) => template.replaceAll('{fruit}', fruit.serving);

  String audio(Fruit fruit, int voice) {
    final suffix = this == ask ? '' : '-$name';
    return 'sounds/voice$voice/${fruit.name}$suffix.m4a';
  }
}

enum CustomerReaction {
  nice(true, 'Yay, thank you!'),
  perfect(true, 'Perfect, thanks!'),
  wanted(true, 'Just what I wanted!'),
  yummy(true, 'That looks yummy!'),
  retry(false, 'Oops, try again!'),
  other(false, 'Could you try another fruit?'),
  different(false, 'I wanted a different fruit.'),
  again(false, "That's okay. Let's try again!");

  const CustomerReaction(this.correct, this.line);
  final bool correct;
  final String line;

  String audio(int voice) => 'sounds/reactions/$voice-$name.m4a';
}

enum ShopPhase { arriving, waiting, saving, sold, rejected, leaving, refilling }

class Order {
  const Order(
    this.fruit,
    this.customer,
    this.voice,
    this.sequence,
    this.phrase,
  );

  final Fruit fruit;
  final CustomerKind customer;
  final int voice;
  final int sequence;
  final OrderPhrase phrase;

  String get line => phrase.line(fruit);
  String get audio => phrase.audio(fruit, voice);
}

class ShopGame {
  ShopGame({required this.balance, Random? random})
    : _random = random ?? Random() {
    final catalog = Fruit.values.toList()..shuffle(_random);
    shelf.addAll(catalog.take(6));
    _invite();
  }

  final Random _random;
  final _lastReaction = <bool, CustomerReaction>{};
  final shelf = <Fruit>[];
  late Order order;
  ShopPhase phase = ShopPhase.arriving;
  int balance;
  int balanceChange = 0;
  int _sequence = 0;
  int? refillSlot;
  CustomerReaction? reaction;

  bool get waiting => phase == ShopPhase.waiting;
  void _invite() {
    final nextVoice = _sequence == 0
        ? _random.nextInt(4)
        : (order.voice + 1 + _random.nextInt(3)) % 4;
    final phrases = OrderPhrase.values
        .where((phrase) => _sequence == 0 || phrase != order.phrase)
        .toList();
    final phrase = phrases[_random.nextInt(phrases.length)];
    order = Order(
      shelf[_random.nextInt(shelf.length)],
      CustomerKind.values[_sequence % CustomerKind.values.length],
      nextVoice,
      ++_sequence,
      phrase,
    );
    phase = ShopPhase.arriving;
  }

  void arrive() {
    if (phase == ShopPhase.arriving) phase = ShopPhase.waiting;
  }

  bool beginDrop(Fruit fruit, int sequence) {
    if (!waiting || sequence != order.sequence || !shelf.contains(fruit)) {
      return false;
    }
    phase = ShopPhase.saving;
    return true;
  }

  void applySale({required bool correct, required int savedBalance}) {
    balanceChange = savedBalance - balance;
    balance = savedBalance;
    final choices = CustomerReaction.values
        .where(
          (line) => line.correct == correct && line != _lastReaction[correct],
        )
        .toList();
    final reply = choices[_random.nextInt(choices.length)];
    _lastReaction[correct] = reply;
    reaction = reply;
    phase = correct ? ShopPhase.sold : ShopPhase.rejected;
  }

  void cancelSale() => phase = ShopPhase.waiting;

  void finishFeedback() {
    balanceChange = 0;
    reaction = null;
    if (phase == ShopPhase.sold) {
      phase = ShopPhase.leaving;
    } else if (phase == ShopPhase.rejected) {
      phase = ShopPhase.waiting;
    }
  }

  void finishExit() {
    if (phase != ShopPhase.leaving) return;
    final index = shelf.indexOf(order.fruit);
    final available = Fruit.values
        .where((fruit) => !shelf.contains(fruit))
        .toList();
    shelf[index] = available[_random.nextInt(available.length)];
    refillSlot = index;
    phase = ShopPhase.refilling;
  }

  void finishRefill() {
    if (phase != ShopPhase.refilling) return;
    refillSlot = null;
    _invite();
  }
}

abstract final class ShopTiming {
  static const arrival = Duration(milliseconds: 720);
  static const reaction = Duration(milliseconds: 840);
  static const departure = Duration(milliseconds: 520);
  static const refill = Duration(milliseconds: 500);
}
