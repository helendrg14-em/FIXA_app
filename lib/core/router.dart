import 'dart:convert';

import 'package:go_router/go_router.dart';

import '../data/modelos.dart';
import '../features/inicio/inicio_screen.dart';
import '../features/mapa/mapa_screen.dart';
import '../features/reportar/reportar_screen.dart';
import '../features/seguimiento/detalle_screen.dart';
import '../features/seguimiento/enviado_screen.dart';
import '../features/seguimiento/mis_reportes_screen.dart';
import '../features/seguimiento/seguir_screen.dart';
import '../ui/navegacion_fixa.dart';

GoRouter crearRouter() => GoRouter(
      initialLocation: '/',
      // Guarda la pila de pantallas para devolverla si Android cerró la app.
      restorationScopeId: 'navegacion',
      extraCodec: const _CodecExtra(),
      routes: [
        ShellRoute(
          restorationScopeId: 'pestanas',
          builder: (_, estado, child) =>
              NavegacionFixa(ruta: estado.uri.path, child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (_, __) => const InicioScreen(),
            ),
            GoRoute(
              path: '/mapa',
              builder: (_, __) => const MapaScreen(),
            ),
            GoRoute(
              path: '/seguir',
              builder: (_, __) => const SeguirScreen(),
            ),
            GoRoute(
              path: '/mis-reportes',
              builder: (_, __) => const MisReportesScreen(),
            ),
          ],
        ),
        GoRoute(path: '/reportar', builder: (_, __) => const ReportarScreen()),
        GoRoute(
          path: '/enviado',
          redirect: (_, estado) =>
              estado.extra is (ReporteCreado, bool) ? null : '/',
          builder: (_, estado) {
            final (creado, guardado) = estado.extra! as (ReporteCreado, bool);
            return EnviadoScreen(creado: creado, guardado: guardado);
          },
        ),
        GoRoute(
          path: '/reporte/:codigo',
          builder: (_, estado) => DetalleScreen(
              codigo: estado.pathParameters['codigo']!,
              acceso: estado.extra is Credenciales
                  ? estado.extra as Credenciales
                  : null),
        ),
      ],
    );

/// Los datos que viajan entre pantallas también se guardan al restaurar. Sin esto, el
/// comprobante (código y clave) se perdería si Android cierra la app justo después de enviar.
class _CodecExtra extends Codec<Object?, Object?> {
  const _CodecExtra();

  @override
  Converter<Object?, Object?> get encoder => const _CodificarExtra();

  @override
  Converter<Object?, Object?> get decoder => const _DecodificarExtra();
}

class _CodificarExtra extends Converter<Object?, Object?> {
  const _CodificarExtra();

  @override
  Object? convert(Object? input) => switch (input) {
        Credenciales c => {'tipo': 'credenciales', 'datos': c.aJson()},
        (ReporteCreado creado, bool guardado) => {
            'tipo': 'enviado',
            'credenciales': creado.credenciales.aJson(),
            'unidad': creado.unidad,
            'esApoyo': creado.esApoyo,
            'guardado': guardado,
          },
        _ => null,
      };
}

class _DecodificarExtra extends Converter<Object?, Object?> {
  const _DecodificarExtra();

  @override
  Object? convert(Object? input) {
    if (input is! Map) return null;
    final json = Map<String, dynamic>.from(input);
    Credenciales credenciales(Object? datos) =>
        Credenciales.desdeJson(Map<String, dynamic>.from(datos as Map));
    return switch (json['tipo']) {
      'credenciales' => credenciales(json['datos']),
      'enviado' => (
          ReporteCreado(
            credenciales: credenciales(json['credenciales']),
            unidad: json['unidad'] as String? ?? '',
            esApoyo: json['esApoyo'] as bool? ?? false,
          ),
          json['guardado'] as bool? ?? false,
        ),
      _ => null,
    };
  }
}
