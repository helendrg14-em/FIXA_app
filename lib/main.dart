import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/config.dart';
import 'core/router.dart';
import 'core/tema.dart';
import 'data/almacen_local.dart';
import 'data/api_repositorio.dart';
import 'data/borrador_reporte.dart';
import 'data/geocodificador_osm.dart';
import 'data/lugares_recientes.dart';
import 'data/mis_reportes.dart';
import 'data/mock_repositorio.dart';
import 'data/repositorio.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(FixaColores.sistema);

  final Repositorio repositorio =
      AppConfig.usarMock ? MockRepositorio() : ApiRepositorio();
  if (repositorio is ApiRepositorio) repositorio.despertar();

  runApp(ChangeNotifierProvider(
    create: (_) => MisReportes(repositorio, AlmacenLocal()),
    child: FixaApp(router: crearRouter()),
  ));
}

class FixaApp extends StatelessWidget {
  FixaApp({super.key, required this.router, AlmacenBorrador? borrador})
      : borrador = borrador ?? AlmacenBorrador();
  final GoRouter router;
  final AlmacenBorrador borrador;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
        providers: [
          Provider(create: (_) => GeocodificadorOsm()),
          Provider(create: (_) => LugaresRecientes()),
          Provider.value(value: borrador),
        ],
        child: MaterialApp.router(
          title: 'FIXA',
          debugShowCheckedModeBanner: false,
          // Si Android cierra la app en segundo plano, al volver abre la misma pantalla.
          restorationScopeId: 'fixa',
          routerConfig: router,
          theme: crearTema(),
        ));
  }
}
