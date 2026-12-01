// Symbiosis: the terminal follows the project on screen. Its tabs show in
// full, the tabs of other projects shrink to icons.
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/models/board_filter.dart';
import 'board_filter.dart';
import 'ui_memory.dart';

part 'symbiosis.g.dart';

/// Symbiosis is on. Remembered across restarts, off at first.
@Riverpod(keepAlive: true)
class Symbiosis extends _$Symbiosis {
  @override
  bool build() => ref.read(uiMemoryProvider).symbiosis;

  void set(bool on) {
    ref.read(uiMemoryProvider).setSymbiosis(on);
    state = on;
  }

  void toggle() => set(!state);
}

/// The route on screen, such as `/project/acme?tab=mrs`.
@Riverpod(keepAlive: true)
class Location extends _$Location {
  @override
  Uri build() => Uri.parse(ref.read(uiMemoryProvider).location);

  void set(Uri u) => state = u;
}

/// The projects the screen is about: the project of a project page (or of a
/// review in it), or the projects the board is filtered to. Null on the plain
/// board and in Settings: every project.
Set<String>? screenProjects(Uri location, BoardFilter filter) => switch (location.pathSegments) {
  ['project', final id, ...] => {id},
  [] when filter.projects.isNotEmpty => filter.projects,
  _ => null,
};

/// The projects whose tabs show in full: null when every tab does, because
/// Symbiosis is off or the screen is about no project in particular.
@Riverpod(keepAlive: true)
Set<String>? symbiosisContext(Ref ref) {
  if (!ref.watch(symbiosisProvider)) return null;
  return screenProjects(ref.watch(locationProvider), ref.watch(boardFilterStateProvider));
}
