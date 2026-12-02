import 'package:flutter/material.dart';

import '../core/tema.dart';

/// Foto pública de un reporte. Sin foto o sin conexión deja un ícono en su lugar.
class FotoReporte extends StatelessWidget {
  const FotoReporte(
      {super.key, required this.url, this.semantica = 'Foto del problema'});
  final String? url;
  final String semantica;

  @override
  Widget build(BuildContext context) {
    const vacio = ColoredBox(
      color: FixaColores.papel,
      child:
          Center(child: Icon(Icons.image_outlined, color: FixaColores.tinta2)),
    );
    return url == null
        ? vacio
        : Image.network(
            url!,
            fit: BoxFit.cover,
            semanticLabel: semantica,
            loadingBuilder: (_, imagen, progreso) =>
                progreso == null ? imagen : vacio,
            errorBuilder: (_, __, ___) => vacio,
          );
  }
}
