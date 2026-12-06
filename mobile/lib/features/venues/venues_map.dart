import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/location.dart';
import '../../core/theme/tokens.dart';
import 'venue.dart';
import 'venue_card.dart';

/// Map of venues. Pins are coloured by "open now"; tapping one shows its
/// card at the bottom.
class VenuesMap extends ConsumerStatefulWidget {
  const VenuesMap({super.key, required this.venues, this.userLocation});

  final List<Venue> venues;
  final LatLngPoint? userLocation;

  @override
  ConsumerState<VenuesMap> createState() => _VenuesMapState();
}

class _VenuesMapState extends ConsumerState<VenuesMap> {
  final _map = MapController();
  String? _selectedId;

  LatLng get _center {
    final me = widget.userLocation;
    if (me != null) return LatLng(me.latitude, me.longitude);
    final first = widget.venues.firstOrNull;
    if (first != null) return LatLng(first.latitude, first.longitude);
    return const LatLng(AppConfig.defaultLat, AppConfig.defaultLng);
  }

  @override
  void didUpdateWidget(VenuesMap old) {
    super.didUpdateWidget(old);
    final me = widget.userLocation;
    if (me != null && me != old.userLocation) {
      _map.move(LatLng(me.latitude, me.longitude), 14);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.venues
        .where((v) => v.id == _selectedId)
        .firstOrNull;
    final me = widget.userLocation;

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _center,
            initialZoom: 13,
            onTap: (_, _) => setState(() => _selectedId = null),
          ),
          children: [
            TileLayer(
              urlTemplate: AppConfig.mapTileUrl,
              userAgentPackageName: 'app.nightlife.nightlife',
              tileBuilder: AppConfig.mapTilesAreDark
                  ? null
                  : darkModeTileBuilder,
            ),
            MarkerLayer(
              markers: [
                if (me != null)
                  Marker(
                    point: LatLng(me.latitude, me.longitude),
                    width: 20,
                    height: 20,
                    child: const _MyLocationDot(),
                  ),
                for (final v in widget.venues)
                  Marker(
                    point: LatLng(v.latitude, v.longitude),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: _VenuePin(
                      venue: v,
                      selected: v.id == _selectedId,
                      onTap: () => setState(() => _selectedId = v.id),
                    ),
                  ),
              ],
            ),
            SimpleAttributionLayer.singleLink(
              text: '© ${AppConfig.mapAttribution}',
              alignment: Alignment.topLeft,
              backgroundColor: NColors.surface.withValues(alpha: 0.85),
              foregroundColor: NColors.textSecondary,
            ),
          ],
        ),
        if (selected != null)
          Positioned(
            left: NSpace.lg,
            right: NSpace.lg,
            bottom: NSpace.lg,
            child: VenueCard(venue: selected),
          ),
      ],
    );
  }
}

class _VenuePin extends StatelessWidget {
  const _VenuePin({
    required this.venue,
    required this.selected,
    required this.onTap,
  });

  final Venue venue;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = venue.isOpenNow == true ? NColors.accent : NColors.textMuted;
    return Semantics(
      button: true,
      label:
          '${venue.name}, ${venue.isOpenNow == true ? 'open now' : 'closed'}',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.25 : 1,
          duration: NMotion.fast,
          child: Icon(
            Icons.location_on,
            size: 44,
            color: selected ? NColors.live : color,
          ),
        ),
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: NColors.live,
      shape: BoxShape.circle,
      border: Border.all(color: NColors.textPrimary, width: 3),
    ),
  );
}
