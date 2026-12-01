// Project groups (work, personal...): how the sidebar lists the projects, and
// the edits a drag or a group menu makes to the config.
import 'models/config.dart';

/// The sidebar's sections: the projects in no group first, under no header
/// (null name), then each group with its projects, in the order kept.
/// A group lists only the projects that still exist.
List<({String? name, List<ProjectConfig> projects})> projectSections(DeckConfig cfg) {
  final byId = {for (final p in cfg.projects) p.id: p};
  final grouped = {for (final g in cfg.groups) ...g.projects};
  return [
    (
      name: null,
      projects: [
        for (final p in cfg.projects)
          if (!grouped.contains(p.id)) p,
      ],
    ),
    for (final g in cfg.groups) (name: g.name, projects: [for (final id in g.projects) ?byId[id]]),
  ];
}

/// [cfg] with project [id] moved into [group] (null: out of every group),
/// before project [before] there, or last.
DeckConfig moveProject(DeckConfig cfg, String id, {String? group, String? before}) {
  if (id == before) return cfg;
  List<T> place<T>(List<T> list, T item, bool Function(T) isBefore) {
    final out = [...list];
    final at = before == null ? -1 : out.indexWhere(isBefore);
    return out..insert(at < 0 ? out.length : at, item);
  }

  final groups = [
    for (final g in cfg.groups)
      g.copyWith(
        projects: g.name == group ? place(g.projects.where((p) => p != id).toList(), id, (p) => p == before) : g.projects.where((p) => p != id).toList(),
      ),
  ];
  if (group != null) return cfg.copyWith(groups: groups);
  // Out of the groups: the projects list keeps the order of those in none.
  final p = cfg.projects.where((p) => p.id == id).firstOrNull;
  if (p == null) return cfg.copyWith(groups: groups);
  return cfg.copyWith(groups: groups, projects: place([...cfg.projects]..remove(p), p, (q) => q.id == before));
}

/// [cfg] with a new group [name], holding [projects] taken out of their
/// groups. Unchanged when the name is blank or taken.
DeckConfig addGroup(DeckConfig cfg, String name, [List<String> projects = const []]) {
  name = name.trim();
  if (name.isEmpty || cfg.groups.any((g) => g.name == name)) return cfg;
  return cfg.copyWith(
    groups: [
      for (final g in cfg.groups)
        g.copyWith(
          projects: [
            for (final p in g.projects)
              if (!projects.contains(p)) p,
          ],
        ),
      ProjectGroup(name: name, projects: projects),
    ],
  );
}

/// [cfg] with group [from] named [to]. Unchanged when the name is blank or taken.
DeckConfig renameGroup(DeckConfig cfg, String from, String to) {
  to = to.trim();
  if (to.isEmpty || cfg.groups.any((g) => g.name == to)) return cfg;
  return cfg.copyWith(groups: [for (final g in cfg.groups) g.name == from ? g.copyWith(name: to) : g]);
}

/// [cfg] without group [name]: its projects go back to no group.
DeckConfig removeGroup(DeckConfig cfg, String name) => cfg.copyWith(
  groups: [
    for (final g in cfg.groups)
      if (g.name != name) g,
  ],
);
