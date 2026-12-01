// The terminal tab strip: the selected tab runs into the terminal below it,
// the others sit on a darker strip. One tab works, one waits for you, one has
// ended, one is done (idle). The first and last show the title Claude gave
// their session in place of the card's.
import 'package:deck/state/terminals.dart';
import 'package:deck/ui/terminals/terminal_panel.dart';
import 'package:deck/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

void main() {
  late bool fonts;
  setUpAll(() async => fonts = await loadFonts());

  for (final b in Brightness.values) {
    testWidgets('terminal tabs, ${b.name}', (t) async {
      if (!fonts) return markTestSkipped('macOS fonts not found');
      const tabs = <TabData>[
        (
          id: 1,
          info: TermInfo(title: '!952', action: 'Claude', detail: 'Paywall: restore purchases'),
          session: 'Restore purchases after reinstall',
          dir: '/tmp/a',
          exited: false,
          waiting: false,
          working: true,
        ),
        (
          id: 2,
          info: TermInfo(title: 'jira', action: 'Run', detail: 'Fetch at 18:49'),
          session: null,
          dir: '/tmp/b',
          exited: false,
          waiting: true,
          working: false,
        ),
        (
          id: 3,
          info: TermInfo(title: 'AVPN-65', action: 'Draft', detail: 'Onboarding copy'),
          session: null,
          dir: '/tmp/c',
          exited: true,
          waiting: false,
          working: false,
        ),
        (
          id: 4,
          info: TermInfo(title: 'vpn-ios', action: 'Talk', detail: 'Talk about Acme VPN'),
          session: 'Fix the breadcrumb overflow on the map page',
          dir: '/tmp/d',
          exited: false,
          waiting: false,
          working: false,
        ),
      ];
      t.view.physicalSize = const Size(1200, 160);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: deckTheme(b),
          home: Scaffold(
            body: Column(
              children: [
                TerminalTabStrip(
                  tabs: tabs,
                  current: 0,
                  onSelect: (_) {},
                  onClose: (_) {},
                  onMove: (_, _) {},
                  add: IconButton(onPressed: () {}, icon: const Icon(Icons.add_rounded, size: 18)),
                  trailing: [IconButton(onPressed: () {}, icon: const Icon(Icons.more_vert_rounded, size: 18))],
                ),
                Expanded(
                  child: ColoredBox(color: terminalBackground, child: const SizedBox.expand()),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/terminal_tabs_${b.name}.png'));
    });
  }
}
