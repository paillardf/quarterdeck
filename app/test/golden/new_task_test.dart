// The New Task dialog: a branch name, and the branch it starts from (develop
// when the project has one). Tapping From opens the branch picker.
import 'package:deck/dev/fixtures.dart';
import 'package:deck/ui/theme.dart';
import 'package:deck/ui/worktrees.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

void main() {
  late bool fonts;
  setUpAll(() async => fonts = await loadFonts());

  Future<void> open(WidgetTester t, Brightness b) async {
    t.view.physicalSize = const Size(720, 560);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final projects = sampleConfig.projects;
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: deckTheme(b),
        home: Scaffold(
          body: NewTaskDialog(
            projects: projects,
            project: projects.first,
            choose: true,
            sources: (_) async => (choices: ['origin/main', 'origin/develop', 'origin/release/4.2', 'spike/widgets'], base: 'origin/develop'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'feat/VPN-88 kill switch');
    await t.pumpAndSettle();
  }

  for (final b in Brightness.values) {
    testWidgets('new task, ${b.name}', (t) async {
      if (!fonts) return markTestSkipped('macOS fonts not found');
      await open(t, b);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/new_task_${b.name}.png'));
    });
  }

  testWidgets('new task, picking the source branch', (t) async {
    if (!fonts) return markTestSkipped('macOS fonts not found');
    await open(t, Brightness.light);
    await t.tap(find.text('origin/develop'));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/new_task_pick.png'));
  });
}
