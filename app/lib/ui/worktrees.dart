// What a project offers to pick up or start, in the sidebars: its worktrees
// under it on the board; its worktrees and talks on its page, with + for a
// new talk or task. A row gets you back to its Claude session; a new task
// starts in a fresh worktree, without opening the IDE.
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../actions/launcher.dart';
import '../core/models/config.dart';
import '../data/deck_home.dart';
import '../core/classify/time.dart' show ago;
import '../state/project_talks.dart';
import '../state/sessions.dart';
import '../state/settings.dart';
import '../state/terminals.dart';
import '../state/worktrees.dart';
import 'branch_picker.dart';
import 'common.dart';
import 'parts.dart';
import 'theme.dart';

/// Asks for a task name, the branch it starts from (develop by default when
/// there is one) and the project when [project] is null, then starts it in
/// a new worktree.
Future<void> newTask(BuildContext context, WidgetRef ref, {ProjectConfig? project}) async {
  final cfg = await ref.read(settingsProvider.future);
  if (!context.mounted) return;
  final projects = [
    for (final p in cfg.projects)
      if (p.dir != null) p,
  ];
  if (projects.isEmpty) return showToast(context, 'Set a project folder in Settings first.');
  final tasks = ref.read(worktreeTasksProvider.notifier);
  final picked = await showDialog<(ProjectConfig, String, String?)>(
    context: context,
    builder: (_) => NewTaskDialog(projects: projects, project: project ?? projects.first, choose: project == null, sources: tasks.sources),
  );
  if (picked == null) return;
  try {
    await tasks.start(picked.$1, picked.$2, base: picked.$3);
  } catch (e) {
    if (context.mounted) showToast(context, 'Could not start the task: $e');
  }
}

/// Asks for a task's name, the branch it starts from and its project.
/// Pops (project, name, source branch).
class NewTaskDialog extends StatefulWidget {
  const NewTaskDialog({super.key, required this.projects, required this.project, required this.choose, required this.sources});

  final List<ProjectConfig> projects;
  final ProjectConfig project;

  /// The branches a task in a project may start from, and the default one.
  final Future<({List<String> choices, String base})> Function(ProjectConfig) sources;

  /// Show the project picker.
  final bool choose;

  @override
  State<NewTaskDialog> createState() => NewTaskDialogState();
}

class NewTaskDialogState extends State<NewTaskDialog> {
  late var _project = widget.project;
  final _name = TextEditingController();

  /// The branches of [_project]; null while they load or when git failed.
  List<String>? _choices;

  /// The branch the task starts from; null leaves the default to [WorktreeTasks.start].
  String? _base;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final project = _project;
    setState(() {
      _choices = null;
      _base = null;
    });
    try {
      final s = await widget.sources(project);
      if (mounted && _project == project) {
        setState(() {
          _choices = s.choices;
          _base = s.base;
        });
      }
    } catch (_) {
      // The task then starts from the default branch.
    }
  }

  Future<void> _pickBase() async {
    final choices = _choices, base = _base;
    if (choices == null || base == null) return;
    final picked = await pickBranch(context, choices, base, title: 'Start from');
    if (picked != null && mounted) setState(() => _base = picked);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _start() {
    if (taskBranch(_name.text).isNotEmpty) Navigator.pop(context, (_project, _name.text, _base));
  }

  @override
  Widget build(BuildContext context) {
    final branch = taskBranch(_name.text);
    return AlertDialog(
      title: const Text('New Task'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.choose) ...[
              DropdownButtonFormField<ProjectConfig>(
                initialValue: _project,
                decoration: const InputDecoration(labelText: 'Project'),
                items: [for (final p in widget.projects) DropdownMenuItem(value: p, child: Text(p.name))],
                onChanged: (p) {
                  if (p == null || p == _project) return;
                  _project = p;
                  _load();
                },
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Branch', hintText: 'feat/AVPN-123 or a few words'),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _start(),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _choices == null ? null : _pickBase,
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'From', suffixIcon: Icon(Icons.unfold_more_rounded, size: 18)),
                child: Text(_base ?? 'Default branch', style: mono(context.t.bodyMedium!)),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              branch.isEmpty
                  ? 'A new branch from ${_base ?? 'the default branch'}, in its own worktree, with a Claude session in it.'
                  : 'Branch $branch in ${tildeHome(_project.dir!)}/$worktreesDir/${branch.replaceAll('/', '-')}',
              style: context.t.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: branch.isEmpty ? null : _start, child: const Text('Start')),
      ],
    );
  }
}

/// One worktree as a sidebar row: its branch, ✎ when edits are not
/// committed, a dot while its session runs (orange when it waits for you).
/// A click goes back to its session.
class WorktreeRow extends ConsumerWidget {
  const WorktreeRow({super.key, required this.worktree, required this.project, this.indent = 0});

  final Worktree worktree;
  final ProjectConfig? project;
  final double indent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c, w = worktree;
    final tab = worktreeTab(ref.watch(terminalsProvider), w);
    return Tooltip(
      message: [tildeHome(w.path), if (w.uncommitted > 0) '${w.uncommitted} files not committed'].join('\n'),
      waitDuration: const Duration(milliseconds: 600),
      child: OnHover(
        builder: (on) => SidebarRow(
          label: worktreeName(w),
          indent: indent,
          selected: false,
          leading: Icon(Icons.call_split_rounded, size: 16, color: c.label2),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (w.uncommitted > 0) Icon(Icons.edit_outlined, size: 12, color: c.orange),
              if (tab != null) ...[const SizedBox(width: 6), _Dot(waiting: tab.waiting)],
              Visibility.maintain(
                visible: on,
                child: _Menu(worktree: w, project: project, running: tab != null),
              ),
            ],
          ),
          onTap: () => _resume(context, ref, w),
        ),
      ),
    );
  }
}

/// The worktrees of [project], indented under its row in the board's
/// Projects.
class ProjectWorktrees extends ConsumerWidget {
  const ProjectWorktrees({super.key, required this.project});

  final ProjectConfig project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = [
      for (final w in ref.watch(worktreesProvider).value ?? const <Worktree>[])
        if (w.project == project.id) w,
    ];
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final w in list) WorktreeRow(worktree: w, project: project, indent: 18)],
    );
  }
}

/// What a project's page offers to pick up or start: its worktrees, its
/// talks (the title Claude gave them, how long ago), and + for a new talk
/// on the main checkout or a new task in a worktree. What runs lives in the
/// terminal's tabs; a row here goes back to it.
class ProjectSessions extends ConsumerWidget {
  const ProjectSessions({super.key, required this.project});

  final ProjectConfig project;

  /// Talks listed, the most recent first.
  static const _talks = 5;

  Future<void> _talk(BuildContext context, WidgetRef ref, {String? resume}) async {
    try {
      await ref.read(projectTalkerProvider.notifier).open(project, resume: resume);
    } catch (e) {
      if (context.mounted) showToast(context, 'Could not start the talk: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final terms = ref.watch(terminalsProvider);
    final trees = [
      for (final w in ref.watch(worktreesProvider).value ?? const <Worktree>[])
        if (w.project == project.id) w,
    ];
    final talks = ref.watch(projectTalksProvider(project.id)).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SidebarSection('Sessions')),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: PopupMenuButton<bool>(
                tooltip: 'New session',
                iconSize: 18,
                padding: EdgeInsets.zero,
                icon: Icon(Icons.add_rounded, color: c.blue),
                onSelected: (task) => task ? newTask(context, ref, project: project) : _talk(context, ref),
                itemBuilder: (_) => [
                  PopupMenuItem(value: false, child: _MenuLine(Icons.forum_outlined, 'Talk about ${project.name}', 'On the main checkout')),
                  const PopupMenuItem(value: true, child: _MenuLine(Icons.call_split_rounded, 'New task…', 'A new branch in its own worktree')),
                ],
              ),
            ),
          ],
        ),
        for (final w in trees) WorktreeRow(worktree: w, project: project),
        for (final t in talks.take(_talks))
          Builder(
            builder: (context) {
              final tab = terms.running(talkKey(project.id, t.id));
              final title = ref.watch(sessionProgressProvider(t.id)).value?.title;
              return SidebarRow(
                label: title ?? 'Talk',
                selected: false,
                dim: tab == null,
                leading: Icon(Icons.forum_outlined, size: 16, color: c.label2),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(ago(t.at, clock.now()), style: context.t.bodySmall),
                    if (tab != null) ...[const SizedBox(width: 6), _Dot(waiting: tab.waiting)],
                  ],
                ),
                onTap: tab != null ? () => ref.read(terminalsProvider.notifier).focus(tab) : () => _talk(context, ref, resume: t.id),
              );
            },
          ),
        if (trees.isEmpty && talks.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
            child: Text('Nothing yet: start a talk or a task with +.', style: context.t.bodySmall),
          ),
      ],
    );
  }
}

/// A menu entry with a line under its label.
class _MenuLine extends StatelessWidget {
  const _MenuLine(this.icon, this.label, this.detail);
  final IconData icon;
  final String label, detail;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          Text(detail, style: context.t.bodySmall),
        ],
      ),
    ],
  );
}

/// A running session: green, orange when it waits for you.
class _Dot extends StatelessWidget {
  const _Dot({required this.waiting});
  final bool waiting;

  @override
  Widget build(BuildContext context) => CircleAvatar(radius: 3.5, backgroundColor: waiting ? context.c.orange : context.c.green);
}

Future<void> _resume(BuildContext context, WidgetRef ref, Worktree w) async {
  try {
    await ref.read(worktreeTasksProvider.notifier).resume(w);
  } catch (e) {
    if (context.mounted) showToast(context, 'Could not resume ${worktreeName(w)}: $e');
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.worktree, required this.project, required this.running});

  final Worktree worktree;
  final ProjectConfig? project;
  final bool running;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = worktree;
    return PopupMenuButton<String>(
      tooltip: 'More',
      iconSize: 16,
      style: IconButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(24, 24),
        fixedSize: const Size(24, 24),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(Icons.more_horiz_rounded, color: context.c.label2),
      onSelected: (v) async {
        switch (v) {
          case 'resume':
            await _resume(context, ref, w);
          case 'ide':
            final cfg = await ref.read(settingsProvider.future);
            await openInIde(project?.ide ?? cfg.actions.ide, w.path, '', null);
          case 'folder':
            await showFolder(w.path);
          case 'remove':
            final ok = await confirm(
              context,
              title: 'Remove Worktree',
              text: 'Deletes the folder ${tildeHome(w.path)}. The branch ${w.branch ?? ''} and its commits stay.',
              action: 'Remove',
              destructive: true,
            );
            if (!ok) return;
            try {
              await ref.read(worktreeTasksProvider.notifier).remove(w);
            } catch (e) {
              if (context.mounted) showToast(context, w.uncommitted > 0 ? 'It has edits not committed: commit or drop them first.' : '$e');
            }
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'resume', child: Text(running ? 'Show Session' : 'Resume Claude')),
        const PopupMenuItem(value: 'ide', child: Text('Open in IDE')),
        PopupMenuItem(value: 'folder', child: Text(showFolderLabel)),
        PopupMenuItem(value: 'remove', enabled: !running, child: const Text('Remove Worktree…')),
      ],
    );
  }
}
