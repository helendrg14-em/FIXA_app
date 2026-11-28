import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

import 'direccion_osm.dart';
import 'modelos.dart';

/// Reporte a medio llenar. Android puede cerrar la app cuando está en segundo plano (o mientras
/// la cámara está abierta); con el borrador el vecino sigue donde se quedó en vez de empezar de
/// nuevo. Solo vive en el celular y se borra al enviar o al salir de «Reportar».
class Borrador {
  const Borrador({
    required this.reporte,
    required this.paso,
    required this.guardarEnCelular,
    required this.guardadoEl,
  });

  final NuevoReporte reporte;
  final int paso;
  final bool guardarEnCelular;
  final DateTime guardadoEl;

  /// Un borrador de hace más de un día ya no se ofrece: el problema pudo cambiar.
  static const vigencia = Duration(hours: 24);

  bool vigente(DateTime ahora) => ahora.difference(guardadoEl) < vigencia;

  Map<String, dynamic> aJson() {
    final r = reporte;
    final ficha = r.fichaCategoria;
    final direccion = r.direccion;
    return {
      'clave': r.claveIdempotencia,
      'paso': paso,
      'guardarEnCelular': guardarEnCelular,
      'guardadoEl': guardadoEl.toIso8601String(),
      if (ficha != null)
        'categoria': {
          'codigo': ficha.codigo.name,
          'nombre': ficha.nombre,
          'descripcion': ficha.descripcion,
          'unidad': ficha.unidad,
        },
      if (r.tipo != null)
        'tipo': {'valor': r.tipo!.valor, 'texto': r.tipo!.texto},
      'luminarias': r.numeroLuminarias,
      'latitud': r.latitud,
      'longitud': r.longitud,
      if (direccion != null)
        'direccion': {
          'latitud': direccion.punto.latitude,
          'longitud': direccion.punto.longitude,
          'titulo': direccion.titulo,
          'detalle': direccion.detalle,
        },
      'descripcion': r.descripcion,
      'correo': r.correo,
    };
  }

  static Borrador? desdeJson(Map<String, dynamic> json, Uint8List? foto) {
    final clave = json['clave'];
    final guardadoEl = DateTime.tryParse(json['guardadoEl'] as String? ?? '');
    if (clave is! String || guardadoEl == null) return null;

    final reporte = NuevoReporte(claveIdempotencia: clave)
      ..numeroLuminarias = json['luminarias'] as int?
      ..latitud = (json['latitud'] as num?)?.toDouble()
      ..longitud = (json['longitud'] as num?)?.toDouble()
      ..descripcion = json['descripcion'] as String? ?? ''
      ..correo = json['correo'] as String?
      ..foto = foto;

    if (json['categoria'] case final Map<String, dynamic> c) {
      final codigo = CodigoCategoria.desdeApi(c['codigo'] as String?);
      if (codigo != null) {
        reporte
          ..categoria = codigo
          ..fichaCategoria = Categoria(
            codigo: codigo,
            nombre: c['nombre'] as String? ?? codigo.etiqueta,
            descripcion: c['descripcion'] as String? ?? '',
            unidad: c['unidad'] as String?,
          );
      }
    }
    if (json['tipo'] case final Map<String, dynamic> t) {
      reporte.tipo = TipoIncidencia(t['valor'] as String, t['texto'] as String);
    }
    if (json['direccion'] case final Map<String, dynamic> d) {
      reporte.direccion = DireccionOsm(
        punto: LatLng((d['latitud'] as num).toDouble(),
            (d['longitud'] as num).toDouble()),
        titulo: d['titulo'] as String? ?? '',
        detalle: d['detalle'] as String? ?? '',
      );
    }

    // Sin categoría no se puede pasar del paso 1; sin foto, del paso 2.
    var paso = (json['paso'] as int? ?? 1).clamp(1, 3);
    if (reporte.fichaCategoria == null) paso = 1;
    if (paso == 3 && reporte.foto == null) paso = 2;

    return Borrador(
      reporte: reporte,
      paso: paso,
      guardarEnCelular: json['guardarEnCelular'] as bool? ?? true,
      guardadoEl: guardadoEl,
    );
  }
}

/// Guarda el borrador en la carpeta privada de la app (otras apps no la pueden leer).
class AlmacenBorrador {
  Future<void> _cola = Future.value();
  Uint8List? _fotoEscrita;

  Future<Directory> _carpeta() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}borrador_reporte');
  }

  /// Las operaciones van en fila para que un «borrar» no se cruce con un «guardar».
  Future<T?> _enFila<T>(Future<T> Function() operacion) {
    final resultado = _cola.then((_) => operacion());
    _cola = resultado.then((_) {}, onError: (_) {});
    // Un borrador que no se pudo leer o escribir no debe trabar el reporte.
    return resultado.then<T?>((valor) => valor, onError: (_) => null);
  }

  Future<Borrador?> leer() => _enFila<Borrador?>(() async {
        final carpeta = await _carpeta();
        final datos = File('${carpeta.path}/datos.json');
        if (!await datos.exists()) return null;
        final foto = File('${carpeta.path}/foto.webp');
        final bytes = await foto.exists() ? await foto.readAsBytes() : null;
        final json = jsonDecode(await datos.readAsString());
        final borrador = json is Map<String, dynamic>
            ? Borrador.desdeJson(json, bytes)
            : null;
        _fotoEscrita = borrador?.reporte.foto;
        return borrador;
      });

  Future<void> guardar(Borrador borrador) => _enFila(() async {
        final carpeta = await _carpeta();
        await carpeta.create(recursive: true);
        final foto = File('${carpeta.path}/foto.webp');
        final bytes = borrador.reporte.foto;
        // La foto pesa más que el resto: solo se reescribe cuando cambia.
        if (!identical(bytes, _fotoEscrita)) {
          if (bytes == null) {
            if (await foto.exists()) await foto.delete();
          } else {
            await foto.writeAsBytes(bytes, flush: true);
          }
          _fotoEscrita = bytes;
        }
        await File('${carpeta.path}/datos.json')
            .writeAsString(jsonEncode(borrador.aJson()), flush: true);
      });

  Future<void> borrar() => _enFila(() async {
        _fotoEscrita = null;
        final carpeta = await _carpeta();
        if (await carpeta.exists()) await carpeta.delete(recursive: true);
      });
}

/// Versión en memoria para las pruebas.
class AlmacenBorradorEnMemoria extends AlmacenBorrador {
  AlmacenBorradorEnMemoria([this.borrador]);
  Borrador? borrador;

  @override
  Future<Borrador?> leer() async => borrador;

  @override
  Future<void> guardar(Borrador borrador) async => this.borrador = borrador;

  @override
  Future<void> borrar() async => borrador = null;
}
