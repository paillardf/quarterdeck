import 'package:deck/dev/review_fixtures.dart';
import 'package:deck/ui/review/file_diff.dart';
import 'package:deck/ui/review/fix_diff_dialog.dart';
import 'package:deck/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the fix dialog draws each file of the commit', (t) async {
    t.view.physicalSize = const Size(1200, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final files = sampleReviewDiff().files.take(2).toList();
    await t.pumpWidget(
      MaterialApp(
        theme: deckTheme(Brightness.light),
        home: Scaffold(
          body: FixDiffDialog(sha: 'abc1234def', files: Future.value(files)),
        ),
      ),
    );
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.text('Fix abc1234d'), findsOneWidget);
    expect(find.byType(FileDiffView), findsWidgets);
    expect(find.text('Accept'), findsNothing, reason: 'no thread to decide');
  });

  testWidgets('the fix dialog decides the thread it answers, then closes', (t) async {
    t.view.physicalSize = const Size(1200, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final calls = <String?>[];
    Future<void> open({bool accepted = false}) async {
      await t.pumpWidget(
        MaterialApp(
          theme: deckTheme(Brightness.light),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => FixDiffDialog(sha: 'abc1234def', files: Future.value(const []), accepted: accepted, onDecide: (d) async => calls.add(d)),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    await open();
    await t.tap(find.text('Accept'));
    await t.pumpAndSettle();
    expect(find.byType(FixDiffDialog), findsNothing);
    await open();
    await t.tap(find.text('Reject'));
    await t.pumpAndSettle();
    await open(accepted: true);
    await t.tap(find.text('Take back'));
    await t.pumpAndSettle();
    expect(calls, ['accept', 'reject', null]);
  });
}
