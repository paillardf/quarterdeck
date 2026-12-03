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

  test('the session id comes from the command line', () {
    const id = '0b5c6f2e-1a2b-4c3d-8e9f-0123456789ab';
    expect(sessionIdIn("'claude' '--resume' '$id' '--mcp-config' '{}'"), id);
    expect(sessionIdIn("'claude' '-n' 'Acme talk' '--session-id' '$id'"), id);
    expect(sessionIdIn('claude --resume $id'), id);
    expect(sessionIdIn('claude --continue'), isNull);
  });

  test('after /clear, the restore line resumes the new session', () {
    const old = '0b5c6f2e-1a2b-4c3d-8e9f-0123456789ab', now = '7d1e2f3a-4b5c-4d6e-8f70-112233445566';
    expect(resumingIn('claude --resume $old', now), 'claude --resume $now');
    expect(resumingIn("'claude' '--resume' '$old' '--append-system-prompt' 'Acme'", now), "'claude' '--resume' '$now' '--append-system-prompt' 'Acme'");
    expect(resumingIn("'claude' '-n' 'Acme talk' '--session-id' '$old'", now), "'claude' '-n' 'Acme talk' '--resume' '$now'");
    expect(resumingIn('claude --continue', now), 'claude --continue');
  });
}
