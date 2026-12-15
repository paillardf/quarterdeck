// The selected tab is scrolled into view: one just opened at the end, or one
// picked further back.
import 'package:deck/state/terminals.dart';
import 'package:deck/ui/terminals/terminal_panel.dart';
import 'package:deck/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the selected tab scrolls into view', (t) async {
    t.view.physicalSize = const Size(700, 200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final tabs = <TabData>[
      for (var i = 0; i < 12; i++)
        (
          id: i,
          info: TermInfo(title: 'Tab $i', action: 'Claude', detail: 'Session number $i with a long title'),
          session: null,
          project: null,
          dir: '/tmp',
          exited: false,
          waiting: false,
          working: false,
        ),
    ];
    Future<void> show(int n, int current) async {
      await t.pumpWidget(
        MaterialApp(
          theme: deckTheme(Brightness.dark),
          home: Scaffold(
            body: TerminalTabStrip(tabs: tabs.take(n).toList(), current: current, onSelect: (_) {}, onClose: (_) {}, onMove: (_, _) {}),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    void visible(int i) {
      final r = t.getRect(find.text('Session number $i with a long title'));
      expect(r.left, greaterThanOrEqualTo(0), reason: 'tab $i starts at ${r.left}');
      expect(r.right, lessThanOrEqualTo(700), reason: 'tab $i ends at ${r.right}');
    }

    await show(1, 0);
    // Opened one by one, each new tab selected: the last stays in view.
    for (var n = 2; n <= 12; n++) {
      await show(n, n - 1);
    }
    visible(11);
    // Back to the first one.
    await show(12, 0);
    visible(0);
    await show(12, 7);
    visible(7);
  });
}
