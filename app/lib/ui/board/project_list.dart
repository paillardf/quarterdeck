// The Projects of the board's sidebar, in groups (work, personal...). A click
// opens a project, ⌘-click adds it to the board filter, a click on a group
// filters the board to all of its projects. Projects are dragged between
// groups, or moved with its menu (⋯ or a right click), which also starts a
// session or a task and opens the folder. Each project's worktrees sit under it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/config.dart';
import '../../core/project_groups.dart';
import '../../state/board_filter.dart';
import '../../state/project_info.dart';
import '../../state/settings.dart';
import '../../state/ui_memory.dart';
import '../common.dart';
import '../parts.dart';
import '../project/project_logo.dart';
import '../project/project_screen.dart' show goProject;
import '../../actions/launcher.dart' show openInIde, showFolder, showFolderLabel;
import '../../state/project_talks.dart';
import '../theme.dart';
import '../worktrees.dart';

class ProjectList extends ConsumerStatefulWidget {
  const ProjectList({super.key, required this.cfg});
  final DeckConfig cfg;

  @override
  ConsumerState<ProjectList> createState() => _ProjectListState();
}

class _ProjectListState extends ConsumerState<ProjectList> {
  /// A project is being dragged: the drop places light up.
  var _dragging = false;
  String? _hover;

  Future<void> _edit(DeckConfig Function(DeckConfig) edit) => ref.read(settingsProvider.notifier).change(edit);

  void _move(String id, {String? group, String? before}) => _edit((c) => moveProject(c, id, group: group, before: before));

  Future<void> _newGroup([String? project]) async {
    final name = await ask(context, title: 'New group', hint: 'Work, Personal…', lines: 1);
    if (name == null || name.trim().isEmpty) return;
    await _edit((c) => addGroup(c, name, [?project]));
  }

  Future<void> _rename(String group) async {
    final name = await ask(context, title: 'Rename group', text: group, lines: 1);
    if (name == null || name.trim().isEmpty || name.trim() == group) return;
    final memory = ref.read(uiMemoryProvider);
    if (memory.folded.contains(group)) {
      memory
        ..setFolded(group, false)
        ..setFolded(name.trim(), true);
    }
    await _edit((c) => renameGroup(c, group, name));
  }

  /// The menu of project [p], at [at] (its ⋯ or a right click): a new talk
  /// or task, its folder in the IDE or Finder, and which group it goes in.
  Future<void> _menu(ProjectConfig p, Offset at, String? group) async {
    const none = '\u0000none', fresh = '\u0000new', talk = '\u0000talk', task = '\u0000task', ide = '\u0000ide', folder = '\u0000folder';
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
      items: [
        if (p.dir != null) ...[
          const PopupMenuItem(value: talk, child: _Item(Icons.forum_outlined, 'New session')),
          const PopupMenuItem(value: task, child: _Item(Icons.call_split_rounded, 'New task in a worktree…')),
          const PopupMenuDivider(),
          const PopupMenuItem(value: ide, child: _Item(Icons.code_rounded, 'Open in IDE')),
          PopupMenuItem(value: folder, child: _Item(Icons.folder_open_outlined, showFolderLabel)),
          const PopupMenuDivider(),
        ],
        PopupMenuItem(enabled: false, child: Text('Move ${p.name} to', style: context.t.bodySmall)),
        for (final g in widget.cfg.groups) CheckedPopupMenuItem(value: g.name, checked: g.name == group, child: Text(g.name)),
        if (group != null) const PopupMenuItem(value: none, child: Text('No group')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: fresh, child: Text('New group…')),
      ],
    );
    if (!mounted) return;
    switch (picked) {
      case null:
        return;
      case talk:
        try {
          await ref.read(projectTalkerProvider.notifier).open(p);
        } catch (e) {
          if (mounted) showToast(context, 'Could not start the session: $e');
        }
      case task:
        return newTask(context, ref, project: p);
      case ide:
        return openInIde(p.ide ?? widget.cfg.actions.ide, p.dir!, '', null);
      case folder:
        return showFolder(p.dir!);
      case fresh:
        return _newGroup(p.id);
      case none:
        return _move(p.id);
      case final g when g != group:
        return _move(p.id, group: g);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, cfg = widget.cfg;
    final filter = ref.watch(boardFilterStateProvider);
    final memory = ref.watch(uiMemoryProvider);
    final home = ref.watch(homeProvider);
    void setProjects(Set<String> ids) => ref.read(boardFilterStateProvider.notifier).set(filter.copyWith(projects: ids));

    Widget row(ProjectConfig p, String? group) {
      final tile = SidebarRow(
        label: p.name,
        selected: filter.projects.contains(p.id),
        leading: ProjectLogo(
          file: logoFile(home, p),
          platforms: p.platforms,
          fallback: Icon(Icons.folder_outlined, size: 18, color: c.label2),
        ),
        // Only on the row under the pointer; its space is kept so names do not move.
        trailing: Visibility.maintain(
          visible: _hover == p.id,
          child: Builder(
            builder: (context) => IconButton(
              tooltip: 'More',
              iconSize: 16,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              icon: Icon(Icons.more_horiz_rounded, color: c.label2),
              onPressed: () {
                final box = context.findRenderObject()! as RenderBox;
                _menu(p, box.localToGlobal(box.size.bottomLeft(Offset.zero)), group);
              },
            ),
          ),
        ),
        onTap: () {
          if (!addsToSelection()) return goProject(context, p.id);
          final ids = {...filter.projects};
          setProjects(ids.remove(p.id) ? ids : (ids..add(p.id)));
        },
      );
      return Draggable<String>(
        data: p.id,
        onDragStarted: () => setState(() => _dragging = true),
        onDragEnd: (_) => setState(() => _dragging = false),
        feedback: Material(
          color: c.card,
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProjectLogo(
                  file: logoFile(home, p),
                  platforms: p.platforms,
                  fallback: Icon(Icons.folder_outlined, size: 18, color: c.label2),
                ),
                const SizedBox(width: 8),
                Text(p.name, style: context.t.bodyMedium!.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: .4, child: tile),
        // Dropped on a project: goes before it, in its group.
        child: DragTarget<String>(
          onWillAcceptWithDetails: (d) => d.data != p.id,
          onAcceptWithDetails: (d) => _move(d.data, group: group, before: p.id),
          builder: (_, hover, _) => MouseRegion(
            onEnter: (_) => setState(() => _hover = p.id),
            onExit: (_) => setState(() => _hover = _hover == p.id ? null : _hover),
            child: GestureDetector(
              onSecondaryTapUp: (d) => _menu(p, d.globalPosition, group),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: hover.isEmpty ? Colors.transparent : c.blue, width: 2)),
                ),
                child: tile,
              ),
            ),
          ),
        ),
      );
    }

    final sections = projectSections(cfg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dropped on the heading: out of its group.
        DragTarget<String>(
          onAcceptWithDetails: (d) => _move(d.data),
          builder: (_, hover, _) => Container(
            decoration: BoxDecoration(color: hover.isEmpty ? null : c.blue.withValues(alpha: .12), borderRadius: BorderRadius.circular(6)),
            child: Row(
              children: [
                const Expanded(child: SidebarSection('Projects')),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: IconButton(
                    tooltip: 'New group',
                    visualDensity: VisualDensity.compact,
                    iconSize: 16,
                    color: c.label3,
                    onPressed: _newGroup,
                    icon: const Icon(Icons.create_new_folder_outlined),
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final p in sections.first.projects) ...[row(p, null), ProjectWorktrees(project: p)],
        for (final s in sections.skip(1)) ...[
          _GroupHeader(
            name: s.name!,
            count: s.projects.length,
            folded: memory.folded.contains(s.name),
            dropping: _dragging,
            selected: filter.projects.isNotEmpty && _same(filter.projects, {for (final p in s.projects) p.id}),
            onTap: () {
              final ids = {for (final p in s.projects) p.id};
              if (ids.isEmpty) return;
              setProjects(_same(filter.projects, ids) ? {} : ids);
            },
            onFold: () => setState(() => memory.setFolded(s.name!, !memory.folded.contains(s.name))),
            onRename: () => _rename(s.name!),
            onRemove: () => _edit((c) => removeGroup(c, s.name!)),
            onDrop: (id) => _move(id, group: s.name),
          ),
          if (!memory.folded.contains(s.name))
            for (final p in s.projects) ...[row(p, s.name), ProjectWorktrees(project: p)],
        ],
      ],
    );
  }
}

/// A group's heading: a fold arrow, its name, how many projects. A click
/// filters the board to its projects; a project dropped on it goes last in it.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.name,
    required this.count,
    required this.folded,
    required this.dropping,
    required this.selected,
    required this.onTap,
    required this.onFold,
    required this.onRename,
    required this.onRemove,
    required this.onDrop,
  });
  final String name;
  final int count;
  final bool folded, dropping, selected;
  final VoidCallback onTap, onFold, onRename, onRemove;
  final void Function(String id) onDrop;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DragTarget<String>(
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (_, hover, _) => OnHover(
        builder: (on) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Material(
            color: hover.isNotEmpty
                ? c.blue.withValues(alpha: .12)
                : selected
                ? c.fill
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: dropping && hover.isEmpty ? c.sep : Colors.transparent),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: SizedBox(
                height: 30,
                child: Row(
                  children: [
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onFold,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(folded ? Icons.chevron_right_rounded : Icons.expand_more_rounded, size: 16, color: c.label2),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: context.t.bodyMedium!.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: c.label2),
                      ),
                    ),
                    if (folded) Text('$count', style: context.t.bodySmall),
                    Visibility.maintain(
                      visible: on,
                      child: PopupMenuButton<VoidCallback>(
                        tooltip: 'Group',
                        iconSize: 16,
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(24, 24),
                          fixedSize: const Size(24, 24),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(Icons.more_horiz_rounded, color: c.label3),
                        onSelected: (f) => f(),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: onRename, child: const Text('Rename…')),
                          PopupMenuItem(value: onRemove, child: const Text('Remove group')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A menu entry with its icon.
class _Item extends StatelessWidget {
  const _Item(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(children: [Icon(icon, size: 18), const SizedBox(width: 10), Text(label)]);
}

bool _same(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);
