/// Names one kind of view kept by [CatalogViews], such as the move list.
///
/// Declare each key once as a top-level or static `const`. The key carries
/// the type of its view, so a lookup can only return that type.
final class ViewKey<T extends Object> {
  /// Creates a key. [name] is only used in debug output.
  const ViewKey(this.name);

  /// The name of the view, for debug output.
  final String name;

  @override
  String toString() => 'ViewKey<$T>($name)';
}

/// The views computed from one catalog, such as the move list of a game mode.
///
/// Each [DexData] has its own views. They are built on first use and dropped
/// with the catalog, so a replaced catalog never serves stale views.
class CatalogViews {
  final _views = <(ViewKey<Object>, Object?), Object>{};

  /// Returns the [key] view for [variant], building it with [build] the
  /// first time.
  T of<T extends Object>(
    ViewKey<T> key,
    T Function() build, [
    Object? variant,
  ]) => _views.putIfAbsent((key, variant), build) as T;

  /// Returns the [key] view for [variant] when it was already built, or
  /// `null`.
  T? built<T extends Object>(ViewKey<T> key, [Object? variant]) =>
      _views[(key, variant)] as T?;
}
