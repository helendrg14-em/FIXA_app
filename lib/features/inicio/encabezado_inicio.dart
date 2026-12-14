import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/tema.dart';
import '../../ui/comunes.dart';

/// Encabezado de Inicio: un bloque petróleo con la marca y una maqueta de calle con los tres
/// problemas que se reportan (bache, alumbrado y residuos), apoyada sobre la hoja clara.
class EncabezadoInicio extends StatelessWidget {
  const EncabezadoInicio({super.key});

  /// Alto de la hoja clara que queda detrás de la maqueta.
  static const _hoja = 96.0;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          const Positioned.fill(
              child: ColoredBox(color: FixaColores.hojaOscura)),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _hoja,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: FixaColores.papel,
                borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: Column(children: [
                    MarcaFixa(sobreOscuro: true),
                    SizedBox(height: 4),
                    _MaquetaCalle(),
                  ]),
                ),
              ),
            ),
          ),
        ],
      );
}

/// La maqueta en dos capas: la calle y la luz del poste, que se enciende al abrir la app.
class _MaquetaCalle extends StatefulWidget {
  const _MaquetaCalle();

  @override
  State<_MaquetaCalle> createState() => _MaquetaCalleState();
}

class _MaquetaCalleState extends State<_MaquetaCalle>
    with SingleTickerProviderStateMixin {
  // Solo la primera vez: al volver a Inicio el foco ya está encendido.
  static bool _encendido = false;

  late final _control = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));

  // Apagado un momento, dos parpadeos y queda prendido.
  late final _luz = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0), weight: 45),
    TweenSequenceItem(tween: ConstantTween(0.8), weight: 6),
    TweenSequenceItem(tween: ConstantTween(0.1), weight: 10),
    TweenSequenceItem(tween: ConstantTween(0.6), weight: 5),
    TweenSequenceItem(tween: ConstantTween(0.1), weight: 9),
    TweenSequenceItem(
        tween: Tween(begin: 0.1, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 25),
  ]).animate(_control);
  bool _preparado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_preparado) return;
    _preparado = true;
    if (_encendido || MediaQuery.disableAnimationsOf(context)) {
      _control.value = 1;
    } else {
      _control.forward();
    }
    _encendido = true;
  }

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label:
            'Maqueta de una calle con un bache, un poste de luz y basura acumulada',
        child: ConstrainedBox(
          // En celulares bajos se achica para que el botón de reportar se vea sin desplazar.
          constraints: BoxConstraints(
              maxWidth:
                  math.min(330, MediaQuery.sizeOf(context).height * 0.36)),
          child: AspectRatio(
            aspectRatio: 330 / 336,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/maqueta_calle.png',
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true),
              FadeTransition(
                opacity: _luz,
                child: Image.asset('assets/maqueta_luz.png',
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true),
              ),
            ]),
          ),
        ),
      );
}
