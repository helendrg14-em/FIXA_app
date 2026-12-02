import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/config.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';

const centroFixa = LatLng(AppConfig.latInicial, AppConfig.lngInicial);

class MapaOsm extends StatelessWidget {
  const MapaOsm({
    super.key,
    required this.centro,
    required this.zoom,
    this.controlador,
    this.interactivo = true,
    this.marcadores = const [],
    this.alMover,
    this.alTocar,
  });

  final LatLng centro;
  final double zoom;
  final MapController? controlador;
  final bool interactivo;
  final List<Marker> marcadores;
  final PositionCallback? alMover;
  final TapCallback? alTocar;

  @override
  Widget build(BuildContext context) => FlutterMap(
        mapController: controlador,
        options: MapOptions(
          initialCenter: centro,
          initialZoom: zoom,
          maxZoom: 19,
          interactionOptions: InteractionOptions(
            flags: interactivo
                ? InteractiveFlag.all & ~InteractiveFlag.rotate
                : InteractiveFlag.none,
          ),
          onPositionChanged: alMover,
          onTap: alTocar,
        ),
        children: [
          TileLayer(
            urlTemplate: AppConfig.tilesOsm,
            userAgentPackageName: AppConfig.userAgent,
            maxNativeZoom: 19,
          ),
          if (marcadores.isNotEmpty) MarkerLayer(markers: marcadores),
          const SimpleAttributionWidget(
            source: Text('© OpenStreetMap',
                style: TextStyle(fontSize: 11, color: FixaColores.tinta2)),
            backgroundColor: Colors.transparent,
          ),
        ],
      );
}

Future<LatLng> miUbicacion() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const FixaError('Activa el GPS para usar tu ubicación.');
  }
  var permiso = await Geolocator.checkPermission();
  if (permiso == LocationPermission.denied) {
    permiso = await Geolocator.requestPermission();
  }
  if (permiso == LocationPermission.denied ||
      permiso == LocationPermission.deniedForever) {
    throw const FixaError('Activa el permiso de ubicación para usar el GPS.');
  }
  final posicion = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
    accuracy: LocationAccuracy.high,
    timeLimit: Duration(seconds: 15),
  ));
  return LatLng(posicion.latitude, posicion.longitude);
}
