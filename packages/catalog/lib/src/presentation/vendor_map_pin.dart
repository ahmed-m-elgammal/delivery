import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/vendor.dart';
import '../domain/vendor_branding.dart';
import 'vendor_kind_glyph.dart';

/// Where a pin's name sits relative to its dot.
///
/// Below is the preference. The others exist because a name that cannot go
/// below must be able to go somewhere: in a town centre two shops are often
/// stacked vertically, and a name under the upper dot reaches into the lower
/// one's space.
enum PinLabelSlot { below, above, right, left }

/// The name's own style, so the map can measure the width of a label before it
/// draws one: whether two labels collide depends on how wide the text is.
TextStyle? labelStyle(BuildContext context) => Theme.of(context)
    .textTheme
    .labelSmall
    ?.copyWith(
      color: AppColors.textPrimary,
      fontWeight: AppFontWeights.semibold,
    );

/// One shop on the map: a status-ringed logo badge and its name when there is
/// room for one.
///
/// The dot is the pin. It sits at a fixed place in the widget's box whatever
/// the name is doing, so a name that moves to another side never moves the
/// shop it belongs to, and a name that is dropped leaves the dot exactly where
/// it was.
///
/// The box is big enough for a name on any side of the dot. Nothing in it takes
/// a tap: the map resolves a tap against the pins' own points, because a box
/// this size swallowing taps is what opened the wrong shop.
class VendorMapPin extends StatelessWidget {
  const VendorMapPin({
    super.key,
    required this.label,
    required this.status,
    required this.selected,
    this.logoKey,
    this.typeCode,
    this.slot,
    this.labelWidth = maxLabelWidth,
  });

  final String label;
  final VendorStatus status;
  final bool selected;
  final String? logoKey;
  final String? typeCode;

  /// Where the name draws, or null for a bare dot.
  final PinLabelSlot? slot;

  /// How wide the name draws, measured by the map so the collision test and
  /// what is painted are the same rectangle.
  final double labelWidth;

  static const dot = 40.0;
  static const gap = 4.0;
  static const labelHeight = 20.0;
  static const maxLabelWidth = 150.0;

  /// The box the marker occupies: wide enough for a name beside the dot, tall
  /// enough for one above it.
  static const width = dot + 2 * (gap + maxLabelWidth);
  static const height = 90.0;

  /// The dot's centre inside the box, which is the box's own centre, so the
  /// marker's alignment puts the dot on the shop's point.
  static const dotCentre = Offset(width / 2, height / 2);

  /// The chosen pin is lifted a touch so it reads as the active one.
  static const selectedScale = 1.15;

  static const _ringWidth = 3.0;
  static const _whiteRingWidth = 2.0;
  static const _selectedBorderWidth = AppSize.focusRing;
  static const _tipWidth = 10.0;
  static const _tipHeight = 4.0;
  static const _tipOverlap = 1.0;

  /// Where a name of [labelWidth] draws for [slot], in box coordinates.
  static Rect labelRect(PinLabelSlot slot, double labelWidth) {
    final x = dotCentre.dx;
    final y = dotCentre.dy;
    return switch (slot) {
      PinLabelSlot.below => Rect.fromLTWH(
        x - labelWidth / 2,
        y + dot / 2 + gap,
        labelWidth,
        labelHeight,
      ),
      PinLabelSlot.above => Rect.fromLTWH(
        x - labelWidth / 2,
        y - dot / 2 - gap - labelHeight,
        labelWidth,
        labelHeight,
      ),
      PinLabelSlot.right => Rect.fromLTWH(
        x + dot / 2 + gap,
        y - labelHeight / 2,
        labelWidth,
        labelHeight,
      ),
      PinLabelSlot.left => Rect.fromLTWH(
        x - dot / 2 - gap - labelWidth,
        y - labelHeight / 2,
        labelWidth,
        labelHeight,
      ),
    };
  }

  /// The dot's own rectangle, in box coordinates.
  static Rect get dotRect =>
      Rect.fromCenter(center: dotCentre, width: dot, height: dot);

  Color get _ringColor => switch (status) {
    VendorStatus.open => AppColors.primary,
    VendorStatus.busy => AppColors.warning,
    VendorStatus.closed => AppColors.textSecondary,
  };

  @override
  Widget build(BuildContext context) {
    final label = slot == null ? null : labelRect(slot!, labelWidth);
    final ring = _ringColor;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: dotRect.left,
            top: dotRect.top,
            width: dot,
            height: dot,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: (dot - _tipWidth) / 2,
                  top: dot - _tipOverlap,
                  width: _tipWidth,
                  height: _tipHeight,
                  child: CustomPaint(painter: _PinTipPainter(ring)),
                ),
                _badge(context, ring),
              ],
            ),
          ),
          if (label != null)
            Positioned(
              left: label.left,
              top: label.top,
              width: label.width,
              height: label.height,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: AppColors.border,
                      width: AppSize.hairline,
                    ),
                    boxShadow: AppShadow.mapLabel,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: Text(
                      this.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle(context),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _badge(BuildContext context, Color ring) {
    final face = _face(context);
    final displayedFace = status == VendorStatus.closed
        ? Opacity(opacity: AppOpacity.dimmed, child: face)
        : face;
    final badge = Container(
      width: dot,
      height: dot,
      padding: const EdgeInsets.all(_ringWidth),
      decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
      child: Container(
        padding: const EdgeInsets.all(_whiteRingWidth),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface,
        ),
        child: ClipOval(child: SizedBox.expand(child: displayedFace)),
      ),
    );
    if (!selected) return badge;
    return Transform.scale(
      scale: selectedScale,
      child: SizedBox(
        width: dot,
        height: dot,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: badge),
            Positioned(
              left: -_selectedBorderWidth,
              top: -_selectedBorderWidth,
              right: -_selectedBorderWidth,
              bottom: -_selectedBorderWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary,
                    width: _selectedBorderWidth,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _face(BuildContext context) {
    final glyph = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.kindDisc(typeCode ?? ''),
      ),
      child: Center(
        child: Icon(
          vendorKindGlyph(typeCode),
          size: AppIconSize.overlayIcon,
          color: AppColors.primary,
        ),
      ),
    );
    final address = brandingPhotoUrl(logoKey);
    if (address == null) return glyph;
    return AppImage.network(
      address,
      fit: BoxFit.cover,
      radius: AppRadius.none,
      fallback: glyph,
    );
  }
}

class _PinTipPainter extends CustomPainter {
  const _PinTipPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinTipPainter oldDelegate) => oldDelegate.color != color;
}
