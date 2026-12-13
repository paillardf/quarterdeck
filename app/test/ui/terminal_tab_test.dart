// A tab keeps its size when its session goes from working to waiting to done.
import 'package:deck/state/terminals.dart';
import 'package:deck/ui/terminals/terminal_panel.dart';
import 'package:deck/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('working, waiting and done tabs are the same size', (t) async {
    final sizes = <Size>[];
    for (final (working, waiting) in [(true, false), (false, true), (false, false)]) {
      await t.pumpWidget(
        MaterialApp(
          theme: deckTheme(Brightness.dark),
          home: Scaffold(
            body: TerminalTabStrip(
              tabs: [
                (
                  id: 1,
                  info: const TermInfo(title: '!952', action: 'Claude', detail: 'Paywall'),
                  session: null,
                  project: null,
                  dir: '/tmp',
                  exited: false,
                  waiting: waiting,
                  working: working,
                ),
              ],
              current: 0,
              onSelect: (_) {},
              onClose: (_) {},
              onMove: (_, _) {},
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      sizes.add(t.getSize(find.byType(InkWell).first));
    }
    expect(sizes.toSet(), hasLength(1), reason: '$sizes');
  });

  testWidgets('a click selects the tab at once, a double click goes to its page', (t) async {
    final log = <String>[];
    await t.pumpWidget(
      MaterialApp(
        theme: deckTheme(Brightness.dark),
        home: Scaffold(
          body: TerminalTabStrip(
            tabs: [
              for (final (i, key) in [(1, 'review:vpn-ios/412'), (2, null)].indexed)
                (
                  id: key.$1,
                  info: TermInfo(title: 'tab$i', cardKey: key.$2),
                  session: null,
                  project: null,
                  dir: '/tmp',
                  exited: false,
                  waiting: false,
                  working: false,
                ),
            ],
            current: 1,
            onSelect: (i) => log.add('select $i'),
            onClose: (_) {},
            onMove: (_, _) {},
            onOpen: (i) => log.add('open $i'),
          ),
        ),
      ),
    );
    await t.tap(find.text('tab0'));
    expect(log, ['select 0']);
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text('tab0'));
    await t.pumpAndSettle();
    expect(log, ['select 0', 'select 0', 'open 0']);
    log.clear();
    // No page: a double click only selects.
    await t.tap(find.text('tab1'));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text('tab1'));
    await t.pumpAndSettle();
    expect(log, ['select 1', 'select 1']);
  });
}
