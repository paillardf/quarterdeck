// The terminal tab strip: the selected tab runs into the terminal below it,
// the others sit on a darker strip. One tab works, one waits for you, one has
// ended, one is done (idle). The first and last show the title Claude gave
// their session in place of the card's.
// Shell tabs (a plain login shell) name the folder they run in.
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
      await strip(t, b, 'terminal_tabs_${b.name}');
    });
  }

  // Symbiosis on VPN iOS: the Jira run and the Backend draft shrink to icons,
  // the one that waits pulses orange. The selected draft shows in full, in its place. Narrower, they fold into one menu.
  testWidgets('terminal tabs, symbiosis', (t) async {
    if (!fonts) return markTestSkipped('macOS fonts not found');
    await strip(t, Brightness.light, 'terminal_tabs_symbiosis', compact: {1, 2}, current: 2);
  });
  testWidgets('terminal tabs, symbiosis, folded', (t) async {
    if (!fonts) return markTestSkipped('macOS fonts not found');
    await strip(t, Brightness.light, 'terminal_tabs_symbiosis_folded', compact: {1, 2, 3}, width: 300);
  });

  // Plain shells beside a talk: one in a project's folder, one in the home
  // folder, outside any project.
  testWidgets('terminal tabs, shells', (t) async {
    if (!fonts) return markTestSkipped('macOS fonts not found');
    await strip(t, Brightness.dark, 'terminal_tabs_shells', current: 1, tabs: _shells);
  });

  // The rail of the projects that have tabs, VPN iOS picked: on the right
  // edge when the panel docks on the right, under it at the bottom.
  testWidgets('terminal rail', (t) async {
    if (!fonts) return markTestSkipped('macOS fonts not found');
    await strip(t, Brightness.dark, 'terminal_rail', compact: {1, 2}, rail: Axis.vertical, height: 400);
  });
  testWidgets('terminal rail, bottom', (t) async {
    if (!fonts) return markTestSkipped('macOS fonts not found');
    await strip(t, Brightness.dark, 'terminal_rail_bottom', compact: {1, 2}, rail: Axis.horizontal, height: 320);
  });
}

Future<void> strip(
  WidgetTester t,
  Brightness b,
  String name, {
  Set<int> compact = const {},
  int current = 0,
  double width = 1200,
  double height = 160,
  Axis? rail,
  List<TabData>? tabs,
}) async {
  tabs ??= const <TabData>[
    (
      id: 1,
      info: TermInfo(title: '!952', action: 'Claude', detail: 'Paywall: restore purchases', project: 'vpn-ios'),
      session: 'Restore purchases after reinstall',
      project: 'Acme VPN',
      dir: '/tmp/a',
      exited: false,
      waiting: false,
      working: true,
    ),
    (
      id: 2,
      info: TermInfo(title: 'jira', action: 'Run', detail: 'Fetch at 18:49'),
      session: null,
      project: null,
      dir: '/tmp/b',
      exited: false,
      waiting: true,
      working: false,
    ),
    (
      id: 3,
      info: TermInfo(title: 'API-65', action: 'Draft', detail: 'Rate limit copy', project: 'backend'),
      session: null,
      project: 'Acme Backend',
      dir: '/tmp/c',
      exited: true,
      waiting: false,
      working: false,
    ),
    (
      id: 4,
      info: TermInfo(title: 'Acme VPN', action: 'Talk', detail: 'Talk about Acme VPN', project: 'vpn-ios'),
      session: 'Fix the breadcrumb overflow on the map page',
      project: 'Acme VPN',
      dir: '/tmp/d',
      exited: false,
      waiting: false,
      working: false,
    ),
  ];
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: deckTheme(b),
      home: Scaffold(
        body: Flex(
          direction: rail == Axis.horizontal ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Column(
                children: [
                  TerminalTabStrip(
                    tabs: tabs,
                    compact: compact,
                    current: current,
                    onSelect: (_) {},
                    onClose: (_) {},
                    onMove: (_, _) {},
                    add: IconButton(onPressed: () {}, icon: const Icon(Icons.add_rounded, size: 18)),
                    trailing: [if (rail == null) IconButton(onPressed: () {}, icon: const Icon(Icons.more_vert_rounded, size: 18))],
                  ),
                  Expanded(
                    child: ColoredBox(color: terminalBackground, child: const SizedBox.expand()),
                  ),
                ],
              ),
            ),
            if (rail != null)
              ProjectRail(
                projects: const [
                  (key: 'vpn-ios', name: 'VPN iOS', logo: null, platforms: ['apple'], waiting: 0),
                  (key: 'backend', name: 'Backend', logo: null, platforms: [], waiting: 0),
                  (key: 'blog', name: 'Blog', logo: null, platforms: [], waiting: 0),
                  (key: 'other', name: 'No project', logo: null, platforms: [], waiting: 1),
                ],
                groups: const [
                  (name: 'Work', keys: {'vpn-ios', 'backend'}),
                  (name: 'Side projects', keys: {'blog'}),
                ],
                selected: compact.isEmpty ? null : const {'vpn-ios'},
                onAll: () {},
                onPick: (_) {},
                axis: rail,
                end: IconButton(onPressed: () {}, icon: const Icon(Icons.more_vert_rounded, size: 18)),
              ),
          ],
        ),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 400));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

const _shells = <TabData>[
  (
    id: 1,
    info: TermInfo(title: 'Acme VPN', action: 'Talk', detail: 'Talk about Acme VPN', project: 'vpn-ios'),
    session: 'Fix the breadcrumb overflow on the map page',
    project: 'Acme VPN',
    dir: '/tmp/d',
    exited: false,
    waiting: false,
    working: false,
  ),
  (
    id: 2,
    info: TermInfo(title: 'Acme VPN', action: 'Shell', detail: '~/code/acme-vpn', project: 'vpn-ios'),
    session: null,
    project: 'Acme VPN',
    dir: '/tmp/d',
    exited: false,
    waiting: false,
    working: false,
  ),
  (id: 3, info: TermInfo(title: 'Shell', detail: '~'), session: null, project: null, dir: '/tmp/e', exited: false, waiting: false, working: false),
];
