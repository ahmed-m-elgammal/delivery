import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/catalog_repository.dart';
import '../../l10n/catalog_localizations.dart';
import 'vendor_map_card.dart';
import 'vendor_map_label_planner.dart';
import 'vendor_map_pin.dart';
import 'vendor_map_view_model.dart';

/// Where the customer's shops are, and what Google Maps cannot tell them.
///
/// A body, not a screen: it is the map half of the home tab, switched to by the
/// header's toggle, so the list and the map are two views of the same vendors
/// rather than two destinations.
///
/// One pin per branch, and a card on tap with open or closed now, the prep
/// time, the delivery fee, any offer and how far it is from the customer's own
/// point. The map is the same archive, style and credit as the pin picker; this
/// screen only adds what sits on top.
class VendorMapBody extends StatefulWidget {
  const VendorMapBody({
    super.key,
    required this.repository,
    required this.creditText,
    this.customerPoint,
    this.onOpenVendor,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.openArchive,
    this.readStyle,
  });

  final CatalogRepository repository;

  /// The OpenStreetMap credit the licence requires, from the app's own
  /// localization: the location module owns that string.
  final String creditText;

  /// The customer's own point, for the distances. Null shows none rather than
  /// a made-up one.
  final LocationFix? customerPoint;

  /// Opens the vendor page for the chosen shop. Null leaves the card without
  /// its button, which is what a preview shows.
  final void Function(String vendorId)? onOpenVendor;

  final String tilesUrl;

  /// How the archive is opened and the style read: null means the real ones, a
  /// test hands in its own so the failure paths can run.
  final MapArchiveOpen? openArchive;
  final MapStyleRead? readStyle;

  @override
  State<VendorMapBody> createState() => _VendorMapBodyState();
}

class _VendorMapBodyState extends State<VendorMapBody> {
  final _controller = MapController();

  /// The open card's key, and its last measured height: the map's credit is
  /// lifted by exactly this much, so the licence line is never behind the card.
  final _cardKey = GlobalKey();
  double _cardHeight = 0;

  /// The zoom used only when there is nothing to fit, which is when no pin has
  /// a coordinate.
  static const _fallbackZoom = 14.0;

  /// How wide a name may get inside the pin.
  static const _pinWidth = 112.0;

  /// Room around the fitted pins for a dot and the name under it.
  static const _fitPadding = EdgeInsets.fromLTRB(56, 56, 56, 64);

  /// What the last plan decided: which side of its dot each shop's name is on,
  /// and how wide each name measured. Written during the map's build and read
  /// by the same build, because the plan needs the camera and the pins need the
  /// plan.
  Map<String, PinLabelSlot> _slots = const {};
  final _labelWidths = <String, double>{};
  late VendorMapViewModel _viewModel = _newViewModel();
  late final MapLoad _load = MapLoad(
    open: widget.openArchive ?? MapArchive.open,
    readStyle: widget.readStyle ?? MapTheme.loadStyle,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onChanged);
    _load.onChanged = _onChanged;
    _load.open(widget.tilesUrl);
    _viewModel.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.tilesUrl.isEmpty) return;
    _load.readStyle(Localizations.localeOf(context).languageCode);
  }

  VendorMapViewModel _newViewModel() => VendorMapViewModel(
    repository: widget.repository,
    customerPoint: widget.customerPoint,
  );

  @override
  void didUpdateWidget(VendorMapBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // the customer moved: the map measures from the same point the cards do, so
    // the pins have to be read again from the new one rather than keeping the
    // distances they were drawn with
    if (oldWidget.customerPoint?.latitude == widget.customerPoint?.latitude &&
        oldWidget.customerPoint?.longitude == widget.customerPoint?.longitude) {
      return;
    }
    _viewModel.removeListener(_onChanged);
    _viewModel.dispose();
    _viewModel = _newViewModel();
    _viewModel.addListener(_onChanged);
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    _viewModel.dispose();
    _load.close();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  /// Reads the card's height after the frame that laid it out, and rebuilds
  /// once if it changed. The card's height depends on the shop's name and on
  /// the language, so a constant would be wrong in one of the two.
  void _measureCard() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _cardKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final height = box.size.height;
      if ((height - _cardHeight).abs() < 1) return;
      setState(() => _cardHeight = height);
    });
  }

  void _retry() {
    _load.retry(widget.tilesUrl, Localizations.localeOf(context).languageCode);
    _viewModel.load();
  }

  @override
  Widget build(BuildContext context) =>
      _body(context, CatalogLocalizations.of(context));

  Widget _body(BuildContext context, CatalogLocalizations l10n) {
    // no map file in this build: the pins have nowhere to sit, and saying so is
    // better than an empty grey box
    if (widget.tilesUrl.isEmpty) {
      return AppEmptyState(title: l10n.vendorMapEmpty);
    }
    final failure = _load.shown;
    if (failure != null) {
      return AppErrorState(
        message: l10n.vendorMapFailed,
        detail: l10n.vendorMapEmpty,
        retryLabel: l10n.vendorMapRetry,
        onRetry: _retry,
      );
    }
    return FutureBuilder<MapArchive>(
      future: _load.opening,
      builder: (context, snapshot) {
        final archive = snapshot.data;
        final theme = _load.theme;
        final centre = _viewModel.centre;
        if (archive == null || theme == null || _viewModel.loading) {
          return AppLoadingState(title: l10n.vendorMapTitle);
        }
        if (centre == null) {
          // Two different nothings: no shop has a point, or every shop is
          // outside the ground the archive covers (the view model keeps both
          // out of the pins, and says how many). Neither is a map failure, so
          // neither is worded as one.
          return AppEmptyState(
            title: _viewModel.anyVendors
                ? l10n.vendorMapOutside
                : l10n.vendorMapEmpty,
          );
        }
        if (_viewModel.selected != null) _measureCard();
        return Stack(
          children: [
            MapPinsView(
              controller: _controller,
              theme: theme,
              source: _load.feed.source(archive.provider),
              feed: _load.feed,
              centre: centre,
              zoom: _fallbackZoom,
              fitBounds: _fitBounds(),
              fitPadding: _fitPadding,
              pins: _pins(),
              creditText: widget.creditText,
              // the card is the panel at the bottom; the credit rides above it
              creditBottomInset:
                  _viewModel.selected == null ? 0 : _cardHeight + AppSpacing.sm,
              onPinTap: _viewModel.select,
              pinBuilder: _pin,
              labelled: _labelled,
            ),
            if (_viewModel.unplaced > 0)
              PositionedDirectional(
                top: AppSpacing.md,
                start: AppSpacing.md,
                end: AppSpacing.md,
                child: _UnplacedNote(count: _viewModel.unplaced, l10n: l10n),
              ),
            if (_viewModel.selected != null) ...[
              PositionedDirectional(
                start: AppSpacing.md,
                end: AppSpacing.md,
                bottom: AppSpacing.md,
                child: KeyedSubtree(
                  key: _cardKey,
                  child: VendorMapCard(
                    vendor: _viewModel.selected!,
                    onClose: _viewModel.clearSelection,
                    onOpen: widget.onOpenVendor,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// One marker per pinned shop. The widget is a small labelled dot: the name
  /// is what a customer scans for, and the dot is what they tap.
  List<MapPin> _pins() => [
    for (final vendor in _viewModel.pinned)
      MapPin(
        id: vendor.id,
        latitude: vendor.latitude!,
        longitude: vendor.longitude!,
        width: VendorMapPin.width,
        height: VendorMapPin.height,
      ),
  ];

  /// Every pin's point, as an area the map opens on.
  ///
  /// Null when there is nothing to fit. A fixed opening zoom is what put four
  /// shops in a town centre on top of each other; the pins themselves decide
  /// how close the map starts.
  LatLngBounds? _fitBounds() {
    final points = [for (final pin in _pins()) pin.point];
    if (points.isEmpty) return null;
    return LatLngBounds.fromPoints(points);
  }

  /// The widget for one pin, told whether its name may draw.
  Widget _pin(MapPin pin, bool labelled) {
    final vendor = _viewModel.pinned.firstWhere((v) => v.id == pin.id);
    return VendorMapPin(
      label: vendor.name(Localizations.localeOf(context).languageCode),
      closed: vendor.isClosed,
      selected: _viewModel.selected?.id == vendor.id,
      // the plan decides where the name goes, and a pin outside the plan is a
      // bare dot - the chosen pin is in the plan too, first, rather than
      // drawing its name over everything else
      slot: labelled ? _slots[pin.id] : null,
      labelWidth: _labelWidths[pin.id] ?? _pinWidth,
    );
  }

  /// Which shops get their names on the map as it stands.
  ///
  /// Every pin wants its name. Two names that would cross each other cannot
  /// both draw, so the shops taking orders keep theirs, the chosen pin always
  /// keeps its, and the rest fall back to the order the list arrived in. The
  /// dots all stay: a shop without a name is still there to tap.
  Set<String> _labelled(MapCamera camera) {
    final style = labelStyle(context);
    final widths = <String, double>{};
    final onScreen = <PinOnScreen>[];
    for (final pin in _pins()) {
      final vendor = _viewModel.pinned.firstWhere((v) => v.id == pin.id);
      final name = vendor.name(Localizations.localeOf(context).languageCode);
      widths[pin.id] = _labelWidth(name, style);
      onScreen.add(
        PinOnScreen(
          id: vendor.id,
          name: name,
          at: camera.latLngToScreenOffset(pin.point),
          open: !vendor.isClosed,
          selected: _viewModel.selected?.id == vendor.id,
        ),
      );
    }
    final input = pinClaims(
      onScreen,
      widthOf: (name) => _labelWidth(name, style),
    );
    final plan = planPinLabels(input.claims, reserved: input.dots);
    _labelWidths
      ..clear()
      ..addAll(widths);
    _slots = {
      for (final entry in plan.entries)
        entry.key: PinLabelSlot.values[entry.value],
    };
    return plan.keys.toSet();
  }

  /// How wide a shop's name draws, capped at the pin's own width. Measured
  /// rather than guessed, because Arabic names are not the same width as their
  /// English translation and the collision test has to be right in both.
  double _labelWidth(String name, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: Directionality.of(context),
      maxLines: 1,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: _pinWidth - 8);
    return painter.width + 8;
  }
}

class _UnplacedNote extends StatelessWidget {
  const _UnplacedNote({required this.count, required this.l10n});

  final int count;
  final CatalogLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Text(
          l10n.vendorMapUnplaced(count),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}
