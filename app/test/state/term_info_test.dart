// What a terminal tab links back to, and which session it runs.
import 'package:deck/state/terminals.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tab goes back to its review, its project or the board', () {
    expect(const TermInfo(title: '!412', cardKey: 'review:vpn-ios/412').route, '/project/vpn-ios/review/412');
    expect(const TermInfo(title: 'Acme', cardKey: 'talk:vpn-ios:0b5c').route, '/project/vpn-ios');
    expect(const TermInfo(title: 'AVPN-65', cardKey: 'jira:AVPN-65').route, '/');
    expect(const TermInfo(title: 'fix-login', cardKey: 'tree:/tmp/acme/.claude/worktrees/fix-login').route, isNull);
    expect(const TermInfo(title: 'fix-login', cardKey: 'tree:/tmp/x', page: '/project/vpn-ios').route, '/project/vpn-ios');
    expect(const TermInfo(title: 'Quarterdeck').route, isNull);
  });

  test('the page survives a restart', () {
    final info = TermInfo.fromJson(const TermInfo(title: 'fix-login', page: '/project/vpn-ios').toJson());
    expect(info.page, '/project/vpn-ios');
  });

  test('a talk or worktree shows the session title, a card or review its own', () {
    expect(const TermInfo(title: 'Acme', cardKey: 'talk:vpn-ios:0b5c').sessionTitled, isTrue);
    expect(const TermInfo(title: 'fix-login', cardKey: 'tree:/tmp/x').sessionTitled, isTrue);
    expect(const TermInfo(title: 'Quarterdeck').sessionTitled, isTrue);
    expect(const TermInfo(title: '!412', cardKey: 'review:vpn-ios/412').sessionTitled, isFalse);
    expect(const TermInfo(title: 'AVPN-65', cardKey: 'jira:AVPN-65').sessionTitled, isFalse);
  });

  test('the session id comes from the command line', () {
    const id = '0b5c6f2e-1a2b-4c3d-8e9f-0123456789ab';
    expect(sessionIdIn("'claude' '--resume' '$id' '--mcp-config' '{}'"), id);
    expect(sessionIdIn("'claude' '-n' 'Acme talk' '--session-id' '$id'"), id);
    expect(sessionIdIn('claude --resume $id'), id);
    expect(sessionIdIn('claude --continue'), isNull);
  });
}
