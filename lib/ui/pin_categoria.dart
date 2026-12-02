import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/modelos.dart';
import 'icono_categoria.dart';

/// Color de cada categoría en los mapas: el mismo del panel web.
Color colorCategoria(CodigoCategoria? categoria) => switch (categoria) {
      CodigoCategoria.bache => const Color(0xFFD0600B),
      CodigoCategoria.alumbrado => const Color(0xFFC99A06),
      CodigoCategoria.residuos => const Color(0xFF1F7D47),
      null => const Color(0xFF677A64),
    };

/// Pin en forma de gota con el color y el ícono de la categoría. La punta queda abajo, al centro.
class PinCategoria extends StatelessWidget {
  const PinCategoria(this.categoria, {super.key, this.size = Size.zero});
  final CodigoCategoria? categoria;
  final Size size;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, limites) {
          final caja = size == Size.zero ? limites.biggest : size;
          final escala = caja.height / _PinGota.altoCaja;
          final icono = 14 * escala;
          return CustomPaint(
            size: caja,
            painter: _PinGota(colorCategoria(categoria)),
            child: SizedBox.fromSize(
              size: caja,
              // El ícono va centrado en la parte redonda de la gota.
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: 12.9 * escala - icono / 2),
                  child: IconoCategoria(categoria,
                      size: icono, color: Colors.white),
                ),
              ),
            ),
          );
        },
      );
}

class _PinGota extends CustomPainter {
  const _PinGota(this.color);
  final Color color;
  static const altoCaja = 34.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Se dibuja en una caja de 24 x 32 y se escala al tamaño del marcador.
    final escala = size.height / altoCaja;
    canvas
      ..translate((size.width - 24 * escala) / 2, escala)
      ..scale(escala);
    final gota = ui.Path()
      ..moveTo(12, 32)
      ..cubicTo(12, 32, 0, 20.8, 0, 11.9)
      ..cubicTo(0, 5.3, 5.4, 0, 12, 0)
      ..cubicTo(18.6, 0, 24, 5.3, 24, 11.9)
      ..cubicTo(24, 20.8, 12, 32, 12, 32)
      ..close();
    canvas
      ..drawShadow(gota, Colors.black, 2, false)
      ..drawPath(gota, Paint()..color = color)
      ..drawPath(
          gota,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_PinGota anterior) => anterior.color != color;
}
