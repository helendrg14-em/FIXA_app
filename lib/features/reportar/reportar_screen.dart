import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/tema.dart';
import '../../data/borrador_reporte.dart';
import '../../data/mis_reportes.dart';
import '../../data/modelos.dart';
import '../../data/notificaciones_fcm.dart';
import '../../data/repositorio.dart';
import '../../ui/comunes.dart';
import 'alerta_cercano.dart';
import 'paso_categoria.dart';
import 'paso_foto_lugar.dart';

class ReportarScreen extends StatefulWidget {
  const ReportarScreen({super.key});

  @override
  State<ReportarScreen> createState() => _ReportarScreenState();
}

String _nuevaClaveIdempotencia() {
  final azar = Random.secure();
  return List.generate(32, (_) => azar.nextInt(16).toRadixString(16)).join();
}

class _ReportarScreenState extends State<ReportarScreen> {
  var _reporte = NuevoReporte(claveIdempotencia: _nuevaClaveIdempotencia());
  final _formulario = GlobalKey<FormState>();
  final _notificaciones = NotificacionesFcm();
  late final AlmacenBorrador _borrador = context.read<AlmacenBorrador>();
  late final AppLifecycleListener _ciclo;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _aviso;
  int _paso = 1;
  bool _enviando = false;
  bool _guardarEnCelular = true;
  bool _leyendoBorrador = true;
  bool _enviado = false;

  Repositorio get _repo => context.read<MisReportes>().repositorio;

  @override
  void initState() {
    super.initState();
    // Al salir de la app (o al abrir la cámara) se guarda lo avanzado, por si Android la cierra.
    _ciclo = AppLifecycleListener(onHide: _guardarBorrador);
    _recuperarBorrador();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    // El aviso del borrador es de esta pantalla: no debe seguir en Inicio.
    _aviso?.close();
    // Salir de «Reportar» o enviar descarta el borrador. Si Android cierra la app, esto no
    // se ejecuta y el borrador queda para la próxima vez.
    _borrador.borrar();
    super.dispose();
  }

  Future<void> _recuperarBorrador() async {
    final borrador = await _borrador.leer();
    if (!mounted) return;
    final vigente = borrador != null && borrador.vigente(DateTime.now());
    setState(() {
      _leyendoBorrador = false;
      if (vigente) {
        _reporte = borrador.reporte;
        _paso = borrador.paso;
        _guardarEnCelular = borrador.guardarEnCelular;
      }
    });
    if (!vigente) {
      if (borrador != null) _borrador.borrar();
      return;
    }
    final aviso = ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Seguimos con tu reporte sin terminar.'),
      duration: const Duration(seconds: 6),
      action:
          SnackBarAction(label: 'Empezar de nuevo', onPressed: _empezarDeNuevo),
    ));
    _aviso = aviso;
    aviso.closed.then((_) {
      if (identical(_aviso, aviso)) _aviso = null;
    });
  }

  void _empezarDeNuevo() {
    if (!mounted || _enviando) return;
    _borrador.borrar();
    setState(() {
      _reporte = NuevoReporte(claveIdempotencia: _nuevaClaveIdempotencia());
      _paso = 1;
      _guardarEnCelular = true;
    });
  }

  void _guardarBorrador() {
    // Sin categoría todavía no hay nada que valga la pena recuperar.
    if (_leyendoBorrador || _enviado || _reporte.categoria == null) return;
    _borrador.guardar(Borrador(
      reporte: _reporte,
      paso: _paso,
      guardarEnCelular: _guardarEnCelular,
      guardadoEl: DateTime.now(),
    ));
  }

  void _atras() {
    if (_enviando) return;
    if (_paso > 1) {
      setState(() => _paso--);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/mapa');
    }
  }

  Future<void> _continuarDesdeLugar() async {
    setState(() => _enviando = true);
    List<CasoCercano> cercanos = [];
    try {
      cercanos = await _repo.cercanos(
          _reporte.categoria!, _reporte.latitud!, _reporte.longitud!);
    } on FixaError {
      // La consulta de cercanos es opcional cuando no responde el servicio.
    }
    if (!mounted) return;
    final cercano = cercanos.firstOrNull;
    final apoyar = cercano == null
        ? false
        : await mostrarAlertaCercano(
            context,
            cercano,
            _reporte.fichaCategoria!,
            direccion: _reporte.direccion?.titulo ?? _reporte.lugarVisible,
            fotoFallback: _reporte.foto,
          );
    if (!mounted) return;
    setState(() => _enviando = false);
    if (apoyar == true) {
      await _enviar(() => _repo.apoyar(cercano!.casoId, _reporte));
    } else if (apoyar == false) {
      setState(() => _paso = 3);
    }
  }

  Future<void> _enviar(Future<ReporteCreado> Function() pedido) async {
    if (_enviando) return;
    FocusScope.of(context).unfocus();
    setState(() => _enviando = true);
    final mis = context.read<MisReportes>();
    try {
      _reporte.tokenDispositivo = await _notificaciones.solicitarToken();
      if (!mounted) return;
      var creado = await pedido();
      var guardado = false;
      if (_guardarEnCelular) {
        try {
          await mis.guardar(creado.credenciales);
          guardado = true;
        } on Exception {
          // El servidor ya entregó la clave. El comprobante debe seguir disponible.
        }
      }
      final unidad = creado.unidad.isNotEmpty
          ? creado.unidad
          : _reporte.fichaCategoria!.unidadVisible;
      creado = ReporteCreado(
          credenciales: creado.credenciales,
          unidad: unidad,
          esApoyo: creado.esApoyo);
      _enviado = true;
      _borrador.borrar();
      if (mounted) {
        context.pushReplacement('/enviado', extra: (creado, guardado));
      }
    } on FixaError catch (error) {
      if (mounted) mostrarMensaje(context, error.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (contenido, accion, habilitado) = switch (_paso) {
      1 => (
          PasoCategoria(reporte: _reporte, alCambiar: () => setState(() {})),
          () => setState(() => _paso = 2),
          _reporte.categoria != null,
        ),
      2 => (
          PasoFotoLugar(
              reporte: _reporte,
              alCambiar: () => setState(() {}),
              bloqueado: _enviando),
          _continuarDesdeLugar,
          _reporte.foto != null &&
              _reporte.latitud != null &&
              _reporte.longitud != null,
        ),
      _ => (
          _PasoDetalle(
            formulario: _formulario,
            reporte: _reporte,
            guardar: _guardarEnCelular,
            bloqueado: _enviando,
            alCambiarGuardar: (valor) =>
                setState(() => _guardarEnCelular = valor),
            alCambiar: () => setState(() {}),
          ),
          () {
            if (_formulario.currentState!.validate()) {
              _enviar(() => _repo.reportar(_reporte));
            }
          },
          _reporte.descripcion.trim().isNotEmpty,
        ),
    };

    return PopScope(
      canPop: _paso == 1 && !_enviando,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _atras();
      },
      child: Scaffold(
        appBar: EncabezadoPaso(paso: _paso, onAtras: _atras),
        body: _leyendoBorrador
            ? const Center(child: CircularProgressIndicator())
            // La llave cambia también al empezar de nuevo, para que cada paso arranque limpio.
            : KeyedSubtree(
                key: ValueKey((_paso, _reporte.claveIdempotencia)),
                child: contenido),
        bottomNavigationBar: BarraAccion(
          child: BotonPrincipal(
            texto: _paso == 3 ? 'Enviar reporte' : 'Continuar',
            icono: _paso == 3 ? Icons.send_outlined : Icons.arrow_forward,
            cargando: _enviando,
            onPressed: habilitado && !_leyendoBorrador ? accion : null,
          ),
        ),
      ),
    );
  }
}

class _PasoDetalle extends StatelessWidget {
  const _PasoDetalle({
    required this.formulario,
    required this.reporte,
    required this.guardar,
    required this.bloqueado,
    required this.alCambiarGuardar,
    required this.alCambiar,
  });

  final GlobalKey<FormState> formulario;
  final NuevoReporte reporte;
  final bool guardar;
  final bool bloqueado;
  final ValueChanged<bool> alCambiarGuardar;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    final categoria = reporte.fichaCategoria!;
    final direccionTexto = [
      reporte.direccion?.titulo,
      reporte.direccion?.detalle,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    final ubicacionVisible = direccionTexto.isNotEmpty
        ? direccionTexto
        : (reporte.lugarVisible != 'Sin ubicación'
            ? reporte.lugarVisible
            : 'Av. Cañoto · Distrito 11');

    return Form(
      key: formulario,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Text('Un último detalle', style: tituloFixa(23)),
          const SizedBox(height: 16),
          Text('Descripción obligatoria', style: tituloFixa(15)),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: reporte.descripcion,
            minLines: 4,
            maxLines: 6,
            maxLength: 1000,
            readOnly: bloqueado,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText:
                  'Bache profundo en el carril derecho. Los vehículos deben desviarse para pasar.',
              counterText: '',
            ),
            validator: (valor) => valor == null || valor.trim().isEmpty
                ? 'Describe el problema para continuar.'
                : null,
            onChanged: (valor) {
              reporte.descripcion = valor;
              alCambiar();
            },
          ),
          const SizedBox(height: 7),
          const Text('Describe qué ocurre y cómo afecta el paso.',
              style: TextStyle(fontSize: 13, color: FixaColores.tinta2)),
          const SizedBox(height: 16),
          TarjetaFixa(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(iconoDe(categoria.codigo),
                      color: FixaColores.hojaOscura, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child:
                        Text(categoria.codigo.etiqueta, style: tituloFixa(16)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(
                  ubicacionVisible,
                  style:
                      const TextStyle(fontSize: 13, color: FixaColores.tinta2),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.near_me_outlined,
                        size: 18, color: FixaColores.hojaOscura),
                    const SizedBox(width: 6),
                    Text(
                      'Unidad: ${categoria.unidadVisible}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: FixaColores.hojaOscura,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ExpansionTile(
            initiallyExpanded:
                (reporte.correo?.isNotEmpty ?? false) || !guardar,
            tilePadding: EdgeInsets.zero,
            title: const Text('Opciones de seguimiento'),
            children: [
              TextFormField(
                initialValue: reporte.correo,
                readOnly: bloqueado,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Correo para avisos (opcional)',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (valor) {
                  final correo = valor?.trim() ?? '';
                  if (correo.isEmpty) return null;
                  return correo.length <= 120 &&
                          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(correo)
                      ? null
                      : 'Revisa el correo.';
                },
                onChanged: (valor) => reporte.correo = valor,
              ),
              SwitchListTile(
                value: guardar,
                onChanged: bloqueado ? null : alCambiarGuardar,
                contentPadding: EdgeInsets.zero,
                title: const Text('Guardar en este celular'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
