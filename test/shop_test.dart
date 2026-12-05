import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_fruit_shop/balance.dart';
import 'package:little_fruit_shop/game.dart';
import 'package:little_fruit_shop/main.dart';
import 'package:little_fruit_shop/pet_lane.dart';
import 'package:little_fruit_shop/shop_scene.dart';
import 'package:little_fruit_shop/sound.dart';
import 'package:material_ui/material_ui.dart';

class _Balance implements BalanceStore {
  int amount = 0;
  int writes = 0;

  @override
  Future<int> read() async => amount;

  @override
  Future<int> apply(int delta) async {
    writes++;
    return amount = max(0, amount + delta);
  }
}

class _Sound implements ShopSound {
  final clips = <String>[];
  final effects = <String>[];
  Completer<void>? reaction;

  @override
  Future<void> speak(String asset, {bool word = false}) {
    clips.add(asset);
    if (asset.contains('/reactions/')) {
      return (reaction = Completer<void>()).future;
    }
    return Future.value();
  }

  @override
  void effect(String name) => effects.add(name);
  @override
  void setPlaying(bool enabled) {}
  @override
  void dispose() {}
}

Finder get customer => find.byKey(const ValueKey('customer-drop'));
Finder findFruit(Fruit fruit) => find.byKey(ValueKey(fruit));

Future<void> waitFeedback(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump();
  await tester.pump();
}

void main() {
  test('selects only six distinct fruits and replaces the sold slot', () {
    final shop = ShopGame(balance: 0, random: Random(17));
    final seen = <Fruit>{};
    final phrases = <OrderPhrase>{};
    final replies = <CustomerReaction>{};
    CustomerReaction? lastSuccess;
    CustomerReaction? lastRejection;
    for (var sale = 0; sale < 100; sale++) {
      shop.arrive();
      final stock = List<Fruit>.of(shop.shelf);
      final order = shop.order;
      final fruit = order.fruit;
      final sequence = order.sequence;
      final voice = order.voice;
      seen.add(fruit);
      phrases.add(order.phrase);
      expect(stock.toSet(), hasLength(6));
      expect(stock, contains(fruit));
      expect(
        shop.beginDrop(stock.firstWhere((item) => item != fruit), sequence),
        isTrue,
      );
      shop.applySale(correct: false, savedBalance: sale);
      final rejection = shop.reaction!;
      expect(rejection.correct, isFalse);
      expect(rejection, isNot(lastRejection));
      lastRejection = rejection;
      replies.add(rejection);
      shop.finishFeedback();
      expect(shop.order, same(order));
      expect(shop.beginDrop(fruit, sequence), isTrue);
      expect(shop.beginDrop(fruit, sequence), isFalse);
      shop.applySale(correct: true, savedBalance: sale + 1);
      final success = shop.reaction!;
      expect(success.correct, isTrue);
      expect(success, isNot(lastSuccess));
      lastSuccess = success;
      replies.add(success);
      expect(shop.balanceChange, 1);
      shop.finishFeedback();
      expect(shop.phase, ShopPhase.leaving);
      expect(shop.order.sequence, sequence);
      shop.finishExit();
      expect(shop.phase, ShopPhase.refilling);
      shop.finishRefill();
      expect(stock, isNot(contains(shop.shelf[stock.indexOf(fruit)])));
      expect(shop.shelf.toSet(), hasLength(6));
      expect(shop.order.voice, isNot(voice));
      expect(shop.order.phrase, isNot(order.phrase));
      shop.arrive();
      expect(shop.beginDrop(shop.order.fruit, sequence), isFalse);
    }
    expect(seen, Fruit.values.toSet());
    expect(phrases, OrderPhrase.values.toSet());
    expect(replies, CustomerReaction.values.toSet());
  });

  test('a blocked reversal waits for the other runner and cooldowns are independent', () {
    final lane = PetLane();
    final dog = RunnerPet(PetKind.dog, .49, 1);
    final cat = RunnerPet(PetKind.cat, .51, -1);
    lane.pets.addAll([dog, cat]);
    expect(lane.tap(dog, .10), true);
    expect(dog.turning, true);
    expect(dog.direction, 1);
    expect(lane.tap(dog, .10), false);
    expect(lane.tap(cat, .10), true);
    for (int i = 0; i < 24; i++) {
      lane.advance(.04, .10);
      if (dog.direction == cat.direction) {
        expect((dog.x - cat.x).abs(), greaterThanOrEqualTo(.10));
      }
    }
    expect(dog.direction, -1);
    expect(cat.direction, 1);
    lane.advance(.1, .10);
    expect(lane.tap(dog, .1), true);
    for (int i = 0; i < 1000; i++) {
      lane.advance(.04, .10);
      expect(lane.pets.map((pet) => pet.kind).toSet().length, lane.pets.length);
      expect(lane.pets.length, lessThanOrEqualTo(3));
    }
  });

  testWidgets('the register bounces on a tap or a successful sale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1220, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final game = ShopGame(balance: 3, random: Random(4))..arrive();
    Future<void> draw() => tester.pumpWidget(
      MaterialApp(
        home: ShopScene(
          game: game,
          active: false,
          onPronounce: (_) {},
          onRepeat: () {},
          onDrop: (_) {},
          onEffect: (_) {},
        ),
      ),
    );
    double scaleY() => tester
        .widget<Transform>(find.byKey(const ValueKey('register-bounce')))
        .transform
        .entry(1, 1);

    await draw();
    expect(scaleY(), 1);
    await tester.tap(find.byKey(const ValueKey('register-control')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(scaleY(), lessThan(.9));
    await tester.pump(const Duration(milliseconds: 170));
    expect(scaleY(), greaterThan(1.05));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaleY(), 1);

    final order = game.order;
    final wrong = game.shelf.firstWhere((fruit) => fruit != order.fruit);
    expect(game.beginDrop(wrong, order.sequence), isTrue);
    game.applySale(correct: false, savedBalance: 2);
    await draw();
    await tester.pump(const Duration(milliseconds: 100));
    expect(scaleY(), 1);

    game.finishFeedback();
    expect(game.beginDrop(order.fruit, order.sequence), isTrue);
    game.applySale(correct: true, savedBalance: 3);
    await draw();
    await tester.pump(const Duration(milliseconds: 100));
    expect(scaleY(), lessThan(.9));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'tap, rejected and missed drops, reload balance and preserve order on resize',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.binding.setSurfaceSize(const Size(1220, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _Balance();
      final audio = _Sound();
      await tester.pumpWidget(FruitShopApp(balance: store, audio: audio));
      await tester.pumpAndSettle();

      final orderSentence = find.byKey(const ValueKey('order-sentence'));
      final reactionSentence = find.byKey(const ValueKey('reaction-sentence'));
      String orderLine() => tester.widget<Text>(orderSentence).data!;
      Fruit current() {
        final line = orderLine();
        return Fruit.values.singleWhere(
          (fruit) =>
              OrderPhrase.values.any((phrase) => phrase.line(fruit) == line),
        );
      }

      void expectReply({required bool correct}) {
        final line = tester.widget<Text>(reactionSentence).data;
        final reply = CustomerReaction.values.singleWhere(
          (reply) => reply.line == line,
        );
        expect(reply.correct, correct);
        final voice = int.parse(
          RegExp(r'/voice(\d)/').firstMatch(audio.clips.first)![1]!,
        );
        expect(audio.clips.last, reply.audio(voice));
      }

      Future<void> deliver(Fruit fruit, Offset target) async {
        final from = tester.getCenter(findFruit(fruit));
        await tester.dragFrom(from, target - from);
        await tester.pumpAndSettle();
      }

      final fruit = current();
      final bubble = find.byKey(const ValueKey('dialogue-bubble'));
      final originalOrderLine = orderLine();
      final firstSpeech = audio.clips.single;
      await tester.tap(findFruit(fruit));
      expect(audio.clips.last, fruit.wordAudio);
      expect(store.writes, 0);
      await tester.tap(find.byKey(const ValueKey('register-control')));
      expect(audio.effects, ['register']);
      expect(store.writes, 0);
      final customerBounds = tester.getRect(customer);
      final speechCount = audio.clips.length;
      await tester.tapAt(customerBounds.bottomCenter.translate(0, -12));
      expect(audio.clips, hasLength(speechCount));
      await tester.tap(find.byKey(const ValueKey('customer-repeat')));
      expect(audio.clips.last, firstSpeech);
      final tabletop = tester.getRect(find.byKey(const ValueKey('tabletop')));
      final register = tester.getRect(
        find.byKey(const ValueKey('register-control')),
      );
      expect(tabletop.contains(register.bottomCenter), isTrue);

      await deliver(fruit, const Offset(480, 790));
      expect(store.writes, 0);

      final wrong = Fruit.values.firstWhere(
        (item) => item != fruit && findFruit(item).evaluate().isNotEmpty,
      );
      await deliver(wrong, tester.getCenter(customer));
      expect(audio.effects, ['register']);
      expectReply(correct: false);
      final response = tester.getRect(reactionSentence);
      final frame = tester.getRect(bubble);
      expect(response.center.dx, closeTo(frame.center.dx, 0.1));
      expect(response.left - frame.left, greaterThanOrEqualTo(23.9));
      expect(orderSentence, findsNothing);
      expect(find.byKey(const ValueKey('feedback-rejected')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 890));
      expect(find.byKey(const ValueKey('feedback-rejected')), findsOneWidget);
      audio.reaction!.complete();
      expect(find.text('¥0'), findsOneWidget);
      await waitFeedback(tester);
      expect(orderLine(), originalOrderLine);

      await tester.binding.setSurfaceSize(const Size(768, 1024));
      await tester.pumpAndSettle();
      expect(current(), fruit);
      await deliver(
        fruit,
        tester.getRect(customer).bottomCenter.translate(0, -12),
      );
      expect(find.text('¥1'), findsOneWidget);
      expect(audio.effects, ['register', 'register']);
      expect(find.byKey(const ValueKey('feedback-sold')), findsOneWidget);
      expectReply(correct: true);
      await tester.pump(const Duration(milliseconds: 890));
      expect(find.byKey(const ValueKey('feedback-sold')), findsOneWidget);
      audio.reaction!.complete();
      await waitFeedback(tester);
      final next = current();
      expect(next, isNot(fruit));
      final nextWrong = Fruit.values.firstWhere(
        (item) => item != next && findFruit(item).evaluate().isNotEmpty,
      );
      await deliver(nextWrong, tester.getCenter(customer));
      expect(find.text('¥0'), findsOneWidget);
      audio.reaction!.complete();
      await waitFeedback(tester);
      await deliver(next, tester.getCenter(customer));
      expect(find.text('¥1'), findsOneWidget);
      expect(audio.effects, ['register', 'register', 'register']);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(FruitShopApp(balance: store, audio: _Sound()));
      await tester.pumpAndSettle();
      expect(find.text('¥1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
