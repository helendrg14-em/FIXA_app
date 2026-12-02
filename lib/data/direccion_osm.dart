import 'package:latlong2/latlong.dart';

class DireccionOsm {
  const DireccionOsm(
      {required this.punto, required this.titulo, required this.detalle});

  final LatLng punto;
  final String titulo;
  final String detalle;

  factory DireccionOsm.desdeJson(Map<String, dynamic> json) {
    final direccion = json['address'] as Map<String, dynamic>? ?? const {};
    final titulo = [
      direccion['road'],
      direccion['pedestrian'],
      json['name'],
    ].whereType<String>().where((valor) => valor.isNotEmpty).firstOrNull;
    final detalle = [
      direccion['city_district'],
      direccion['suburb'],
      direccion['neighbourhood'],
    ]
        .whereType<String>()
        .where((valor) => valor.isNotEmpty)
        .toSet()
        .join(' · ');
    final nombre = json['display_name'] as String? ?? '';
    return DireccionOsm(
      punto: LatLng(double.parse(json['lat'] as String),
          double.parse(json['lon'] as String)),
      titulo: titulo ?? nombre.split(',').first,
      detalle: detalle.isEmpty ? nombre : detalle,
    );
  }

  /// Sugerencia de Photon (GeoJSON). Devuelve null si no trae nombre ni calle.
  static DireccionOsm? desdePhoton(Map<String, dynamic> json) {
    final datos = json['properties'];
    final geometria = json['geometry'];
    final coordenadas = geometria is Map ? geometria['coordinates'] : null;
    if (datos is! Map || coordenadas is! List || coordenadas.length < 2) {
      return null;
    }
    String? texto(String campo) {
      final valor = datos[campo];
      return valor is String && valor.isNotEmpty ? valor : null;
    }

    final calle = [texto('street'), texto('housenumber')].nonNulls.join(' ');
    final titulo = texto('name') ?? calle;
    if (titulo.isEmpty) return null;
    return DireccionOsm(
      punto: LatLng((coordenadas[1] as num).toDouble(),
          (coordenadas[0] as num).toDouble()),
      titulo: titulo,
      detalle: {
        if (calle.isNotEmpty && calle != titulo) calle,
        texto('locality'),
        texto('district'),
      }.nonNulls.where((parte) => parte != titulo).join(' · '),
    );
  }

  factory DireccionOsm.desdeGuardado(Map<String, dynamic> json) => DireccionOsm(
        punto: LatLng((json['latitud'] as num).toDouble(),
            (json['longitud'] as num).toDouble()),
        titulo: json['titulo'] as String,
        detalle: json['detalle'] as String? ?? '',
      );

  Map<String, dynamic> aGuardado() => {
        'latitud': punto.latitude,
        'longitud': punto.longitude,
        'titulo': titulo,
        'detalle': detalle,
      };
}
