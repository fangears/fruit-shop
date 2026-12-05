import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:little_fruit_shop/balance.dart';
import 'package:little_fruit_shop/game.dart';
import 'package:little_fruit_shop/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'bundled pronunciation, real drag transaction and durable balance',
    (tester) async {
      for (final fruit in Fruit.values) {
        expect(
          (await rootBundle.load(fruit.image)).lengthInBytes,
          greaterThan(1000),
        );
        for (final audio in [
          fruit.wordAudio,
          for (final phrase in OrderPhrase.values)
            for (var i = 0; i < 4; i++) phrase.audio(fruit, i),
        ]) {
          expect(
            (await rootBundle.load('assets/$audio')).lengthInBytes,
            greaterThan(1000),
          );
        }
      }
      expect(
        (await rootBundle.load('assets/sounds/music/shop.m4a')).lengthInBytes,
        greaterThan(10000),
      );
      for (final clip in [
        for (final reply in CustomerReaction.values)
          for (var i = 0; i < 4; i++) reply.audio(i),
        for (final name in ['register', 'dog', 'rabbit', 'cat'])
          'sounds/effects/$name.m4a',
      ]) {
        expect(
          (await rootBundle.load('assets/$clip')).lengthInBytes,
          greaterThan(1000),
        );
      }
      final local = LocalBalance();
      final before = await local.read();

      await tester.pumpWidget(const FruitShopApp());
      final order = find.byKey(const ValueKey('order-sentence'));
      for (
        var attempt = 0;
        attempt < 24 && order.evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(order, findsOneWidget);

      final line = tester.widget<Text>(order).data!;
      final fruit = Fruit.values.singleWhere(
        (fruit) =>
            OrderPhrase.values.any((phrase) => phrase.line(fruit) == line),
      );
      final source = find.byKey(ValueKey(fruit));
      final customer = find.byKey(const ValueKey('customer-drop'));
      await tester.tap(source);
      await tester.pump(const Duration(milliseconds: 280));
      await tester.tap(find.byKey(const ValueKey('customer-repeat')));
      await tester.pump(const Duration(milliseconds: 280));
      final start = tester.getCenter(source);
      await tester.dragFrom(start, tester.getCenter(customer) - start);
      final booked = find.text('¥${before + 1}');
      for (
        var attempt = 0;
        attempt < 18 && booked.evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 110));
      }
      expect(booked, findsOneWidget);
      expect(await LocalBalance().read(), before + 1);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
