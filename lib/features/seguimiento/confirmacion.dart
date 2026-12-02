import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/tema.dart';

/// Pantalla que confirma el envío: la tarjeta aparece y el check se dibuja, como al terminar un
/// pago. Avisa con [alTerminar] a los 2 segundos, o antes si el vecino la toca.
class Confirmacion extends StatefulWidget {
  const Confirmacion(
      {super.key, required this.texto, required this.alTerminar});
  final String texto;
  final VoidCallback alTerminar;

  @override
  State<Confirmacion> createState() => _ConfirmacionState();
}

class _ConfirmacionState extends State<Confirmacion>
    with SingleTickerProviderStateMixin {
  late final _tiempo = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2000));
  late final _tarjeta = CurvedAnimation(
      parent: _tiempo, curve: const Interval(0, 0.18, curve: Curves.easeOut));
  late final _check = CurvedAnimation(
      parent: _tiempo,
      curve: const Interval(0.18, 0.42, curve: Curves.easeInOut));
  bool _termino = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _tiempo.forward().whenComplete(_terminar);
  }

  @override
  void dispose() {
    _tarjeta.dispose();
    _check.dispose();
    _tiempo.dispose();
    super.dispose();
  }

  void _terminar() {
    if (_termino || !mounted) return;
    _termino = true;
    widget.alTerminar();
  }

  @override
  Widget build(BuildContext context) {
    // Con las animaciones desactivadas en el celular se muestra todo ya dibujado.
    final quieto = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light),
      child: GestureDetector(
        onTap: _terminar,
        behavior: HitTestBehavior.opaque,
        child: Material(
          color: FixaColores.hojaOscura,
          child: CustomPaint(
            painter: const _Fondo(),
            child: Center(
              child: AnimatedBuilder(
                animation: _tiempo,
                builder: (_, __) {
                  final entrada = quieto ? 1.0 : _tarjeta.value;
                  return Opacity(
                    opacity: entrada,
                    child: Transform.scale(
                      scale: 0.92 + 0.08 * entrada,
                      child: _Tarjeta(
                          texto: widget.texto,
                          avance: quieto ? 1 : _check.value),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.texto, required this.avance});
  final String texto;
  final double avance;

  @override
  Widget build(BuildContext context) => Container(
        width: 280,
        constraints: const BoxConstraints(minHeight: 400),
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        decoration: BoxDecoration(
          color: FixaColores.blanco,
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [
            BoxShadow(
                color: Color(0x38000000), blurRadius: 28, offset: Offset(0, 12))
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(texto,
                  textAlign: TextAlign.center,
                  style: tituloFixa(34).copyWith(height: 1.18)),
            ),
            const SizedBox(height: 36),
            CustomPaint(size: const Size(120, 96), painter: _Check(avance)),
          ],
        ),
      );
}

/// Check que se va dibujando de izquierda a derecha.
class _Check extends CustomPainter {
  const _Check(this.avance);
  final double avance;

  @override
  void paint(Canvas canvas, Size size) {
    if (avance <= 0) return;
    final trazo = Path()
      ..moveTo(12, 50)
      ..lineTo(44, 82)
      ..lineTo(108, 14);
    final medida = trazo.computeMetrics().first;
    canvas.drawPath(
      medida.extractPath(0, medida.length * avance),
      Paint()
        ..color = FixaColores.hojaOscura
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Check anterior) => anterior.avance != avance;
}

/// Planos verdes en las esquinas, dibujados sobre una pantalla de 360 x 800.
class _Fondo extends CustomPainter {
  const _Fondo();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 360, size.height / 800);
    void plano(Color color, List<Offset> puntos) => canvas.drawPath(
        Path()..addPolygon(puntos, true), Paint()..color = color);
    plano(FixaColores.hojaViva,
        const [Offset(360, 0), Offset(360, 260), Offset(120, 0)]);
    plano(FixaColores.bosque,
        const [Offset(0, 520), Offset(0, 800), Offset(250, 800)]);
    plano(FixaColores.bosque2,
        const [Offset(360, 600), Offset(360, 800), Offset(180, 800)]);
  }

  @override
  bool shouldRepaint(_Fondo anterior) => false;
}
