import 'dart:io';

import 'package:deck/data/deck_home.dart';
import 'package:deck/data/mcp_servers.dart';
import 'package:deck/data/run_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Settings wins, else the connected Atlassian server, the default name first', () {
    const v2 = 'claude.ai Atlassian (v2 custom connector)';
    expect(pickAtlassian('mine', [v2]), 'mine');
    expect(pickAtlassian(' ', ['claude.ai Slack', v2]), v2);
    expect(pickAtlassian(null, [v2, 'claude.ai Atlassian']), 'claude.ai Atlassian');
    expect(pickAtlassian(null, ['claude.ai Slack']), isNull);
  });

  test('a run remembers the servers that connected', () async {
    final w = RunWatch()
      ..add({
        'type': 'system',
        'subtype': 'init',
        'mcp_servers': [
          {'name': 'claude.ai Atlassian (v2 custom connector)', 'status': 'connected'},
          {'name': 'claude.ai Atlassian Rovo', 'status': 'needs-auth'},
        ],
      });
    expect(w.connected, ['claude.ai Atlassian (v2 custom connector)']);
    expect(w.mcpFailed, ['claude.ai Atlassian Rovo: needs-auth']);
    final dir = await Directory.systemTemp.createTemp('deck');
    addTearDown(() => dir.delete(recursive: true));
    final s = McpServers(DeckHome(dir.path));
    expect(s.read(), isEmpty);
    await s.save(w.connected);
    expect(s.read(), w.connected);
  });
}
