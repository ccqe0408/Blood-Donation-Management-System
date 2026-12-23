import 'package:flutter/material.dart';
import '../config/theme.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:latlong2/latlong.dart';

// OpenFreeMap's "Liberty" style: free vector tiles from OpenStreetMap data, no
// key or account, and the same map the web console shows. It looks much like
// Google Maps (soft colours, clear labels).
const _styleUri = 'https://tiles.openfreemap.org/styles/liberty';

/// The map itself, as the first child of a [FlutterMap]. If OpenFreeMap
/// cannot be reached it falls back to the plain OpenStreetMap tiles, so the
/// map still shows where to go.
class AppMapTiles extends StatefulWidget {
  const AppMapTiles({super.key});

  // Read once per app run and shared by every map.
  static Future<vt.Style?>? _style;

  static Future<vt.Style?> _load() => _style ??= const vt.StyleReader(uri: _styleUri).read().then<vt.Style?>((style) => style).catchError((_) {
        _style = null; // try again on the next map
        return null;
      });

  @override
  State<AppMapTiles> createState() => _AppMapTilesState();
}

class _AppMapTilesState extends State<AppMapTiles> {
  late final Future<vt.Style?> _style = AppMapTiles._load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<vt.Style?>(
      future: _style,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const SizedBox.shrink();
        final style = snapshot.data;
        if (style == null) {
          return Stack(children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.blooddonation.user'),
            const _MapAttribution('© OpenStreetMap contributors'),
          ]);
        }
        return Stack(children: [
          vt.VectorTileLayer(
            // Flat buildings, as on Google Maps: blocks would hide the street.
            theme: vt.Theme(id: '${style.theme.id}-flat', layers: style.theme.layers.where((l) => l.id != 'building-3d').toList()),
            tileProviders: style.providers,
            rasterSources: style.rasterSources,
            sprites: style.sprites,
            glyphs: style.glyphs,
          ),
          _MapAttribution(style.attributions.map((a) => a.text).join(' · ')),
        ]);
      },
    );
  }
}

/// The map data credit: one small line in the corner that shortens itself on
/// a narrow map (flutter_map's own widget overflows on a phone).
class _MapAttribution extends StatelessWidget {
  final String text;
  const _MapAttribution(this.text);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomRight,
      child: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(6)),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppTheme.muted),
        ),
      ),
    );
  }
}

/// A map pin like Google Maps', its tip on [point].
Marker appMapPin(LatLng point, {Color color = AppTheme.crimson, IconData? icon, VoidCallback? onTap}) {
  return Marker(
    point: point,
    width: 40,
    height: 48,
    alignment: Alignment.topCenter,
    child: GestureDetector(
      onTap: onTap,
      child: Stack(alignment: Alignment.topCenter, children: [
        Icon(Icons.location_on, size: 48, color: color, shadows: const [Shadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))]),
        Positioned(
          top: 9,
          child: Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: icon == null ? null : Icon(icon, size: 13, color: color),
          ),
        ),
      ]),
    ),
  );
}

/// The donor's own position: a blue dot with a soft halo, as on Google Maps.
Marker userLocationDot(LatLng point) {
  return Marker(
    point: point,
    width: 44,
    height: 44,
    child: Stack(alignment: Alignment.center, children: [
      Container(width: 40, height: 40, decoration: BoxDecoration(color: AppTheme.info.withValues(alpha: 0.15), shape: BoxShape.circle)),
      Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: AppTheme.info,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: AppTheme.info.withValues(alpha: 0.4), blurRadius: 6)],
        ),
      ),
    ]),
  );
}

/// A small, still map of one place for a detail screen: shows where it is at
/// a glance without taking over the screen or catching the page's scroll.
/// [onTap] opens a full map or directions.
class PlaceMapPreview extends StatelessWidget {
  final LatLng point;
  final double height;
  final VoidCallback? onTap;
  final IconData? pinIcon;
  const PlaceMapPreview({super.key, required this.point, this.height = 150, this.onTap, this.pinIcon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(children: [
        IgnorePointer(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: point,
              initialZoom: 15,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
            ),
            children: [
              const AppMapTiles(),
              MarkerLayer(markers: [appMapPin(point, color: AppTheme.brand, icon: pinIcon)]),
            ],
          ),
        ),
        if (onTap != null) Positioned.fill(child: Material(type: MaterialType.transparency, child: InkWell(onTap: onTap))),
      ]),
    );
  }
}
