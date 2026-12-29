import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/catalog_repository.dart';
import '../../l10n/catalog_localizations.dart';
import 'vendor_map_card.dart';
import 'vendor_map_layout.dart';
import 'vendor_map_pin.dart';
import 'widgets/vendor_map_controls.dart';
import 'widgets/vendor_map_pieces.dart';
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
///
/// It draws the shops it can place and says nothing about the ones it cannot:
/// each of those is still a shop the customer can order from, the list beside
/// this map holds every one of them, and how many the map could not place is our
/// gap, not the customer's (Ali, 29 Dec 2026: "why me as customer want to see
/// this. 5 shops are not on the map.").
class VendorMapBody extends StatefulWidget {
  const VendorMapBody({
    super.key,
    required this.repository,
    required this.creditText,
    this.customerPoint,
    this.onOpenVendor,
    this.onShowList,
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

  /// Switches back to the list, which is where every shop is. Only offered
  /// when the map has nothing at all to place: a map with no pin on it says
  /// there are no shops, and that is not true.
  final VoidCallback? onShowList;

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

  /// How wide a name may get inside the pin.
  static const _pinWidth = VendorMapPin.maxLabelWidth;

  /// Room around the fitted pins for a badge and the name under it.
  static const _fitPadding = EdgeInsets.fromLTRB(56, 56, 56, 64);

  /// The closest the Fit all control zooms in; a single shop lands here.
  static const _fitMaxZoom = 17.0;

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
    // no map file in this build: the pins have nowhere to sit, and the shops
    // are all in the list, which is where this screen sends the customer
    if (widget.tilesUrl.isEmpty) return _nothingToPlace(l10n);
    final failure = _load.shown;
    if (failure != null) {
      return AppErrorState(
        message: l10n.vendorMapFailed,
        retryLabel: l10n.vendorMapRetry,
        onRetry: _retry,
      );
    }
    return FutureBuilder<MapArchive>(
      future: _load.opening,
      builder: (context, snapshot) {
        final archive = snapshot.data;
        final theme = _load.theme;
        final opening = _viewModel.opening;
        if (archive == null || theme == null || _viewModel.loading) {
          return AppLoadingState(title: l10n.vendorMapTitle);
        }
        // not one shop can be placed: no point, or every point outside the
        // ground the archive covers. An empty map would say there are no shops,
        // so the screen points at the list instead and says nothing about why.
        if (opening == null) return _nothingToPlace(l10n);
        if (_viewModel.selected != null) _measureCard();
        final own = _ownPoint;
        final hasControls = _viewModel.pinned.isNotEmpty || own != null;
        return Stack(
          children: [
            MapPinsView(
              controller: _controller,
              theme: theme,
              source: _load.feed.source(archive.provider),
              feed: _load.feed,
              centre: opening.centre,
              zoom: opening.zoom,
              // framed by the Fit all rule, not by a second one
              fitBounds: opening.bounds,
              fitPadding: _fitPadding,
              fitMinZoom: VendorMapViewModel.fitMinZoom,
              fitMaxZoom: VendorMapViewModel.openingMaxZoom,
              pins: _pins(),
              creditText: widget.creditText,
              // the card is the panel at the bottom; the credit rides above it
              creditBottomInset: _viewModel.selected == null
                  ? 0
                  : _cardHeight + AppSpacing.sm,
              onPinTap: _viewModel.select,
              pinBuilder: _pin,
              labelled: _labelled,
            ),
            if (hasControls)
              PositionedDirectional(
                top: AppSpacing.md,
                end: AppSpacing.md,
                child: VendorMapControls(
                  fitAllLabel: l10n.vendorMapFitAll,
                  myLocationLabel: l10n.vendorMapMyLocation,
                  onFitAll: _viewModel.pinned.isEmpty ? null : _fitAll,
                  onMyLocation: own == null ? null : _goToCustomer,
                ),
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

  /// The map has no shop to show, so the screen hands the customer to the list
  /// that has them all. No count, no reason: nothing there is theirs to act on.
  Widget _nothingToPlace(CatalogLocalizations l10n) => AppEmptyState(
    title: l10n.vendorMapOnTheList,
    actionLabel: widget.onShowList == null ? null : l10n.vendorMapHide,
    onAction: widget.onShowList,
  );

  /// One marker per pinned shop, with the chosen shop last so its lifted
  /// badge paints over its neighbours.
  List<MapPin> _pins() => vendorMapPins(
    pinned: _viewModel.pinned,
    selectedId: _viewModel.selected?.id,
  );

  /// The customer's point only when the archive covers it: a control that
  /// jumps to ground with no tiles would only show a failed map.
  LocationFix? get _ownPoint {
    final own = widget.customerPoint;
    if (own == null || !own.isUsable) return null;
    return _viewModel.coverage.covers(lat: own.latitude, lon: own.longitude)
        ? own
        : null;
  }

  /// Every pin's point, as an area the Fit all control frames.
  LatLngBounds? _fitBounds() {
    final points = [for (final pin in _pins()) pin.point];
    if (points.isEmpty) return null;
    return LatLngBounds.fromPoints(points);
  }

  void _fitAll() {
    final bounds = _fitBounds();
    if (bounds == null) return;
    _controller.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: _fitPadding,
        minZoom: VendorMapViewModel.fitMinZoom,
        maxZoom: _fitMaxZoom,
      ),
    );
  }

  void _goToCustomer() {
    final own = _ownPoint;
    if (own == null) return;
    _controller.move(
      LatLng(own.latitude, own.longitude),
      VendorMapViewModel.customerZoom,
    );
  }

  /// The widget for one pin, told whether its name may draw.
  Widget _pin(MapPin pin, bool labelled) {
    final vendor = _viewModel.pinned.firstWhere((v) => v.id == pin.id);
    return VendorMapMarker(
      vendor: vendor,
      selected: _viewModel.selected?.id == vendor.id,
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
    final layout = layoutVendorLabels(
      context: context,
      camera: camera,
      pinned: _viewModel.pinned,
      selectedId: _viewModel.selected?.id,
      maxPinWidth: _pinWidth,
    );
    _labelWidths
      ..clear()
      ..addAll(layout.widths);
    _slots = layout.slots;
    return layout.shown;
  }
}
