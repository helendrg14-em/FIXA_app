import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/tema.dart';
import '../data/direccion_osm.dart';
import '../data/geocodificador_osm.dart';
import '../data/lugares_recientes.dart';
import '../data/repositorio.dart';

/// Buscador de lugares con sugerencias desde la primera letra. Al enfocarlo muestra los lugares
/// elegidos antes. La lista flota sobre el mapa, así que no lo achica.
class BuscarDireccion extends StatefulWidget {
  const BuscarDireccion(
      {super.key,
      required this.alElegir,
      this.etiqueta = 'Buscar dirección',
      this.colorLugar});
  final ValueChanged<DireccionOsm> alElegir;
  final String etiqueta;
  final Color? colorLugar;

  @override
  State<BuscarDireccion> createState() => _BuscarDireccionState();
}

class _BuscarDireccionState extends State<BuscarDireccion> {
  /// Espera a que se deje de escribir para no consultar por cada tecla.
  static const _pausa = Duration(milliseconds: 300);
  static const _maximoRecientes = 3;
  static const _maximoVisible = 6;

  final _texto = TextEditingController();
  final _foco = FocusNode();
  final _lista = OverlayPortalController();
  final _ancla = LayerLink();
  final _campo = GlobalKey();
  Timer? _reloj;
  int _consulta = 0;

  /// Todo el historial y la parte que coincide con lo escrito.
  List<DireccionOsm> _historial = [];
  List<DireccionOsm> _recientes = [];
  List<DireccionOsm> _lugares = [];
  String? _aviso;
  bool _buscando = false;

  @override
  void initState() {
    super.initState();
    _foco.addListener(_alCambiarFoco);
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _foco.dispose();
    _texto.dispose();
    super.dispose();
  }

  // El historial se lee aparte para que las sugerencias no esperen al almacén cifrado.
  Future<void> _leerHistorial() async {
    final historial = await context.read<LugaresRecientes>().leer();
    if (!mounted) return;
    _historial = historial;
    if (_foco.hasFocus) {
      setState(_filtrarRecientes);
      _mostrar();
    }
  }

  void _filtrarRecientes() {
    final texto = _texto.text.trim();
    _recientes = [
      for (final lugar in _historial)
        if (_sinTildes(lugar.titulo).startsWith(_sinTildes(texto))) lugar,
    ].take(texto.isEmpty ? 5 : _maximoRecientes).toList();
  }

  void _alCambiarFoco() {
    if (_foco.hasFocus) {
      _leerHistorial();
      _alEscribir();
    } else {
      _cerrar();
    }
  }

  void _cerrar() {
    _reloj?.cancel();
    _consulta++;
    if (_lista.isShowing) _lista.hide();
    if (mounted) setState(() => _buscando = false);
  }

  void _alEscribir() {
    _reloj?.cancel();
    final consulta = ++_consulta;
    final texto = _texto.text.trim();
    final geocodificador = context.read<GeocodificadorOsm>();
    setState(() {
      _aviso = null;
      _filtrarRecientes();
      // Mientras llega la nueva respuesta quedan las que todavía coinciden: no parpadea.
      _lugares = [
        if (texto.isNotEmpty)
          for (final lugar in _lugares)
            if (_sinTildes(lugar.titulo).contains(_sinTildes(texto))) lugar,
      ];
    });
    _mostrar();
    if (texto.isEmpty) return;
    _reloj = Timer(_pausa, () async {
      final lugares = await geocodificador.sugerir(texto);
      if (!mounted || consulta != _consulta) return;
      setState(() => _lugares = lugares);
      _mostrar();
    });
  }

  /// Al pulsar Buscar o Enter se consulta la dirección completa.
  Future<void> _buscar() async {
    if (_buscando) return;
    _reloj?.cancel();
    final texto = _texto.text.trim();
    if (texto.length < 3) {
      setState(() => _aviso = 'Escribe al menos 3 caracteres.');
      return;
    }
    final consulta = ++_consulta;
    setState(() {
      _buscando = true;
      _aviso = null;
    });
    try {
      final lugares = await context.read<GeocodificadorOsm>().buscar(texto);
      if (!mounted || consulta != _consulta) return;
      setState(() {
        _recientes = [];
        _lugares = lugares;
        if (lugares.isEmpty) _aviso = 'No encontramos esa dirección.';
      });
      _mostrar();
    } on FixaError catch (error) {
      if (mounted && consulta == _consulta) {
        setState(() => _aviso = error.mensaje);
      }
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  void _mostrar() {
    final hay = _opciones.isNotEmpty;
    if (hay && _foco.hasFocus) {
      _lista.show();
    } else if (!hay && _lista.isShowing) {
      _lista.hide();
    }
  }

  List<(DireccionOsm, bool)> get _opciones {
    final vistos = <String>{};
    return [
      for (final lugar in _recientes) (lugar, true),
      for (final lugar in _lugares) (lugar, false),
    ]
        .where((o) => vistos.add('${o.$1.titulo}|${o.$1.detalle}'))
        .take(_maximoVisible)
        .toList();
  }

  void _elegir(DireccionOsm lugar) {
    _texto.text = lugar.titulo;
    _foco.unfocus();
    _cerrar();
    context.read<LugaresRecientes>().agregar(lugar);
    widget.alElegir(lugar);
  }

  void _borrar() {
    _texto.clear();
    _lugares = [];
    _foco.requestFocus();
    _alEscribir();
  }

  @override
  Widget build(BuildContext context) => TapRegion(
        groupId: this,
        onTapOutside: (_) => _foco.unfocus(),
        child: OverlayPortal(
          controller: _lista,
          overlayChildBuilder: _construirLista,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CompositedTransformTarget(
                link: _ancla,
                child: TextField(
                  key: _campo,
                  controller: _texto,
                  focusNode: _foco,
                  textInputAction: TextInputAction.search,
                  // No cierra el teclado solo: la lista depende del foco.
                  onEditingComplete: () {},
                  onSubmitted: (_) => _buscar(),
                  onChanged: (_) => _alEscribir(),
                  decoration: InputDecoration(
                    hintText: widget.etiqueta,
                    prefixIcon: IconButton(
                      tooltip: 'Buscar',
                      onPressed: _buscando ? null : _buscar,
                      icon: const Icon(Icons.search),
                    ),
                    suffixIcon: ListenableBuilder(
                      listenable: _texto,
                      builder: (_, __) => _texto.text.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              tooltip: 'Borrar',
                              onPressed: _borrar,
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
              ),
              if (_buscando) const LinearProgressIndicator(),
              if (_aviso case final aviso?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child:
                      Text(aviso, style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          ),
        ),
      );

  Widget _construirLista(BuildContext contexto) {
    final caja = _campo.currentContext?.findRenderObject() as RenderBox?;
    if (caja == null || !caja.hasSize) return const SizedBox.shrink();
    final pantalla = MediaQuery.of(contexto);
    final abajo = caja.localToGlobal(Offset(0, caja.size.height)).dy + 6;
    // La lista termina antes del teclado; si no entra completa, se desplaza.
    final alto = (pantalla.size.height - pantalla.viewInsets.bottom - abajo - 8)
        .clamp(120.0, 420.0);
    return Positioned(
      width: caja.size.width,
      child: CompositedTransformFollower(
        link: _ancla,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomLeft,
        offset: const Offset(0, 6),
        child: TapRegion(
          groupId: this,
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: alto),
              child: Material(
                color: FixaColores.blanco,
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  children: [
                    for (final (lugar, reciente) in _opciones)
                      _Sugerencia(
                        lugar: lugar,
                        reciente: reciente,
                        escrito: _texto.text.trim(),
                        colorLugar: widget.colorLugar,
                        onTap: () => _elegir(lugar),
                      ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 4, 8, 6),
                      child: Text('© OpenStreetMap',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11, color: FixaColores.tinta2)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una línea, como en un buscador de mapas: el lugar con lo escrito en negrita y su detalle.
class _Sugerencia extends StatelessWidget {
  const _Sugerencia(
      {required this.lugar,
      required this.reciente,
      required this.escrito,
      required this.colorLugar,
      required this.onTap});

  final DireccionOsm lugar;
  final bool reciente;
  final String escrito;
  final Color? colorLugar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titulo = lugar.titulo;
    final buscado = _sinTildes(escrito);
    final inicio = buscado.isEmpty ? -1 : _sinTildes(titulo).indexOf(buscado);
    final fin = inicio + buscado.length;
    const negrita = TextStyle(fontWeight: FontWeight.w800);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(reciente ? Icons.schedule : Icons.place_outlined,
                size: 22,
                color: reciente
                    ? FixaColores.tinta2
                    : colorLugar ?? FixaColores.hojaOscura),
            const SizedBox(width: 14),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style:
                      const TextStyle(fontSize: 15, color: FixaColores.tinta),
                  children: [
                    if (inicio < 0)
                      TextSpan(text: titulo)
                    else ...[
                      TextSpan(text: titulo.substring(0, inicio)),
                      TextSpan(
                          text: titulo.substring(inicio, fin), style: negrita),
                      TextSpan(text: titulo.substring(fin)),
                    ],
                    if (lugar.detalle.isNotEmpty)
                      TextSpan(
                          text: '  ${lugar.detalle}',
                          style: const TextStyle(
                              fontSize: 13.5, color: FixaColores.tinta2)),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Minúsculas y sin tildes, letra por letra: conserva el largo para resaltar lo escrito.
String _sinTildes(String texto) {
  const con = 'áéíóúüñ', sin = 'aeiouun';
  return texto.toLowerCase().split('').map((letra) {
    final i = con.indexOf(letra);
    return i < 0 ? letra : sin[i];
  }).join();
}
