// The terminal's project rail: a click turns a project on or off, a right
// click turns it on alone, a group's name turns its projects on.
import 'package:deck/ui/terminals/terminal_panel.dart';
import 'package:deck/ui/theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('click, right click and group', (t) async {
    final picked = <String>[];
    final only = <Set<String>>[];
    await t.pumpWidget(
      MaterialApp(
        theme: deckTheme(Brightness.dark),
        home: Scaffold(
          body: Row(
            children: [
              const Spacer(),
              ProjectRail(
                projects: const [
                  (key: 'vpn-ios', name: 'VPN iOS', logo: null, platforms: [], waiting: 0),
                  (key: 'backend', name: 'Backend', logo: null, platforms: [], waiting: 0),
                ],
                groups: const [
                  (name: 'Work', keys: {'vpn-ios', 'backend'}),
                ],
                selected: null,
                onAll: () {},
                onPick: picked.add,
                onGroup: only.add,
              ),
            ],
          ),
        ),
      ),
    );
    final backend = find.byTooltip('Backend\nClick to turn it off, right-click for it alone');
    await t.tap(backend);
    expect(picked, ['backend']);
    await t.tap(backend, buttons: kSecondaryButton);
    await t.tap(find.text('Work'));
    expect(only, [
      {'backend'},
      {'vpn-ios', 'backend'},
    ]);
  });
}
