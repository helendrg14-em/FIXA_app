import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../data/modelos.dart';

/// Ícono de cada categoría, el mismo en el mapa, el formulario y el historial. El bache es una
/// calle con un hundimiento, dibujada a mano porque Material no trae ese ícono.
class IconoCategoria extends StatelessWidget {
  const IconoCategoria(this.categoria,
      {super.key, this.size = 24, this.color = FixaColores.hojaOscura});
  final CodigoCategoria? categoria;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => switch (categoria) {
        CodigoCategoria.bache =>
          CustomPaint(size: Size.square(size), painter: _CalleConBache(color)),
        CodigoCategoria.alumbrado =>
          Icon(Icons.lightbulb_outline, size: size, color: color),
        CodigoCategoria.residuos =>
          Icon(Icons.delete_outline, size: size, color: color),
        null => Icon(Icons.place_outlined, size: size, color: color),
      };
}

class _CalleConBache extends CustomPainter {
  const _CalleConBache(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Se dibuja en una caja de 24 x 24 y se escala.
    canvas.scale(size.width / 24);
    canvas.drawPath(
      ui.Path()
        ..moveTo(2, 18.5)
        ..lineTo(5, 9.8)
        ..cubicTo(5.5, 8.3, 6.2, 7.8, 7, 7.8)
        ..cubicTo(7.8, 7.8, 8.2, 8.3, 8.5, 9.2)
        ..cubicTo(9, 11.4, 10.2, 12.8, 12, 12.8)
        ..cubicTo(13.8, 12.8, 15, 11.4, 15.5, 9.2)
        ..cubicTo(15.8, 8.3, 16.2, 7.8, 17, 7.8)
        ..cubicTo(17.8, 7.8, 18.5, 8.3, 19, 9.8)
        ..lineTo(22, 18.5)
        ..close(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CalleConBache anterior) => anterior.color != color;
}
