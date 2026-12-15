// The Deck terminal as a tool window, like IntelliJ's: docked at the bottom
// or on the right of every screen, resized by dragging its edge.
import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:xterm2/xterm.dart';

import '../../core/projects.dart' show otherProject;
import '../../data/deck_home.dart' show expandHome, userHome;
import '../../state/board_filter.dart';
import '../../state/project_info.dart' show logoFile;
import '../../state/project_talks.dart';
import '../../state/sessions.dart';
import '../../state/terminals.dart';
import '../../core/models/config.dart';
import '../../state/settings.dart';
import '../../state/symbiosis.dart';
import '../project/project_logo.dart';
import '../common.dart';
import '../theme.dart';
import '../worktrees.dart' show newTask;

/// Puts [child] next to the terminal panel when the panel is shown. Hidden,
/// a pill on the window edge brings it back, on every screen. ⌘J (Ctrl+J
/// elsewhere) shows or hides it; ⌘T opens a shell; ⌘⇧T reopens the last
/// tab closed.
class TerminalDock extends ConsumerStatefulWidget {
  const TerminalDock({super.key, required this.child, this.project});
  final Widget child;

  /// Id of the project the screen shows, so + starts a session there.
  final String? project;

  @override
  ConsumerState<TerminalDock> createState() => _TerminalDockState();
}

class _TerminalDockState extends ConsumerState<TerminalDock> {
  /// Size the dragged edge asks for, in pixels, while it is dragged.
  double? _raw;

  /// The edge is dragged far enough that the panel hides on release.
  var _closing = false;

  /// The smallest panel: dragged smaller, it fades and hides on release.
  static const _hideBelow = 200.0;

  /// Dragged to within this of the far side, the panel goes full size. It is
  /// also the least the content keeps beside the panel.
  static const _fullWithin = 240.0;

  @override
  void initState() {
    super.initState();
    // A global handler: the focused terminal would take the key otherwise.
    HardwareKeyboard.instance.addHandler(_onKey);
    // The sessions that ran when Deck quit come back, in their tabs.
    Future.microtask(() => ref.read(terminalsProvider.notifier).restore());
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    final k = HardwareKeyboard.instance;
    if (e is! KeyDownEvent || !(Platform.isMacOS ? k.isMetaPressed : k.isControlPressed) || k.isAltPressed) return false;
    final notifier = ref.read(terminalsProvider.notifier);
    if (e.logicalKey == LogicalKeyboardKey.keyJ && !k.isShiftPressed) {
      notifier.toggle();
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.keyT && !k.isShiftPressed) {
      final cfg = ref.read(settingsProvider).value ?? const DeckConfig();
      unawaited(openShellIn(ref, cfg, widget.project));
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.keyT && k.isShiftPressed && ref.read(terminalsProvider).closed.isNotEmpty) {
      unawaited(notifier.reopen());
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(settingsProvider).value ?? const DeckConfig();
    final right = cfg.actions.terminalDock == 'right';
    final terms = ref.watch(terminalsProvider);
    final notifier = ref.read(terminalsProvider.notifier);
    // Into a project with Symbiosis on: its tab comes forward, if it has one.
    ref.listen(symbiosisContextProvider, (_, ctx) {
      final t = ref.read(terminalsProvider);
      bool inside(TermTab x) => ctx!.contains(tabProject(x.info, x.dir, cfg.projects));
      if (ctx == null || t.selected == null || inside(t.selected!)) return;
      final i = t.tabs.indexWhere(inside);
      if (i >= 0) notifier.select(i);
    });
    return LayoutBuilder(
      builder: (context, box) {
        final total = right ? box.maxWidth : box.maxHeight;
        final max = total - _fullWithin;
        final share = terms.dragged ?? (right ? cfg.actions.terminalRight : cfg.actions.terminalBottom);
        final size = terms.full ? total - _edge : (share * total).clamp(_hideBelow, max < _hideBelow ? _hideBelow : max);
        // Dragged near the far side the panel snaps to full size, like the
        // arrow; dragged near its own edge it fades and hides on release.
        // [_raw] is where the pointer would put it, past the limits too.
        void drag(double delta) {
          final raw = _raw = (_raw ?? size) - delta;
          final closing = raw < _hideBelow;
          if (closing != _closing) setState(() => _closing = closing);
          if (raw > total - _fullWithin) {
            if (!terms.full) notifier.setFull(true);
          } else {
            notifier.resize(raw.clamp(_hideBelow, max < _hideBelow ? _hideBelow : max) / total);
          }
        }

        Future<void> release() async {
          _raw = null;
          if (_closing) {
            setState(() => _closing = false);
            notifier.resize(null);
            return notifier.toggle();
          }
          // Full size keeps the saved size to come back to.
          if (terms.full) return notifier.resize(null);
          final s = size / total;
          await ref
              .read(settingsProvider.notifier)
              .change(
                (c) => c.copyWith(
                  actions: right ? c.actions.copyWith(terminalRight: s) : c.actions.copyWith(terminalBottom: s),
                ),
              );
          notifier.resize(null);
        }

        final edge = MouseRegion(
          cursor: right ? SystemMouseCursors.resizeColumn : SystemMouseCursors.resizeRow,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => drag(right ? d.delta.dx : d.delta.dy),
            onPanEnd: (_) => release(),
            onPanCancel: () => _raw = null,
            child: SizedBox(
              width: right ? _edge : null,
              height: right ? null : _edge,
              child: const Center(child: Divider(height: 1, thickness: 1)),
            ),
          ),
        );
        final panel = SizedBox(
          width: right ? size : null,
          height: right ? null : size,
          child: Opacity(
            opacity: _closing ? .4 : 1,
            child: _Panel(right: right, cfg: cfg, project: widget.project),
          ),
        );
        // The content stays first in the same Flex whether the panel shows,
        // hides or goes full size, so it keeps its state.
        final content = Expanded(
          child: Offstage(offstage: terms.shown && terms.full, child: widget.child),
        );
        final Widget pill;
        final double at;
        if (terms.shown) {
          // On the edge, centered across it, over both sides.
          at = (total - size - _edge / 2 - _EdgePill.thickness / 2).clamp(0.0, total - _EdgePill.thickness);
          pill = _EdgePill(right: right, full: terms.full, onFull: notifier.setFull, onHide: notifier.toggle);
        } else {
          at = total - _EdgePill.thickness - 4;
          pill = _ShowPill(right: right, tabs: terms.tabs.length, waiting: terms.waitingCount, onTap: notifier.toggle);
        }
        // The Symbiosis switch rides beside the pill, on every screen.
        final pills = Flex(
          direction: right ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [const _SymbiosisPill(), const SizedBox(width: 6, height: 6), pill],
        );
        return Stack(
          children: [
            Flex(
              direction: right ? Axis.horizontal : Axis.vertical,
              children: [
                content,
                if (terms.shown) ...[edge, panel],
              ],
            ),
            if (right)
              Positioned(
                top: 0,
                bottom: 0,
                left: at,
                child: Center(child: pills),
              )
            else
              Positioned(
                left: 0,
                right: 0,
                top: at,
                child: Center(child: pills),
              ),
          ],
        );
      },
    );
  }
}

/// The hidden panel, on the window edge where it docks: the tabs it holds,
/// orange when one waits for you. A click shows it.
class _ShowPill extends StatelessWidget {
  const _ShowPill({required this.right, required this.tabs, required this.waiting, required this.onTap});
  final bool right;
  final int tabs, waiting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final label = ['Terminals', if (waiting > 0) '$waiting waiting' else if (tabs > 0) '$tabs'].join(' · ');
    final pill = Material(
      color: waiting > 0 ? c.waitingTint(c.card) : c.card,
      shape: StadiumBorder(side: BorderSide(color: waiting > 0 ? c.orange : c.sep)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: _EdgePill.thickness,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.keyboard_arrow_up_rounded, size: 16, color: c.label2),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: context.t.bodySmall!.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: waiting > 0 ? c.orange : c.label2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Tooltip(
      message: Platform.isMacOS ? 'Show terminals (⌘J)' : 'Show terminals (Ctrl+J)',
      waitDuration: const Duration(milliseconds: 500),
      // Docked on the right it stands on the right edge, read bottom to top.
      child: right ? RotatedBox(quarterTurns: 3, child: pill) : pill,
    );
  }
}

/// Turns Symbiosis on or off: with it on, the tabs of the project on screen
/// show in full and the others shrink to icons. Blue while on.
class _SymbiosisPill extends ConsumerWidget {
  const _SymbiosisPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c, on = ref.watch(symbiosisProvider);
    return Tooltip(
      message: on
          ? 'Symbiosis is on: the tabs of the project on screen show in full, the others as icons. Click to show them all.'
          : 'Symbiosis: show the tabs of the project on screen in full, the others as icons',
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: on ? c.blue.withValues(alpha: .14) : c.card,
        shape: StadiumBorder(side: BorderSide(color: on ? c.blue : c.sep)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: ref.read(symbiosisProvider.notifier).toggle,
          child: SizedBox(
            height: _EdgePill.thickness,
            width: _EdgePill.thickness + 8,
            child: Icon(Icons.join_inner_rounded, size: 14, color: on ? c.blue : c.label2),
          ),
        ),
      ),
    );
  }
}

/// Thickness of the drag edge between the content and the panel.
const _edge = 5.0;

/// On the edge: an arrow toward the content gives the panel the whole window,
/// an arrow toward the terminal hides it. At full size the first one restores.
/// Its arrows are faint until the mouse is over it.
class _EdgePill extends StatefulWidget {
  const _EdgePill({required this.right, required this.full, required this.onFull, required this.onHide});
  final bool right, full;
  final void Function(bool) onFull;
  final VoidCallback onHide;

  static const thickness = 22.0;

  @override
  State<_EdgePill> createState() => _EdgePillState();
}

class _EdgePillState extends State<_EdgePill> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c, right = widget.right, full = widget.full;
    // Toward the content: up, or left when docked on the right.
    final toContent = right ? Icons.keyboard_arrow_left_rounded : Icons.keyboard_arrow_up_rounded;
    final toTerminal = right ? Icons.keyboard_arrow_right_rounded : Icons.keyboard_arrow_down_rounded;
    final hideAll = right ? Icons.keyboard_double_arrow_right_rounded : Icons.keyboard_double_arrow_down_rounded;
    Widget button(IconData icon, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox.square(
          dimension: _EdgePill.thickness,
          child: Icon(icon, size: 16, color: _hover ? c.label : c.label3),
        ),
      ),
    );
    final buttons = [
      if (full) button(toTerminal, 'Restore', () => widget.onFull(false)) else button(toContent, 'Full size', () => widget.onFull(true)),
      button(full ? hideAll : toTerminal, 'Hide', widget.onHide),
    ];
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: c.card,
        shape: StadiumBorder(side: BorderSide(color: _hover ? c.label3 : c.sep)),
        clipBehavior: Clip.antiAlias,
        child: Flex(direction: right ? Axis.vertical : Axis.horizontal, mainAxisSize: MainAxisSize.min, children: buttons),
      ),
    );
  }
}

class _Panel extends ConsumerWidget {
  const _Panel({required this.right, required this.cfg, this.project});
  final bool right;
  final DeckConfig cfg;
  final String? project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terms = ref.watch(terminalsProvider);
    final notifier = ref.read(terminalsProvider.notifier);
    final tabs = terms.tabs;
    final ctx = ref.watch(symbiosisContextProvider);
    String projectOf(TermTab t) => tabProject(t.info, t.dir, cfg.projects);
    String? nameOf(String id) => cfg.projects.where((p) => p.id == id).firstOrNull?.name;
    void move(String dock) => ref.read(settingsProvider.notifier).save(cfg.copyWith(actions: cfg.actions.copyWith(terminalDock: dock)));
    // The title Claude gave the session: it names what the tab is about now.
    String? titleOf(TermTab t) => t.sessionId == null ? null : ref.watch(sessionProgressProvider(t.sessionId!)).value?.title;
    final shortcut = Platform.isMacOS ? '⌘⇧T' : 'Ctrl+Shift+T';
    final data = [
      for (final t in tabs)
        (id: t.id, info: t.info, session: titleOf(t), project: nameOf(projectOf(t)), dir: t.dir, exited: t.exited, waiting: t.waiting, working: t.working),
    ];
    final dockMenu = PopupMenuButton<String>(
      tooltip: 'Move to',
      icon: const Icon(Icons.more_vert_rounded, size: 18),
      onSelected: move,
      itemBuilder: (_) => [
        CheckedPopupMenuItem(value: 'bottom', checked: !right, child: const Text('Dock at the bottom')),
        CheckedPopupMenuItem(value: 'right', checked: right, child: const Text('Dock on the right')),
      ],
    );
    final column = Column(
      children: [
        TerminalTabStrip(
          tabs: data,
          compact: {
            if (ctx != null)
              for (final (i, t) in tabs.indexed)
                if (!ctx.contains(projectOf(t))) i,
          },
          current: terms.current,
          onSelect: notifier.select,
          onClose: notifier.close,
          onMove: notifier.move,
          onOpen: (i) {
            if (tabs[i].info.route case final r?) context.go(r);
          },
          add: _NewSession(cfg: cfg, project: project),
          trailing: [
            if (terms.closed.isNotEmpty)
              PopupMenuButton<int>(
                tooltip: 'Reopen a closed tab ($shortcut)',
                icon: const Icon(Icons.history_rounded, size: 18),
                onSelected: notifier.reopen,
                itemBuilder: (_) => [
                  for (final (i, c) in terms.closed.indexed)
                    PopupMenuItem(
                      value: i,
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(tabNames(c.info, null, nameOf(tabProject(c.info, c.dir, cfg.projects))).title, overflow: TextOverflow.ellipsis),
                        subtitle: switch (tabNames(c.info, null, nameOf(tabProject(c.info, c.dir, cfg.projects))).subtitle) {
                          final s? => Text(s, overflow: TextOverflow.ellipsis),
                          null => null,
                        },
                        trailing: i == 0 ? Text(shortcut, style: context.t.bodySmall) : null,
                      ),
                    ),
                ],
              ),
            // With tabs the menu sits at the end of the rail instead.
            if (tabs.isEmpty) dockMenu,
          ],
        ),
        Expanded(
          child: tabs.isEmpty
              ? ColoredBox(
                  color: terminalBackground,
                  child: Center(
                    child: Text('No session running. Start one with +.', style: context.t.bodyMedium!.copyWith(color: DeckColors.dark.label2)),
                  ),
                )
              : IndexedStack(
                  index: terms.current,
                  children: [for (final t in tabs) _View(key: ObjectKey(t), tab: t)],
                ),
        ),
      ],
    );
    if (tabs.isEmpty) return Material(child: column);
    // The projects that have tabs, on the outer edge, to pick whose tabs show
    // in full. At full size it stands in for the hidden sidebar.
    final cfgProjects = {for (final p in cfg.projects) p.id: p};
    final keys = {for (final t in tabs) projectOf(t)};
    final home = ref.watch(homeProvider);
    final symbiosis = ref.read(symbiosisProvider.notifier);
    final filter = ref.read(boardFilterStateProvider.notifier);
    // Everything on: every tab in full, the board unfiltered.
    void all() {
      symbiosis.set(false);
      filter.set(ref.read(boardFilterStateProvider).copyWith(projects: const {}));
    }

    // The projects on: their tabs show in full, the board shows only them.
    // None left on is everything on.
    void show(Set<String> on) {
      if (on.isEmpty) return all();
      symbiosis.set(true);
      filter.set(ref.read(boardFilterStateProvider).copyWith(projects: on));
      context.go('/');
    }

    // A project turns on or off; from everything on, it is the one turned off.
    void toggle(String key) {
      final on = {...(ref.read(symbiosisContextProvider) ?? keys)};
      show(on.remove(key) ? on : (on..add(key)));
    }

    final rail = ProjectRail(
      projects: [
        for (final p in cfg.projects)
          if (keys.contains(p.id))
            (key: p.id, name: p.name, logo: logoFile(home, p), platforms: p.platforms, waiting: tabs.where((t) => t.waiting && projectOf(t) == p.id).length),
        if (keys.any((k) => !cfgProjects.containsKey(k)))
          (
            key: otherProject,
            name: 'No project',
            logo: null,
            platforms: const <String>[],
            waiting: tabs.where((t) => t.waiting && !cfgProjects.containsKey(projectOf(t))).length,
          ),
      ],
      groups: [
        for (final g in cfg.groups)
          if (g.projects.any(cfgProjects.containsKey))
            (
              name: g.name,
              keys: {
                for (final id in g.projects)
                  if (cfgProjects.containsKey(id)) id,
              },
            ),
      ],
      selected: ctx,
      onAll: all,
      onPick: toggle,
      onGroup: show,
      axis: right ? Axis.vertical : Axis.horizontal,
      end: dockMenu,
    );
    return Material(
      child: Flex(
        direction: right ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: column),
          rail,
        ],
      ),
    );
  }
}

/// One project in the [ProjectRail].
typedef RailProject = ({String key, String name, String? logo, List<String> platforms, int waiting});

/// A project group of the sidebar in the [ProjectRail]: its name and projects.
typedef RailGroup = ({String name, Set<String> keys});

/// The projects that have tabs, on the terminal panel's outer edge: a column
/// on the right when it docks on the right, a row under it when it docks at
/// the bottom. All, then the projects' logos, those of a sidebar group in a
/// box under its name, as on the home screen. A click on a project turns it
/// on or off (the tabs of those on show in full: it turns Symbiosis on), a
/// right click turns it on alone. A group's name turns its projects on and
/// the others off; All turns everything on. Always dark, like the tabs.
class ProjectRail extends StatelessWidget {
  const ProjectRail({
    super.key,
    required this.projects,
    this.groups = const [],
    required this.selected,
    required this.onAll,
    required this.onPick,
    this.onGroup,
    this.axis = Axis.vertical,
    this.end,
  });
  final List<RailProject> projects;
  final List<RailGroup> groups;

  /// The projects whose tabs show in full. Null: all of them.
  final Set<String>? selected;
  final VoidCallback onAll;

  /// Turns project [key] on or off.
  final void Function(String key) onPick;

  /// Turns exactly these projects on: a group's, or one project's on a
  /// right click.
  final void Function(Set<String> keys)? onGroup;

  /// Vertical: a column. Horizontal: a row.
  final Axis axis;

  /// At the far end: the bottom of the column, the right of the row.
  final Widget? end;

  /// Width of the column, height of the row.
  static const thickness = 50.0;

  @override
  Widget build(BuildContext context) => Theme(
    data: deckTheme(Brightness.dark),
    child: Builder(
      builder: (context) {
        final c = context.c, vertical = axis == Axis.vertical;
        // Exactly these projects are on.
        bool only(Set<String> keys) => selected != null && selected!.length == keys.length && selected!.containsAll(keys);
        final divider = Padding(
          padding: vertical ? const EdgeInsets.symmetric(horizontal: 12, vertical: 4) : const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: vertical ? Divider(height: 1, color: c.sep) : VerticalDivider(width: 1, color: c.sep),
        );
        Widget item({
          required String tip,
          required bool on,
          required Widget icon,
          required VoidCallback onTap,
          VoidCallback? onSecondaryTap,
          int waiting = 0,
        }) => Tooltip(
          message: tip,
          waitDuration: const Duration(milliseconds: 500),
          child: Padding(
            padding: vertical ? const EdgeInsets.symmetric(vertical: 3) : const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: on ? terminalBackground : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: on ? c.blue : Colors.transparent, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                onSecondaryTap: onSecondaryTap,
                child: SizedBox.square(
                  dimension: 38,
                  child: Badge(
                    isLabelVisible: waiting > 0,
                    backgroundColor: c.orange,
                    label: Text('$waiting'),
                    offset: const Offset(-2, 2),
                    child: Center(child: icon),
                  ),
                ),
              ),
            ),
          ),
        );
        Widget project(RailProject p) => item(
          tip: '${p.name}\nClick to turn it ${selected?.contains(p.key) ?? true ? 'off' : 'on'}${onGroup == null ? '' : ', right-click for it alone'}',
          on: selected?.contains(p.key) ?? false,
          waiting: p.waiting,
          onTap: () => onPick(p.key),
          onSecondaryTap: onGroup == null ? null : () => onGroup!({p.key}),
          icon: ProjectLogo(
            file: p.logo,
            platforms: p.platforms,
            size: 24,
            fallback: Icon(p.key == otherProject ? Icons.terminal_rounded : Icons.folder_outlined, size: 20, color: c.label2),
          ),
        );
        Widget label(RailGroup g, String text) => Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.t.labelSmall!.copyWith(
            fontSize: vertical ? 10 : 9,
            height: 1.1,
            fontWeight: FontWeight.w600,
            letterSpacing: vertical ? 0 : 0.4,
            color: only(g.keys) ? c.blue : c.label3,
          ),
        );
        // A group's name over its projects (before them in a row): a click
        // turns on its projects only. Blue when exactly they are on.
        Widget header(RailGroup g) => Tooltip(
          message: 'Turn on ${g.name} only',
          waitDuration: const Duration(milliseconds: 500),
          child: InkWell(
            onTap: onGroup == null ? null : () => onGroup!(g.keys),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: vertical ? const EdgeInsets.fromLTRB(2, 5, 2, 1) : const EdgeInsets.fromLTRB(7, 2, 3, 2),
              child: SizedBox(
                width: vertical ? thickness - 12 : null,
                // In the column: the name as written, its first word on one
                // line and the rest on a second, each shrunk to fit.
                child: vertical
                    ? Column(
                        children: [
                          for (final line in g.name.trim().split(RegExp(r'\s+')).fold(<String>[], (l, w) => l.length < 2 ? [...l, w] : [l[0], '${l[1]} $w']))
                            FittedBox(fit: BoxFit.scaleDown, child: label(g, line)),
                        ],
                      )
                    : label(g, g.name.toUpperCase()),
              ),
            ),
          ),
        );
        return ColoredBox(
          color: _stripBackground,
          child: SizedBox(
            width: vertical ? thickness : null,
            height: vertical ? null : thickness,
            child: Flex(
              direction: axis,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: axis,
                    padding: vertical ? const EdgeInsets.symmetric(vertical: 6) : const EdgeInsets.symmetric(horizontal: 6),
                    child: Flex(
                      direction: axis,
                      children: [
                        item(
                          tip: 'Turn everything on',
                          on: selected == null,
                          icon: Icon(Icons.apps_rounded, size: 20, color: selected == null ? c.label : c.label2),
                          onTap: onAll,
                        ),
                        divider,
                        // The projects in no group, then each group under its header.
                        for (final p in projects)
                          if (!groups.any((g) => g.keys.contains(p.key))) project(p),
                        for (final g in groups)
                          if (projects.where((p) => g.keys.contains(p.key)).toList() case final inside when inside.isNotEmpty)
                            // One box per group: its name, then its projects.
                            Container(
                              margin: vertical ? const EdgeInsets.fromLTRB(3, 6, 3, 0) : const EdgeInsets.fromLTRB(6, 3, 0, 3),
                              padding: vertical ? const EdgeInsets.only(bottom: 2) : const EdgeInsets.only(right: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1C1C1C),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: only(g.keys) ? c.blue.withValues(alpha: 0.6) : const Color(0xFF2C2C2C)),
                              ),
                              child: Flex(direction: axis, mainAxisSize: MainAxisSize.min, children: [header(g), for (final p in inside) project(p)]),
                            ),
                      ],
                    ),
                  ),
                ),
                ?end,
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// What a double click on a tab goes to, for [route].
String _pageName(String route) {
  final parts = Uri.parse(route).pathSegments;
  return switch (parts) {
    [] => 'the board',
    ['project', _, 'review', ...] => 'the review',
    ['project', ...] => 'the project page',
    ['settings', ...] => 'Settings',
    _ => 'its page',
  };
}

/// Opens a plain shell in the folder of [project] (the one on screen), or in
/// your home folder outside a project or when its folder is gone.
Future<void> openShellIn(WidgetRef ref, DeckConfig cfg, String? project) {
  final terms = ref.read(terminalsProvider.notifier);
  final here = cfg.projects.where((p) => p.id == project && p.dir != null).firstOrNull;
  final dir = here == null ? null : expandHome(here.dir!);
  if (here == null || !Directory(dir!).existsSync()) return terms.openShell(userHome);
  return terms.openShell(dir, project: here.id, name: here.name, logo: logoFile(ref.read(homeProvider), here), platforms: here.platforms);
}

/// The + after the tabs: a new Claude session in the Deck folder or in a
/// project's folder, as a talk about that project.
class _NewSession extends ConsumerWidget {
  const _NewSession({required this.cfg, this.project});
  final DeckConfig cfg;

  /// Id of the project on screen, if any.
  final String? project;

  /// Menu value of the Deck folder. A null value would read as cancelled.
  static const _deck = '';

  /// Menu value of a new task in a worktree.
  static const _task = '\u0000task';

  /// Menu value of a plain shell.
  static const _shell = '\u0000shell';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeProvider);
    final talker = ref.read(projectTalkerProvider.notifier);
    final projects = [
      for (final p in cfg.projects)
        if (p.dir != null) p,
    ];
    final here = projects.where((p) => p.id == project).firstOrNull;
    Future<void> start(String? id) async {
      if (id == null) return;
      try {
        if (id == _deck) return await talker.openDeck();
        if (id == _task) return await newTask(context, ref, project: here);
        if (id == _shell) return await openShellIn(ref, cfg, here?.id);
        await talker.open(projects.firstWhere((p) => p.id == id));
      } catch (e) {
        if (context.mounted) {
          showToast(context, 'Could not start the session: $e');
        }
      }
    }

    // The menu opens under the button, wherever it was clicked.
    Future<void> menu() async {
      final box = context.findRenderObject()! as RenderBox;
      final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
      final at = RelativeRect.fromRect(
        Rect.fromPoints(
          box.localToGlobal(box.size.bottomLeft(Offset.zero), ancestor: overlay),
          box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
        ),
        Offset.zero & overlay.size,
      );
      final id = await showMenu<String>(
        context: context,
        position: at,
        items: [
          PopupMenuItem(
            value: _shell,
            child: Row(
              children: [
                const Icon(Icons.terminal_rounded, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(here == null ? 'Shell' : 'Shell in ${here.name}')),
                Text(Platform.isMacOS ? '⌘T' : 'Ctrl+T', style: context.t.bodySmall!.copyWith(color: context.c.label3)),
              ],
            ),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: _deck,
            child: Row(children: [Icon(Icons.folder_outlined, size: 18), SizedBox(width: 10), Text('Quarterdeck')]),
          ),
          if (projects.isNotEmpty) ...[
            const PopupMenuItem(
              value: _task,
              child: Row(children: [Icon(Icons.call_split_rounded, size: 18), SizedBox(width: 10), Text('New task in a worktree…')]),
            ),
            const PopupMenuDivider(),
          ],
          for (final p in projects)
            PopupMenuItem(
              value: p.id,
              child: Row(
                children: [
                  ProjectLogo(file: logoFile(home, p), platforms: p.platforms, size: 18),
                  const SizedBox(width: 10),
                  Text(p.name),
                ],
              ),
            ),
        ],
      );
      await start(id);
    }

    // On a project's screens a click starts a talk about it; elsewhere it
    // asks where. A right click always asks.
    return GestureDetector(
      onSecondaryTap: menu,
      child: IconButton(
        tooltip: here == null ? 'New session' : 'New session in ${here.name}. Right click to choose another.',
        icon: const Icon(Icons.add_rounded, size: 18),
        onPressed: here == null ? menu : () => start(here.id),
      ),
    );
  }
}

/// What a tab shows of its session. [session] is the title Claude gave it,
/// shown in place of the detail (the card's title). [project] is the name of
/// the project it runs in, null outside one.
typedef TabData = ({int id, TermInfo info, String? session, String? project, String dir, bool exited, bool waiting, bool working});

/// The two lines of a tab: what it is about (the title Claude gave its
/// session, or its detail) on top; under it the project, and the branch or
/// MR when there is one. "Talk" and "Claude" say nothing of what the tab
/// does: dropped.
({String title, String? subtitle}) tabNames(TermInfo info, String? session, String? project) {
  final action = info.action == 'Talk' || info.action == 'Claude' ? null : info.action;
  // A card's ref names its MR as repo!iid: the project already says the repo.
  final ref = RegExp(r'![0-9]+$').firstMatch(info.title)?[0] ?? info.title;
  final where = project == null ? [info.title, ?action] : [project, if (ref != project) ref, ?action];
  final what = session ?? info.detail;
  return what == null ? (title: where.join(' · '), subtitle: null) : (title: what, subtitle: where.join(' · '));
}

/// Background of the terminal, which the selected tab shares.
final terminalBackground = TerminalThemes.defaultTheme.background;

/// The tab strip, darker than the terminal so the selected tab stands out.
const _stripBackground = Color(0xFF111111);

/// Height of a tab.
const _tabHeight = 44.0;

/// The tab row, like Chrome's: a strip darker than the terminal, the selected
/// tab in the terminal's color with an accent on top, open at the bottom so
/// it runs into the terminal. Tabs are dragged to reorder them. The selected
/// tab is always scrolled into view. Always dark, like the terminal, in both
/// app themes.
class TerminalTabStrip extends StatefulWidget {
  const TerminalTabStrip({
    super.key,
    required this.tabs,
    required this.current,
    required this.onSelect,
    required this.onClose,
    required this.onMove,
    this.onOpen,
    this.add,
    this.trailing = const [],
    this.compact = const {},
  });
  final List<TabData> tabs;
  final int current;

  /// Indexes of the tabs shown as icons after the others (Symbiosis): they
  /// belong to another project than the one on screen. Too many to fit fold
  /// into one menu. The selected one shows in full, in its place.
  final Set<int> compact;
  final void Function(int) onSelect, onClose;

  /// Tab `from` dragged to index `to`, counted once it left its place.
  final void Function(int from, int to) onMove;

  /// Double click on a tab: go to its page in Deck.
  final void Function(int)? onOpen;

  /// Right after the last tab, like Chrome's +.
  final Widget? add;
  final List<Widget> trailing;

  /// Width of a tab shown as an icon.
  static const _iconWidth = 40.0;

  @override
  State<TerminalTabStrip> createState() => _TerminalTabStripState();
}

class _TerminalTabStripState extends State<TerminalTabStrip> {
  final _scroll = ScrollController();
  final _selected = GlobalKey();

  /// The tabs in full, by index in [TerminalTabStrip.tabs]; a drag among
  /// them moves them around the icons too.
  List<int> get _full => [
    for (var i = 0; i < widget.tabs.length; i++)
      if (!widget.compact.contains(i)) i,
  ];

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(TerminalTabStrip old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current || old.tabs.length != widget.tabs.length || !setEquals(old.compact, widget.compact)) _reveal();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// After this frame, scrolls the tabs just enough to show the selected one:
  /// one just opened at the end, or one picked from a card or the rail.
  void _reveal([bool again = true]) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final box = _selected.currentContext?.findRenderObject();
    if (box == null) {
      // Far out of view, so not built: jump close to it, then look again.
      final full = _full, k = full.indexOf(widget.current);
      if (k < 0 || !again) return;
      p.jumpTo(p.maxScrollExtent * k / max(1, full.length - 1));
      return _reveal(false);
    }
    final view = RenderAbstractViewport.of(box);
    // At the leading edge, at the trailing edge: in view in between.
    final start = view.getOffsetToReveal(box, 0).offset, end = view.getOffsetToReveal(box, 1).offset;
    final to = p.pixels.clamp(min(start, end), max(start, end)).clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
    if ((to - p.pixels).abs() > 0.5) p.animateTo(to, duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
  });

  @override
  Widget build(BuildContext context) {
    final TerminalTabStrip(:tabs, :current, :compact, :onSelect, :onClose, :onMove, :onOpen, :add, :trailing) = widget;
    final full = _full;
    final icons = [
      for (var i = 0; i < tabs.length; i++)
        if (compact.contains(i)) i,
    ];
    Widget tab(int i) => _Tab(
      tab: tabs[i],
      selected: i == current,
      onTap: () => onSelect(i),
      onOpen: onOpen == null || tabs[i].info.route == null ? null : () => onOpen!(i),
      onClose: () => onClose(i),
    );
    void reorder(int from, int to) {
      final g = full[from];
      final rest = [...full]..removeAt(from);
      if (rest.isEmpty) return;
      // To the place of the tab now at [to], or after the last one.
      final at = to < rest.length ? rest[to] : rest.last + 1;
      onMove(g, at > g ? at - 1 : at);
    }

    return Theme(
      data: deckTheme(Brightness.dark),
      child: ColoredBox(
        color: _stripBackground,
        child: LayoutBuilder(
          builder: (context, box) {
            // The icons take at most a third of the strip, then fold.
            final fit = (box.maxWidth / 3 / TerminalTabStrip._iconWidth).floor().clamp(1, 99);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6, top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: SizedBox(
                            height: _tabHeight,
                            child: ReorderableListView.builder(
                              scrollDirection: Axis.horizontal,
                              scrollController: _scroll,
                              shrinkWrap: true,
                              buildDefaultDragHandles: false,
                              itemCount: full.length,
                              onReorder: (from, to) => reorder(from, to > from ? to - 1 : to),
                              proxyDecorator: (child, _, _) => Material(
                                color: const Color(0xFF2A2A2A),
                                elevation: 6,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                child: child,
                              ),
                              itemBuilder: (_, k) {
                                final i = full[k];
                                return ReorderableDragStartListener(
                                  key: ValueKey(tabs[i].id),
                                  index: k,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 2),
                                    child: KeyedSubtree(key: i == current ? _selected : null, child: tab(i)),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        if (icons.isNotEmpty) ...[
                          if (full.isNotEmpty) Container(width: 1, height: 22, margin: const EdgeInsets.fromLTRB(6, 0, 6, 11), color: const Color(0xFF3A3A3A)),
                          if (icons.length <= fit)
                            for (final i in icons)
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: i == current
                                    ? SizedBox(height: _tabHeight, child: tab(i))
                                    : _IconTab(tab: tabs[i], selected: false, onTap: () => onSelect(i)),
                              )
                          else ...[
                            if (icons.contains(current))
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: SizedBox(height: _tabHeight, child: tab(current)),
                              ),
                            if (icons.where((i) => i != current).toList() case final rest when rest.isNotEmpty)
                              _OtherTabs(tabs: [for (final i in rest) (i, tabs[i])], current: current, onSelect: onSelect),
                          ],
                        ],
                        if (add case final a?) Padding(padding: const EdgeInsets.only(left: 2, bottom: 4), child: a),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: trailing),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A tab's state: its color, its word for a tooltip, and its icon.
({Color color, String status, Widget icon}) _state(BuildContext context, TabData tab) {
  final c = context.c;
  final waiting = tab.waiting && !tab.exited;
  final color = tab.exited
      ? c.label3
      : waiting
      ? c.orange
      : c.green;
  final status = tab.exited
      ? 'Ended'
      : waiting
      ? 'Waits for you'
      : tab.working
      ? 'Working'
      : 'Running';
  // One fixed slot for every state, so the tab keeps its size.
  Widget icon = SizedBox.square(
    dimension: 15,
    child: Center(
      child: tab.working && !waiting && !tab.exited
          ? SizedBox.square(dimension: 11, child: CircularProgressIndicator(strokeWidth: 1.8, color: color))
          : Icon(
              waiting
                  ? Icons.keyboard_alt_outlined
                  : tab.exited
                  ? Icons.stop_circle_outlined
                  : Icons.circle,
              size: waiting ? 15 : 9,
              color: color,
            ),
    ),
  );
  if (waiting) icon = _Pulse(child: icon);
  return (color: color, status: status, icon: icon);
}

/// A small dot of a tab's state, ringed in the strip's color so it reads
/// over a logo. It pulses while the tab waits for you.
Widget _dot(TabData tab, Color color) {
  final dot = Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: _stripBackground, width: 2),
    ),
  );
  return tab.waiting && !tab.exited ? _Pulse(child: dot) : dot;
}

/// The logo of a tab's project, or a terminal when it has none.
Widget _logo(BuildContext context, TermInfo info, double size) => ProjectLogo(
  file: info.logo,
  platforms: info.platforms,
  size: size,
  fallback: Icon(Icons.terminal_rounded, size: size - 2, color: context.c.label2),
);

/// A tab of another project, under Symbiosis: its project's logo with its
/// state in the corner. A click shows it, still as an icon.
class _IconTab extends StatelessWidget {
  const _IconTab({required this.tab, required this.selected, required this.onTap});
  final TabData tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c, info = tab.info, st = _state(context, tab);
    return Tooltip(
      message: [tabNames(info, tab.session, tab.project).title, ?tabNames(info, tab.session, tab.project).subtitle, st.status].join('\n'),
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: selected ? terminalBackground : Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(8))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: TerminalTabStrip._iconWidth,
            height: _tabHeight,
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: selected ? c.blue : Colors.transparent, width: 2)),
            ),
            child: Center(
              child: SizedBox.square(
                dimension: 28,
                child: Stack(
                  children: [
                    Center(
                      child: Opacity(opacity: selected ? 1 : .75, child: _logo(context, info, 20)),
                    ),
                    Positioned(right: 0, bottom: 0, child: _dot(tab, st.color)),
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

/// Too many tabs of other projects for icons: one menu holds them, orange
/// when one waits for you.
class _OtherTabs extends StatelessWidget {
  const _OtherTabs({required this.tabs, required this.current, required this.onSelect});
  final List<(int, TabData)> tabs;
  final int current;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final waiting = tabs.where((t) => t.$2.waiting && !t.$2.exited).length;
    final on = tabs.any((t) => t.$1 == current);
    final color = waiting > 0 ? c.orange : (on ? c.label : c.label2);
    return PopupMenuButton<int>(
      tooltip: 'Tabs of other projects',
      onSelected: onSelect,
      itemBuilder: (context) => [
        for (final (i, t) in tabs)
          PopupMenuItem(
            value: i,
            child: Row(
              children: [
                _state(context, t).icon,
                const SizedBox(width: 8),
                _logo(context, t.info, 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tabNames(t.info, t.session, t.project).title,
                        overflow: TextOverflow.ellipsis,
                        style: context.t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (tabNames(t.info, t.session, t.project).subtitle case final d?) Text(d, overflow: TextOverflow.ellipsis, style: context.t.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: _tabHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: on ? terminalBackground : Colors.transparent,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          border: Border(top: BorderSide(color: on ? c.blue : Colors.transparent, width: 2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (_, t) in tabs.take(3)) Padding(padding: const EdgeInsets.only(right: 2), child: _logo(context, t.info, 16)),
            const SizedBox(width: 4),
            Text(
              waiting > 0 ? '${tabs.length} · $waiting waiting' : '${tabs.length} more',
              style: context.t.bodySmall!.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
            Icon(Icons.arrow_drop_down_rounded, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}

/// One tab: the card ref and what was started, the card title (or the
/// session's) under it. The selected tab has the terminal's color and an
/// accent on top. One that waits for you keeps the strip's color: only its
/// icon and name turn orange and the icon pulses, so it never reads as
/// selected.
class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.selected, required this.onTap, required this.onClose, this.onOpen});
  final TabData tab;
  final bool selected;
  final VoidCallback onTap, onClose;

  /// Double click: go to the tab's page. Null when it has none.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c, info = tab.info;
    final waiting = tab.waiting && !tab.exited;
    final (:status, :icon, color: _) = _state(context, tab);
    final (:title, subtitle: detail) = tabNames(info, tab.session, tab.project);
    const radius = BorderRadius.vertical(top: Radius.circular(8));
    final body = Material(
      color: selected ? terminalBackground : Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      // The press selects, before the gestures: a double click handler holds
      // a plain tap back. Not on the close button, so closing a tab in the
      // background leaves the selection alone.
      child: InkWell(
        onTap: () {},
        onDoubleTap: onOpen,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: selected ? c.blue : Colors.transparent, width: 2)),
          ),
          child: Padding(
            padding: const EdgeInsets.only(right: 4, bottom: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    if (e.buttons == kPrimaryButton) onTap();
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(width: 7),
                        if (info.logo case final logo?) ...[ProjectLogo(file: logo, platforms: info.platforms, size: 18), const SizedBox(width: 6)],
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                overflow: TextOverflow.ellipsis,
                                style: context.t.bodySmall!.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: waiting
                                      ? c.orange
                                      : selected
                                      ? c.label
                                      : c.label2,
                                ),
                              ),
                              if (detail != null)
                                Text(
                                  detail,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.t.bodySmall!.copyWith(fontSize: 11, color: selected ? c.label2 : c.label3),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Center(
                  child: IconButton(
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 14),
                    tooltip: tab.exited ? 'Close' : 'Stop and close',
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(minimumSize: const Size(28, 28), fixedSize: const Size(28, 28), padding: EdgeInsets.zero),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Tooltip(
      message: [
        status,
        ?tab.session,
        ?info.detail,
        tab.dir,
        if (info.route case final r? when onOpen != null) 'Double click to go to ${_pageName(r)}',
      ].join('\n'),
      waitDuration: const Duration(milliseconds: 500),
      child: body,
    );
  }
}

/// Blinks [child] between full and dim, to catch the eye. A step, not a
/// fade: a fade asks for a frame at every display refresh, and each frame
/// redraws the whole window, terminal text included, even when the window
/// is hidden. A tab can wait for hours.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> {
  var _dim = false;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 900), (_) => setState(() => _dim = !_dim));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Opacity(opacity: _dim ? .45 : 1, child: widget.child);
}

class _View extends StatefulWidget {
  const _View({super.key, required this.tab});
  final TermTab tab;

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  final _controller = TerminalController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Right click copies the selection, or pastes when there is none.
  Future<void> _copyPaste() async {
    final t = widget.tab.terminal;
    if (_controller.selection case final s?) {
      await Clipboard.setData(ClipboardData(text: t.buffer.getText(s)));
      _controller.clearSelection();
    } else if ((await Clipboard.getData('text/plain'))?.text case final text?) {
      t.paste(text);
    }
  }

  @override
  Widget build(BuildContext context) => TerminalView(
    widget.tab.terminal,
    controller: _controller,
    autofocus: true,
    padding: const EdgeInsets.all(8),
    textStyle: const TerminalStyle(fontFamily: 'Menlo', fontSize: 13),
    // Claude Code tracks the mouse: without these a drag goes to it and
    // selects nothing. Clicks and the wheel still reach it.
    dragOverridesMouseReporting: true,
    shiftOverridesMouseReporting: true,
    onSecondaryTapDown: (_, _) => _copyPaste(),
  );
}
