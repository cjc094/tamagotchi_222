// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'dart:math';

import 'package:tamagotchi_222/main.dart';

void main() {
  testWidgets('Tamagotchi home shows pet status and actions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(feedRandom: _FixedRandom(99)));

    expect(find.text('電子雞2.0'), findsOneWidget);
    expect(find.text('小企鵝今天也很努力生活！'), findsOneWidget);
    expect(find.text('飽食度'), findsOneWidget);
    expect(find.text('心情'), findsOneWidget);
    expect(find.text('體力'), findsOneWidget);
    expect(find.text('EXP 0 / 100'), findsOneWidget);
    expect(find.text('金幣 50'), findsOneWidget);
    expect(find.text('魚 0'), findsOneWidget);
    expect(find.text('鮭魚 0'), findsOneWidget);
    expect(find.text('魚排 0'), findsOneWidget);
    expect(find.text('今日任務'), findsOneWidget);
    expect(find.text('餵魚 0 / 3'), findsOneWidget);
    expect(find.text('玩小遊戲 0 / 1'), findsOneWidget);
    expect(find.text('抽夥伴 0 / 1'), findsOneWidget);
    expect(find.text('金幣 +20'), findsOneWidget);
    expect(find.text('金幣 +25'), findsOneWidget);
    expect(find.text('魚 +2'), findsOneWidget);
    expect(find.textContaining('下次狀態下降'), findsNothing);
    expect(find.text('抽到的夥伴'), findsNothing);
    expect(find.text('餵魚'), findsOneWidget);
    expect(find.text('抽夥伴'), findsOneWidget);
    expect(find.text('圖鑑'), findsOneWidget);
    expect(find.text('小遊戲'), findsOneWidget);
    expect(find.text('商店'), findsOneWidget);
  });

  testWidgets('Buying fish then feeding stops at full hunger', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(feedRandom: _FixedRandom(99)));

    await tester.ensureVisible(find.text('商店'));
    await tester.tap(find.text('商店'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
    }
    await tester.ensureVisible(find.text('購買 4 份魚'));
    await tester.tap(find.text('購買 4 份魚'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('餵魚'));
    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, '餵魚'));
      await tester.tap(find.widgetWithText(ElevatedButton, '餵魚'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '普通魚'));
      await tester.pump();
      if (i < 2) {
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
            .removeCurrentSnackBar();
        await tester.pump();
      }
    }

    expect(find.text('100 / 100'), findsOneWidget);
    expect(find.text('EXP 15 / 100'), findsOneWidget);
    expect(find.text('金幣 30'), findsOneWidget);
    expect(find.text('魚 1'), findsOneWidget);
    expect(find.text('普通魚只補了 +10，已經吃飽了！EXP +5 今日任務完成：金幣 +20'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget);
    expect(find.text('餵魚 3 / 3'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(ElevatedButton, '餵魚'));
    await tester.tap(find.widgetWithText(ElevatedButton, '餵魚'));
    await tester.pump();

    expect(find.text('企鵝已經吃飽了，晚點再餵吧！'), findsOneWidget);
    expect(find.text('EXP 15 / 100'), findsOneWidget);
    expect(find.text('魚 1'), findsOneWidget);
  });

  testWidgets('Feeding fish can trigger a critical bonus', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(feedRandom: _FixedRandom(0)));

    await tester.ensureVisible(find.text('商店'));
    await tester.tap(find.text('商店'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('購買 1 份魚'));
    await tester.tap(find.text('購買 1 份魚'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('餵魚'));
    await tester.tap(find.text('餵魚'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '普通魚'));
    await tester.pump();

    expect(find.text('90 / 100'), findsOneWidget);
    expect(find.text('EXP 10 / 100'), findsOneWidget);
    expect(find.text('魚 0'), findsOneWidget);
    expect(find.text('普通魚爆擊！！飽食度 +40、EXP +10！'), findsOneWidget);
    expect(find.text('CRITICAL!'), findsOneWidget);
    expect(find.text('+40'), findsOneWidget);
  });

  testWidgets('Deluxe steak always crits and restores more hunger', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(feedRandom: _FixedRandom(99)));

    await tester.ensureVisible(find.text('商店'));
    await tester.tap(find.text('商店'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('豪華魚排'));
    await tester.pump();
    await tester.ensureVisible(find.text('購買 1 份魚排'));
    await tester.tap(find.text('購買 1 份魚排'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('餵魚'));
    await tester.tap(find.text('餵魚'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '豪華魚排'));
    await tester.pump();

    expect(find.text('100 / 100'), findsOneWidget);
    expect(find.text('EXP 10 / 100'), findsOneWidget);
    expect(find.text('金幣 0'), findsOneWidget);
    expect(find.text('魚排 0'), findsOneWidget);
    expect(find.text('豪華魚排爆擊！！只補了 +50，已經吃飽了！EXP +10'), findsOneWidget);
    expect(find.text('CRITICAL!'), findsOneWidget);
    expect(find.text('+50'), findsOneWidget);
  });

  testWidgets('Feeding lets player choose from stocked food', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(feedRandom: _FixedRandom(99)));

    await tester.ensureVisible(find.text('商店'));
    await tester.tap(find.text('商店'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('購買 1 份魚'));
    await tester.tap(find.text('購買 1 份魚'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('商店'));
    await tester.tap(find.text('商店'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('鮭魚').first);
    await tester.pump();
    await tester.ensureVisible(find.text('購買 1 份鮭魚'));
    await tester.tap(find.text('購買 1 份鮭魚'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('餵魚'));
    await tester.tap(find.text('餵魚'));
    await tester.pumpAndSettle();

    expect(find.text('選擇要餵的食物'), findsOneWidget);
    expect(find.widgetWithText(ListTile, '普通魚'), findsOneWidget);
    expect(find.widgetWithText(ListTile, '鮭魚'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, '鮭魚'));
    await tester.pump();

    expect(find.text('85 / 100'), findsOneWidget);
    expect(find.text('EXP 5 / 100'), findsOneWidget);
    expect(find.text('魚 1'), findsOneWidget);
    expect(find.text('鮭魚 0'), findsOneWidget);
    expect(find.text('鮭魚餵食成功！飽食度 +35、EXP +5'), findsOneWidget);
    expect(find.text('+35'), findsOneWidget);
  });

  testWidgets('Timer countdown lowers pet stats', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.pump(const Duration(seconds: 5));

    expect(find.text('49 / 100'), findsNWidgets(3));
    expect(find.textContaining('下次狀態下降'), findsNothing);
  });

  testWidgets('Sleeping restores more energy over time', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.byIcon(Icons.bedtime));
    await tester.pump(const Duration(seconds: 3));

    expect(find.text('56 / 100'), findsOneWidget);
  });

  testWidgets('Coin mini game is a coin maze', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: CoinCatchGame()));

    expect(find.textContaining('小精靈吃金幣'), findsOneWidget);
    expect(find.text('用方向鍵吃金幣，避開怪獸怪獸'), findsOneWidget);
    expect(find.text('全吃'), findsOneWidget);
    expect(find.text('+15'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_left), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_right), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
  });

  testWidgets('Coin mini game uses keyboard controls on desktop', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: CoinCatchGame()));

    expect(find.text('用方向鍵或 WASD 控制，避開怪獸怪獸'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
  });
}

class _FixedRandom implements Random {
  const _FixedRandom(this.value);

  final int value;

  @override
  bool nextBool() => value.isEven;

  @override
  double nextDouble() => value / 100;

  @override
  int nextInt(int max) => value % max;
}
