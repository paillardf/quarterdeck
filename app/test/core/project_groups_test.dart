import 'package:deck/core/models/config.dart';
import 'package:deck/core/project_groups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = ProjectConfig(id: 'a', name: 'A'), b = ProjectConfig(id: 'b', name: 'B'), c = ProjectConfig(id: 'c', name: 'C');
  const cfg = DeckConfig(
    projects: [a, b, c],
    groups: [
      ProjectGroup(name: 'Work', projects: ['b', 'gone']),
      ProjectGroup(name: 'Home'),
    ],
  );
  List<String> ids(List<ProjectConfig> ps) => [for (final p in ps) p.id];
  List<String> view(DeckConfig c) => [for (final s in projectSections(c)) '${s.name}: ${ids(s.projects).join(' ')}'];

  test('projects in no group come first, groups skip projects that are gone', () {
    expect(view(cfg), ['null: a c', 'Work: b', 'Home: ']);
  });

  test('a project moves into a group, before another or last', () {
    expect(view(moveProject(cfg, 'a', group: 'Work', before: 'b'))[1], 'Work: a b');
    expect(view(moveProject(cfg, 'c', group: 'Home')), ['null: a', 'Work: b', 'Home: c']);
  });

  test('out of its group it goes where it is dropped among the others', () {
    expect(view(moveProject(cfg, 'b', before: 'a')).first, 'null: b a c');
    expect(view(moveProject(cfg, 'b')).first, 'null: a c b');
  });

  test('groups are added, renamed and removed; names stay unique', () {
    final added = addGroup(cfg, ' Crumbs ', ['b']);
    expect(view(added).skip(1).toList(), ['Work: ', 'Home: ', 'Crumbs: b']);
    expect(addGroup(cfg, 'Work'), cfg);
    expect(renameGroup(cfg, 'Home', 'Work'), cfg);
    expect(renameGroup(cfg, 'Home', 'Perso').groups.last.name, 'Perso');
    expect(view(removeGroup(cfg, 'Work')), ['null: a b c', 'Home: ']);
  });

  test('groups survive a round trip through deck.json', () {
    expect(DeckConfig.fromJson(cfg.toJson()).groups, cfg.groups);
  });
}
