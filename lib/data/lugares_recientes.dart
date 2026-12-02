import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'direccion_osm.dart';

/// Últimos lugares elegidos en el buscador. Se guardan cifrados y solo en este celular.
class LugaresRecientes {
  LugaresRecientes([FlutterSecureStorage? almacen])
      : _almacen = almacen ?? const FlutterSecureStorage();

  final FlutterSecureStorage _almacen;
  static const _llave = 'fixa_lugares_recientes';
  static const _maximo = 8;
  List<DireccionOsm>? _lugares;

  Future<List<DireccionOsm>> leer() async {
    if (_lugares case final lugares?) return lugares;
    try {
      final texto = await _almacen.read(key: _llave);
      final filas = jsonDecode(texto ?? '[]') as List;
      return _lugares = [
        for (final fila in filas)
          DireccionOsm.desdeGuardado(Map<String, dynamic>.from(fila as Map)),
      ];
    } catch (_) {
      // El historial es opcional: sin él, el buscador funciona igual.
      return _lugares = [];
    }
  }

  Future<void> agregar(DireccionOsm lugar) async {
    final anteriores = await leer();
    _lugares = [
      lugar,
      for (final otro in anteriores)
        if (otro.titulo != lugar.titulo || otro.detalle != lugar.detalle) otro,
    ].take(_maximo).toList();
    try {
      await _almacen.write(
          key: _llave,
          value: jsonEncode([for (final l in _lugares!) l.aGuardado()]));
    } catch (_) {
      // Sin almacenamiento queda en memoria hasta cerrar la app.
    }
  }
}
