// The MCP servers the last Claude session saw connected, read from its init
// line. claude.ai connectors come and go under new names ("claude.ai
// Atlassian" became "claude.ai Atlassian (v2 custom connector)"), so with no
// connector set in Settings, Deck takes the Atlassian one from here.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/models/config.dart';
import 'deck_home.dart';

class McpServers {
  McpServers(this.home);

  final DeckHome home;

  File get _file => File(p.join(home.cache.path, 'mcp_servers.json'));

  /// Names of the connected servers, as /mcp shows them. Empty before the
  /// first session.
  List<String> read() {
    try {
      return [...(jsonDecode(_file.readAsStringSync()) as List).cast<String>()];
    } on Object {
      return const [];
    }
  }

  Future<void> save(List<String> connected) async {
    if (connected.isEmpty) return;
    await _file.parent.create(recursive: true);
    await _file.writeAsString(jsonEncode(connected));
  }
}

/// The Atlassian connector to use: the one set in Settings, else the one a
/// session last saw connected (the default "claude.ai Atlassian" first),
/// else null, the default.
String? pickAtlassian(String? configured, List<String> connected) {
  if ((configured ?? '').trim().isNotEmpty) return configured;
  final found = [
    for (final s in connected)
      if (s.toLowerCase().contains('atlassian')) s,
  ];
  return found.contains('claude.ai Atlassian') ? 'claude.ai Atlassian' : found.firstOrNull;
}

/// The Jira provider's Atlassian connector, as [pickAtlassian] chooses it.
String? jiraConnector(DeckConfig cfg, DeckHome home) => pickAtlassian(cfg.providers['jira']?.options['connector'], McpServers(home).read());
