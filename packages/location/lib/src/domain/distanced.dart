/// An item with its straight-line distance from a point, or null when either
/// end has no usable pin.
class Distanced<T> {
  const Distanced(this.item, this.distanceKm);

  final T item;
  final double? distanceKm;
}
