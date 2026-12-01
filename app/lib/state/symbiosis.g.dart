// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'symbiosis.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Symbiosis is on. Remembered across restarts, off at first.

@ProviderFor(Symbiosis)
final symbiosisProvider = SymbiosisProvider._();

/// Symbiosis is on. Remembered across restarts, off at first.
final class SymbiosisProvider extends $NotifierProvider<Symbiosis, bool> {
  /// Symbiosis is on. Remembered across restarts, off at first.
  SymbiosisProvider._()
    : super(from: null, argument: null, retry: null, name: r'symbiosisProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$symbiosisHash();

  @$internal
  @override
  Symbiosis create() => Symbiosis();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<bool>(value));
  }
}

String _$symbiosisHash() => r'3cb815eb69165e33076f5b66d7a86bac980e00ca';

/// Symbiosis is on. Remembered across restarts, off at first.

abstract class _$Symbiosis extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<bool, bool>, bool, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

/// The route on screen, such as `/project/acme?tab=mrs`.

@ProviderFor(Location)
final locationProvider = LocationProvider._();

/// The route on screen, such as `/project/acme?tab=mrs`.
final class LocationProvider extends $NotifierProvider<Location, Uri> {
  /// The route on screen, such as `/project/acme?tab=mrs`.
  LocationProvider._()
    : super(from: null, argument: null, retry: null, name: r'locationProvider', isAutoDispose: false, dependencies: null, $allTransitiveDependencies: null);

  @override
  String debugGetCreateSourceHash() => _$locationHash();

  @$internal
  @override
  Location create() => Location();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Uri value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<Uri>(value));
  }
}

String _$locationHash() => r'a0fcc8c2c0058ab6b51f9d9ca57141481b0ea7ba';

/// The route on screen, such as `/project/acme?tab=mrs`.

abstract class _$Location extends $Notifier<Uri> {
  Uri build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Uri, Uri>;
    final element = ref.element as $ClassProviderElement<AnyNotifier<Uri, Uri>, Uri, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}

/// The projects whose tabs show in full: null when every tab does, because
/// Symbiosis is off or the screen is about no project in particular.

@ProviderFor(symbiosisContext)
final symbiosisContextProvider = SymbiosisContextProvider._();

/// The projects whose tabs show in full: null when every tab does, because
/// Symbiosis is off or the screen is about no project in particular.

final class SymbiosisContextProvider extends $FunctionalProvider<Set<String>?, Set<String>?, Set<String>?> with $Provider<Set<String>?> {
  /// The projects whose tabs show in full: null when every tab does, because
  /// Symbiosis is off or the screen is about no project in particular.
  SymbiosisContextProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'symbiosisContextProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$symbiosisContextHash();

  @$internal
  @override
  $ProviderElement<Set<String>?> $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  Set<String>? create(Ref ref) {
    return symbiosisContext(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String>? value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<Set<String>?>(value));
  }
}

String _$symbiosisContextHash() => r'a1b8008529e4f73f72bd49bff6dba0d218aafcd8';
