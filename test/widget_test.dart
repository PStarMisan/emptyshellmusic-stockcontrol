import 'package:empty_shell_music/core/errors.dart';
import 'package:empty_shell_music/core/theme.dart';
import 'package:empty_shell_music/widgets/barcode.dart';
import 'package:empty_shell_music/widgets/fx.dart';
import 'package:empty_shell_music/widgets/geo.dart';
import 'package:empty_shell_music/widgets/states.dart';
import 'package:empty_shell_music/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.dark(), home: Scaffold(body: child));

void main() {
  testWidgets('пустое состояние показывает заголовок и действие', (tester) async {
    await tester.pumpWidget(wrap(EmptyState(
      title: 'Ничего не найдено',
      message: 'Сбросьте фильтры',
      illustration: Illustration.search,
      action: FilledButton(onPressed: () {}, child: const Text('Сбросить')),
    )));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(find.text('Сбросьте фильтры'), findsOneWidget);
    expect(find.text('Сбросить'), findsOneWidget);
  });

  testWidgets('ошибка сети показывает состояние «нет подключения» и повтор', (tester) async {
    var retried = false;
    await tester.pumpWidget(wrap(ErrorState(
      error: const AppError(AppErrorKind.network, 'нет сети'),
      onRetry: () => retried = true,
    )));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Нет подключения к сети'), findsOneWidget);
    await tester.tap(find.text('Повторить'));
    expect(retried, isTrue);
  });

  testWidgets('чип статуса', (tester) async {
    await tester.pumpWidget(wrap(StatusChip('Выдана', color: statusColor('issued'))));
    expect(find.text('Выдана'), findsOneWidget);
    expect(statusColor('issued'), AppColors.success);
    expect(statusColor('rejected'), AppColors.danger);
  });

  testWidgets('shimmer-скелетон рисуется без ошибок', (tester) async {
    await tester.pumpWidget(wrap(const SkeletonList(count: 3)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Shimmer), findsOneWidget);
  });

  testWidgets('грузовик поставки и эквалайзер анимируются без ошибок', (tester) async {
    await tester.pumpWidget(wrap(const Column(children: [
      SizedBox(width: 320, child: TruckProgress(progress: 0.6)),
      SizedBox(width: 320, child: TruckProgress(progress: 1, delivered: true)),
      EqualizerLoader(),
      LiveBadge(online: true),
    ])));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byIcon(Icons.local_shipping_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
  });

  testWidgets('штрихкод EAN-13 рисуется с подписью', (tester) async {
    await tester.pumpWidget(wrap(const Center(child: BarcodeView('2000010000000'))));
    expect(find.text('2000010000000'), findsOneWidget);
  });

  test('приветствие по имени', () {
    expect(greeting('Арман Сеитов'), endsWith(', Арман'));
    expect(greeting(null), isNot(contains(',')));
  });
}
