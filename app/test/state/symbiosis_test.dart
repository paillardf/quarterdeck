import 'package:deck/core/models/board_filter.dart';
import 'package:deck/core/models/config.dart';
import 'package:deck/state/symbiosis.dart';
import 'package:deck/state/terminals.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the screen is about the project of its page, or the board filter', () {
    expect(screenProjects(Uri.parse('/project/acme?tab=mrs'), const BoardFilter()), {'acme'});
    expect(screenProjects(Uri.parse('/project/acme/review/gitlab-4'), const BoardFilter(projects: {'x'})), {'acme'});
    expect(screenProjects(Uri.parse('/'), const BoardFilter(projects: {'a', 'b'})), {'a', 'b'});
    expect(screenProjects(Uri.parse('/'), const BoardFilter()), isNull);
    expect(screenProjects(Uri.parse('/settings'), const BoardFilter(projects: {'a'})), isNull);
  });

  test('a tab belongs to its project, the project of its page or folder, or none', () {
    const projects = [ProjectConfig(id: 'acme', name: 'Acme', dir: '/work/acme'), ProjectConfig(id: 'web', name: 'Web', dir: '/work/acme/web')];
    String of(TermInfo i, [String dir = '/tmp']) => tabProject(i, dir, projects);
    expect(of(const TermInfo(title: 't', project: 'x')), 'x');
    expect(of(const TermInfo(title: 't', cardKey: 'talk:acme:1')), 'acme');
    expect(of(const TermInfo(title: 't', cardKey: 'review:acme/gitlab-4')), 'acme');
    expect(of(const TermInfo(title: 't', page: '/project/acme')), 'acme');
    // A worktree tab saved before tabs recorded their project: by its folder.
    expect(of(const TermInfo(title: 'feat/x', cardKey: 'tree:/work/acme/.claude/worktrees/x'), '/work/acme/.claude/worktrees/x'), 'acme');
    expect(of(const TermInfo(title: 't'), '/work/acme/web/src'), 'web');
    expect(of(const TermInfo(title: 't'), '/work/acme-old'), 'other');
    expect(of(const TermInfo(title: 'jira', action: 'Run')), 'other');
    expect(TermInfo.fromJson(const TermInfo(title: 't', project: 'acme').toJson()).project, 'acme');
  });
}
