/// Public API of the location module. Other modules import only this file
/// (AGENTS.md rule 1).
library;

export 'l10n/location_localizations.dart';
export 'src/data/geolocator_location_service.dart';
export 'src/data/function_reverse_geocoder.dart';
export 'src/domain/location_fix.dart';
export 'src/domain/map_coverage.dart';
export 'src/domain/reverse_geocoder.dart';
export 'src/domain/location_service.dart';
export 'src/data/map_bench.dart';
export 'src/data/map_bench_open.dart';
export 'src/data/map_band_reader.dart';
export 'src/data/map_tile_log.dart';
export 'src/data/map_load.dart';
export 'src/data/map_tile_feed.dart';
export 'src/data/map_endpoints.dart';
export 'src/data/map_theme.dart';
export 'src/domain/distanced.dart';
export 'src/domain/geo_distance.dart';
export 'src/domain/pin_hit.dart';
export 'src/domain/pin_tap.dart';
export 'src/domain/nearest_first.dart';
export 'src/presentation/map_credit.dart';
export 'src/presentation/map_pins_view.dart';
export 'src/presentation/map_notice.dart';
export 'src/presentation/map_state_surface.dart';
export 'src/presentation/pins_map.dart';
export 'src/presentation/pin_map.dart';
export 'src/presentation/pin_map_status.dart';
export 'src/presentation/pin_picker_view_model.dart';
