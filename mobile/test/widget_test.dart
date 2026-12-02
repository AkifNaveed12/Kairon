import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/app/app.dart';

void main() {
  testWidgets('splash → welcome → auth → domains → timetable → goals', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 884));
    await tester.pumpWidget(const ProviderScope(child: KaironApp()));

    expect(find.text('Preparing your workspace'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue with email'));
    await tester.pumpAndSettle();

    // Continue is disabled until a domain is chosen.
    final continueButton = find.widgetWithText(FilledButton, 'Continue');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel('Learning'));
    await tester.pumpAndSettle();
    expect(find.text('Active focus'), findsOneWidget);
    await tester.tap(continueButton);
    await tester.pumpAndSettle();

    expect(find.text('Let’s start with your schedule.'), findsOneWidget);
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    // Blank titles are rejected; real ones are trimmed and listed.
    await tester.tap(find.text('Add goal'));
    await tester.pump();
    expect(find.byTooltip('Remove goal'), findsNothing);
    await tester.enterText(find.byType(TextField), '  Finish backend course  ');
    await tester.tap(find.text('Add goal'));
    await tester.pump();
    expect(find.text('Finish backend course'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove goal'));
    await tester.pump();
    expect(find.text('Finish backend course'), findsNothing);
  });
}
