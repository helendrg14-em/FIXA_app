import 'package:dio/dio.dart';

import '../core/config.dart';
import 'direccion_osm.dart';
import 'repositorio.dart';

class GeocodificadorOsm {
  GeocodificadorOsm({Dio? dio, Dio? sugerencias})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.geocodificadorOsm,
              headers: {
                'User-Agent': 'FIXA (${AppConfig.userAgent})',
                'Accept-Language': 'es'
              },
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            )),
        _sugerencias = sugerencias ??
            Dio(BaseOptions(
              baseUrl: AppConfig.sugerenciasOsm,
              headers: {'User-Agent': 'FIXA (${AppConfig.userAgent})'},
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ));

  final Dio _dio;
  final Dio _sugerencias;
  final _cacheSugerencias = <String, List<DireccionOsm>>{};
  CancelToken? _sugerenciaEnCurso;
  final _cache = <String, List<DireccionOsm>>{};
  DateTime? _ultimaConsulta;
  bool _consultando = false;

  Future<List<DireccionOsm>> buscar(String texto) async {
    final consulta = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    final clave = consulta.toLowerCase();
    final guardado = _cache[clave];
    if (guardado != null) return guardado;
    final anterior = _ultimaConsulta;
    if (_consultando ||
        (anterior != null &&
            DateTime.now().difference(anterior) < const Duration(seconds: 1))) {
      throw const FixaError(
          'Espera un segundo antes de buscar otra dirección.');
    }
    _consultando = true;
    _ultimaConsulta = DateTime.now();
    try {
      final res = await _dio.get<List<dynamic>>('/search', queryParameters: {
        'q': '$consulta, ${AppConfig.ciudad}, Bolivia',
        'format': 'jsonv2',
        'addressdetails': 1,
        'countrycodes': 'bo',
        'limit': 5,
      });
      final resultados = [
        for (final fila in res.data ?? const [])
          DireccionOsm.desdeJson(Map<String, dynamic>.from(fila as Map)),
      ];
      if (_cache.length >= 50) _cache.remove(_cache.keys.first);
      return _cache[clave] = resultados;
    } on DioException {
      throw const FixaError(
          'No pudimos buscar la dirección. Intenta de nuevo.');
    } on FormatException {
      throw const FixaError('OpenStreetMap no devolvió una dirección válida.');
    } finally {
      _consultando = false;
    }
  }

  /// Lugares de Santa Cruz que coinciden con lo escrito. Es una ayuda: si el servicio no
  /// responde devuelve una lista vacía y el vecino puede pulsar Buscar o mover el mapa.
  Future<List<DireccionOsm>> sugerir(String texto) async {
    final consulta = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    final clave = consulta.toLowerCase();
    // La consulta anterior ya no sirve: el texto cambió.
    _sugerenciaEnCurso?.cancel();
    if (consulta.isEmpty) return const [];
    final guardado = _cacheSugerencias[clave];
    if (guardado != null) return guardado;
    final cancelar = _sugerenciaEnCurso = CancelToken();
    try {
      final res = await _sugerencias.get<Map<String, dynamic>>('/api/',
          cancelToken: cancelar,
          queryParameters: {
            'q': consulta,
            'lat': AppConfig.latInicial,
            'lon': AppConfig.lngInicial,
            'bbox': AppConfig.zonaSugerencias,
            'limit': 8,
          });
      final vistos = <String>{};
      final lugares = [
        for (final fila in res.data?['features'] as List? ?? const [])
          if (DireccionOsm.desdePhoton(Map<String, dynamic>.from(fila as Map))
              case final lugar?)
            // OpenStreetMap suele tener el mismo lugar como punto y como edificio.
            if (vistos.add('${lugar.titulo}|${lugar.detalle}'.toLowerCase()))
              lugar,
      ].take(5).toList();
      if (_cacheSugerencias.length >= 100) {
        _cacheSugerencias.remove(_cacheSugerencias.keys.first);
      }
      return _cacheSugerencias[clave] = lugares;
    } on DioException {
      return const [];
    } on TypeError {
      return const [];
    }
  }
}
