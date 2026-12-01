import 'package:flutter/material.dart';

import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../ui/comunes.dart';

Future<bool?> mostrarAlertaCercano(
  BuildContext context,
  CasoCercano caso,
  Categoria categoria,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: FixaColores.blanco,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (contexto) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Text(
                  'Reporte cercano',
                  style: TextStyle(
                    color: FixaColores.hojaOscura,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(contexto),
                  icon: const Icon(Icons.close, color: FixaColores.tinta2),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('¿Es el mismo problema?', style: tituloFixa(22)),
            const SizedBox(height: 6),
            Text(
              'Ya hay un reporte abierto ${caso.distanciaMetros > 0 ? 'a ${caso.distanciaMetros} m' : 'en este lugar'}. Puedes apoyarlo para evitar duplicarlo.',
              style: const TextStyle(color: FixaColores.tinta2, fontSize: 14),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(iconoDe(categoria.codigo),
                    size: 28, color: FixaColores.hojaOscura),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(categoria.codigo.etiqueta, style: tituloFixa(17)),
                      const SizedBox(height: 4),
                      Text(
                        [caso.tipo, categoria.unidadVisible]
                            .where((texto) => texto.isNotEmpty)
                            .join(' · '),
                        style: const TextStyle(
                            color: FixaColores.tinta2, fontSize: 13),
                      ),
                      if (caso.desde case final desde?) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Reportado el ${fechaCorta(desde)}',
                          style: const TextStyle(
                              color: FixaColores.tinta2, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (caso.estado.isNotEmpty) EstadoFixa(EstadoCaso(caso.estado)),
              ],
            ),
            const SizedBox(height: 18),
            BotonPrincipal(
              texto: 'Sí, apoyar reporte',
              icono: Icons.add,
              onPressed: () => Navigator.pop(contexto, true),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(contexto, false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: FixaColores.hojaOscura,
                  side: const BorderSide(color: FixaColores.linea),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'No, crear otro reporte',
                  style: TextStyle(
                    color: FixaColores.hojaOscura,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
