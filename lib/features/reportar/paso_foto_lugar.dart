import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/tema.dart';
import '../../data/direccion_osm.dart';
import '../../data/mis_reportes.dart';
import '../../data/modelos.dart';
import '../../data/repositorio.dart';
import '../../ui/buscar_direccion.dart';
import '../../ui/comunes.dart';
import '../../ui/mapa_osm.dart';
import '../../ui/pin_categoria.dart';

class PasoFotoLugar extends StatefulWidget {
  const PasoFotoLugar(
      {super.key,
      required this.reporte,
      required this.alCambiar,
      required this.bloqueado});
  final NuevoReporte reporte;
  final VoidCallback alCambiar;
  final bool bloqueado;

  @override
  State<PasoFotoLugar> createState() => _PasoFotoLugarState();
}

class _PasoFotoLugarState extends State<PasoFotoLugar> {
  static const _maximoFoto = 3 * 1024 * 1024;
  final _selector = ImagePicker();
  bool _procesandoFoto = false;

  /// Casos abiertos de la misma categoría cerca del lugar elegido (R13).
  List<CasoCercano> _cercanos = [];

  @override
  void initState() {
    super.initState();
    if (widget.reporte.latitud == null || widget.reporte.longitud == null) {
      _inicializarUbicacion();
    } else {
      _buscarCercanos();
    }
    _recuperarFotoPerdida();
  }

  Future<void> _buscarCercanos() async {
    final reporte = widget.reporte;
    final categoria = reporte.categoria;
    final punto = _punto;
    if (categoria == null || punto == null) return;
    try {
      final cercanos = await context
          .read<MisReportes>()
          .repositorio
          .cercanos(categoria, punto.latitude, punto.longitude);
      if (mounted && _punto == punto) setState(() => _cercanos = cercanos);
    } on FixaError {
      // Si no responde, el mapa se muestra igual, sin los casos cercanos.
    }
  }

  Future<void> _inicializarUbicacion() async {
    try {
      final punto = await miUbicacion();
      if (!mounted) return;
      widget.reporte
        ..latitud = punto.latitude
        ..longitud = punto.longitude;
      widget.alCambiar();
    } catch (_) {
      if (!mounted) return;
      widget.reporte
        ..latitud = centroFixa.latitude
        ..longitud = centroFixa.longitude;
      widget.alCambiar();
    }
    _buscarCercanos();
  }

  /// Toma la foto con la cámara o la elige de la galería del teléfono.
  Future<void> _elegirFoto(ImageSource origen) => _prepararFoto(() async {
        try {
          return await _selector.pickImage(source: origen);
        } catch (_) {
          // Sin cámara (por ejemplo, en algunos emuladores) se abre la galería.
          if (origen != ImageSource.camera) rethrow;
          return await _selector.pickImage(source: ImageSource.gallery);
        }
      });

  /// Con poca memoria, Android puede cerrar la app mientras la cámara está abierta. La foto
  /// tomada queda pendiente y se recupera aquí al volver a este paso.
  Future<void> _recuperarFotoPerdida() async {
    if (defaultTargetPlatform != TargetPlatform.android ||
        widget.reporte.foto != null) {
      return;
    }
    final LostDataResponse perdida;
    try {
      perdida = await _selector.retrieveLostData();
    } catch (_) {
      return;
    }
    final archivo = perdida.file;
    if (perdida.isEmpty || archivo == null || !mounted) return;
    await _prepararFoto(() async => archivo);
  }

  /// Comprime la foto a WebP de hasta 3 MB y la deja en el reporte.
  Future<void> _prepararFoto(Future<XFile?> Function() obtener) async {
    if (_procesandoFoto) return;
    setState(() => _procesandoFoto = true);
    try {
      final foto = await obtener();
      if (foto == null || !mounted) return;
      for (final calidad in [80, 65, 50]) {
        final webp = await FlutterImageCompress.compressWithFile(
          foto.path,
          minWidth: 1600,
          minHeight: 1600,
          quality: calidad,
          format: CompressFormat.webp,
        );
        if (!mounted) return;
        if (webp != null &&
            webp.isNotEmpty &&
            webp.lengthInBytes <= _maximoFoto) {
          widget.reporte.foto = webp;
          widget.alCambiar();
          return;
        }
      }
      mostrarMensaje(context,
          'No se pudo preparar una foto de hasta 3 MB. Intenta tomarla otra vez.');
    } on PlatformException {
      if (mounted) {
        mostrarMensaje(
            context, 'No pudimos abrir la cámara o preparar la foto.');
      }
    } on UnsupportedError {
      if (mounted) {
        mostrarMensaje(context, 'Este dispositivo no pudo preparar la foto.');
      }
    } finally {
      if (mounted) setState(() => _procesandoFoto = false);
    }
  }

  Future<void> _editar() async {
    final reporte = widget.reporte;
    final resultado = await Navigator.of(context).push<_Lugar>(
      MaterialPageRoute(
          builder: (_) => _EditarLugar(
              categoria: reporte.categoria,
              punto: _punto,
              direccion: reporte.direccion)),
    );
    if (!mounted || resultado == null) return;
    reporte
      ..latitud = resultado.punto.latitude
      ..longitud = resultado.punto.longitude
      ..direccion = resultado.direccion;
    widget.alCambiar();
    _buscarCercanos();
  }

  LatLng? get _punto {
    final reporte = widget.reporte;
    return reporte.latitud == null || reporte.longitud == null
        ? null
        : LatLng(reporte.latitud!, reporte.longitud!);
  }

  @override
  Widget build(BuildContext context) {
    final reporte = widget.reporte;
    final punto = _punto;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        Text('Foto y lugar', style: tituloFixa(23)),
        const SizedBox(height: 16),
        TarjetaFixa(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Foto obligatoria', style: tituloFixa(17)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 2.3,
                  child: _procesandoFoto
                      ? const Center(child: CircularProgressIndicator())
                      : reporte.foto == null
                          ? Container(
                              color: FixaColores.papel,
                              child: const Center(
                                child: Icon(Icons.photo_camera_outlined,
                                    color: FixaColores.hojaOscura, size: 40),
                              ),
                            )
                          : Image.memory(reporte.foto!,
                              fit: BoxFit.cover,
                              semanticLabel: 'Foto del problema'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _BotonFoto(
                      texto: 'Tomar foto',
                      icono: Icons.photo_camera_outlined,
                      onPressed: _procesandoFoto || widget.bloqueado
                          ? null
                          : () => _elegirFoto(ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BotonFoto(
                      texto: 'Subir foto',
                      icono: Icons.photo_library_outlined,
                      onPressed: _procesandoFoto || widget.bloqueado
                          ? null
                          : () => _elegirFoto(ImageSource.gallery),
                    ),
                  ),
                ],
              ),
              if (reporte.foto != null) ...[
                const SizedBox(height: 10),
                const Text('Evita incluir rostros o placas.',
                    style: TextStyle(fontSize: 13, color: FixaColores.tinta2)),
              ],
              // Explica por qué «Continuar» sigue deshabilitado.
              if (reporte.foto == null && !_procesandoFoto) ...[
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 18, color: FixaColores.tinta2),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Toma o sube una foto del problema para continuar.',
                        style:
                            TextStyle(fontSize: 13, color: FixaColores.tinta2),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 15),
        TarjetaFixa(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ubicación', style: tituloFixa(17)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 2.1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MapaOsm(
                        key: ValueKey(punto),
                        centro: punto ?? centroFixa,
                        zoom: 16.5,
                        interactivo: false,
                        marcadores: [
                          for (final caso in _cercanos)
                            if (caso.latitud != null && caso.longitud != null)
                              Marker(
                                point: LatLng(caso.latitud!, caso.longitud!),
                                width: 24,
                                height: 32,
                                alignment: Alignment.topCenter,
                                child: Opacity(
                                  opacity: 0.75,
                                  child: PinCategoria(reporte.categoria),
                                ),
                              ),
                        ],
                      ),
                      Center(child: _PinLugar(reporte.categoria)),
                    ],
                  ),
                ),
              ),
              if (_cercanos.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _cercanos.length == 1
                      ? 'Hay 1 reporte abierto cerca. Si es el mismo problema, podrás apoyarlo.'
                      : 'Hay ${_cercanos.length} reportes abiertos cerca. Si es el mismo problema, podrás apoyarlo.',
                  style:
                      const TextStyle(fontSize: 13, color: FixaColores.tinta2),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.map_outlined,
                      color: FixaColores.hojaOscura, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reporte.direccion?.titulo ?? reporte.lugarVisible,
                          style: tituloFixa(15),
                        ),
                        if (reporte.direccion?.detalle case final detalle?
                            when detalle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            detalle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, color: FixaColores.tinta2),
                          ),
                        ],
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: widget.bloqueado ? null : _editar,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Editar',
                              style: TextStyle(
                                  color: FixaColores.hojaOscura,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14)),
                          SizedBox(width: 2),
                          Icon(Icons.chevron_right,
                              size: 18, color: FixaColores.hojaOscura),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Pin fijo al centro del mapa, con el color de la categoría elegida. La punta marca el lugar.
class _PinLugar extends StatelessWidget {
  const _PinLugar(this.categoria);
  final CodigoCategoria? categoria;

  @override
  Widget build(BuildContext context) => FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: PinCategoria(categoria, size: const Size(38, 50)),
      );
}

class _Lugar {
  const _Lugar(this.punto, this.direccion);
  final LatLng punto;
  final DireccionOsm? direccion;
}

class _EditarLugar extends StatefulWidget {
  const _EditarLugar({this.categoria, this.punto, this.direccion});
  final CodigoCategoria? categoria;
  final LatLng? punto;
  final DireccionOsm? direccion;

  @override
  State<_EditarLugar> createState() => _EditarLugarState();
}

class _EditarLugarState extends State<_EditarLugar> {
  final _mapa = MapController();
  late LatLng _punto = widget.punto ?? centroFixa;
  late DireccionOsm? _direccion = widget.direccion;
  bool _ubicando = false;

  @override
  void dispose() {
    _mapa.dispose();
    super.dispose();
  }

  void _elegir(LatLng punto, [DireccionOsm? direccion]) {
    _mapa.move(punto, 17);
    _punto = punto;
    _direccion = direccion;
  }

  Future<void> _ubicar() async {
    if (_ubicando) return;
    setState(() => _ubicando = true);
    try {
      final punto = await miUbicacion();
      if (mounted) _elegir(punto);
    } catch (error) {
      if (mounted) {
        mostrarMensaje(
            context,
            error is FixaError
                ? error.mensaje
                : 'No se pudo obtener tu ubicación.');
      }
    } finally {
      if (mounted) setState(() => _ubicando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Editar ubicación')),
        // El teclado se pone encima del mapa en vez de achicarlo.
        resizeToAvoidBottomInset: false,
        // El mapa ocupa todo el alto libre de la pantalla, como en una app de mapas.
        body: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BuscarDireccion(
                etiqueta: 'Buscar dirección o referencia',
                colorLugar: colorCategoria(widget.categoria),
                alElegir: (direccion) => _elegir(direccion.punto, direccion),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MapaOsm(
                        centro: _punto,
                        zoom: 16,
                        controlador: _mapa,
                        alTocar: (_, punto) => _elegir(punto),
                        alMover: (camara, gesto) {
                          if (!gesto) return;
                          _punto = camara.center;
                          _direccion = null;
                        },
                      ),
                      IgnorePointer(
                          child: Center(child: _PinLugar(widget.categoria))),
                      Positioned(
                        right: 8,
                        bottom: 28,
                        child: IconButton.filled(
                          tooltip: 'Usar mi ubicación',
                          onPressed: _ubicando ? null : _ubicar,
                          icon: _ubicando
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text('Mueve el mapa hasta el lugar del problema.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        bottomNavigationBar: BarraAccion(
          child: BotonPrincipal(
            texto: 'Confirmar ubicación',
            icono: Icons.check,
            onPressed: () => Navigator.pop(context, _Lugar(_punto, _direccion)),
          ),
        ),
      );
}

/// Botón con borde para tomar o subir la foto del problema.
class _BotonFoto extends StatelessWidget {
  const _BotonFoto(
      {required this.texto, required this.icono, required this.onPressed});
  final String texto;
  final IconData icono;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icono, color: FixaColores.hojaOscura),
        label: Text(
          texto,
          style: const TextStyle(
              color: FixaColores.hojaOscura, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: FixaColores.linea),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      );
}
