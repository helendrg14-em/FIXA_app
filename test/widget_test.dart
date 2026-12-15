import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fixa/core/router.dart';

import 'package:fixa/data/almacen_local.dart';
import 'package:fixa/data/api_repositorio.dart';
import 'package:fixa/data/borrador_reporte.dart';
import 'package:fixa/data/direccion_osm.dart';
import 'package:fixa/data/geocodificador_osm.dart';
import 'package:fixa/data/lugares_recientes.dart';
import 'package:fixa/data/mis_reportes.dart';
import 'package:fixa/data/mock_repositorio.dart';
import 'package:fixa/data/modelos.dart';
import 'package:fixa/features/reportar/alerta_cercano.dart';
import 'package:fixa/features/seguimiento/confirmacion.dart';
import 'package:fixa/main.dart';
import 'package:fixa/ui/buscar_direccion.dart';
import 'package:fixa/ui/foto_reporte.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

Future<MisReportes> _abrirApp(WidgetTester tester,
    [List<Credenciales> guardados = const [], Borrador? borrador]) async {
  final mis = MisReportes(MockRepositorio(), AlmacenEnMemoria(guardados));
  await tester.pumpWidget(ChangeNotifierProvider.value(
      value: mis,
      child: FixaApp(
          router: crearRouter(),
          borrador: AlmacenBorradorEnMemoria(borrador))));
  await tester.pumpAndSettle();
  return mis;
}

/// Toca una tarjeta de Inicio. La pantalla de prueba es baja y la barra inferior tapa las
/// últimas tarjetas, así que primero se desplaza hasta dejarla a la vista.
Future<void> _tocarEnInicio(WidgetTester tester, Finder tarjeta) async {
  // La lista de Inicio construye solo lo visible: se desplaza hasta que la tarjeta exista.
  await tester.scrollUntilVisible(tarjeta, 120,
      scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  await tester.tap(tarjeta);
}

/// Historial del buscador sin almacén cifrado, para las pruebas.
class _RecientesEnMemoria extends LugaresRecientes {
  List<DireccionOsm> lugares = [];

  @override
  Future<List<DireccionOsm>> leer() async => lugares;

  @override
  Future<void> agregar(DireccionOsm lugar) async => lugares = [lugar];
}

void main() {
  group('Etapas del reporte', () {
    test('cada estado de la API cae en una de las 4 etapas del portal', () {
      expect(const EstadoCaso('Recibida').etapa, Etapa.recibido);
      expect(const EstadoCaso('Asignada').etapa, Etapa.enRevision);
      expect(const EstadoCaso('En atención').etapa, Etapa.programado);
      expect(
          const EstadoCaso('Pendiente de validación').etapa, Etapa.programado);
      expect(const EstadoCaso('Cerrada').etapa, Etapa.cerrado);
    });

    test('rechazado, duplicado o derivado no tienen etapa', () {
      expect(const EstadoCaso('Rechazada').terminoSinArreglo, isTrue);
      expect(const EstadoCaso('Derivada a otra entidad').terminoSinArreglo,
          isTrue);
    });

    test('la conformidad solo se puede dar dentro de los 15 días del cierre',
        () {
      final cierre = DateTime(2026, 11, 10);
      final s = Seguimiento(
        codigo: 'FX-2026-000001',
        estado: const EstadoCaso('Cerrada'),
        categoria: 'Bache',
        fechaRegistro: cierre,
        fechaCierre: cierre,
        revisionDisponibleHasta: cierre.add(const Duration(days: 15)),
      );
      expect(s.puedeResponderCierre(DateTime(2026, 11, 20)), isTrue);
      expect(s.puedeResponderCierre(DateTime(2026, 11, 26)), isFalse);
    });
  });

  test('Mis reportes guarda el código y la clave una sola vez', () async {
    final mis = MisReportes(MockRepositorio(), AlmacenEnMemoria());
    await mis.cargar();
    const c = Credenciales(codigo: 'FX-2026-000418', clave: '7K2-9QD');
    await mis.guardar(c);
    await mis.guardar(c);
    expect(mis.guardados, hasLength(1));
  });

  test('El reporte envía foto WebP, ubicación y token a la API existente',
      () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://fixa.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (solicitud, respuesta) {
      expect(solicitud.path, '/reportes');
      final formulario = solicitud.data as FormData;
      final datos = Map.fromEntries(formulario.fields);
      expect(datos['Categoria'], 'bache');
      expect(datos['Latitud'], '-17.7834');
      expect(datos['Longitud'], '-63.1821');
      expect(datos['Direccion'], 'Av. Cañoto');
      expect(datos['Referencia'], 'Centro');
      expect(datos['TokenDispositivo'], 'token-de-prueba');
      expect(formulario.files.single.key, 'Fotos');
      expect(formulario.files.single.value.filename, 'foto.webp');
      expect(
          formulario.files.single.value.contentType.toString(), 'image/webp');
      respuesta.resolve(Response(
        requestOptions: solicitud,
        statusCode: 201,
        data: {'codigo': 'FX-000001', 'clave': 'ABC-1234'},
      ));
    }));
    final reporte = NuevoReporte(claveIdempotencia: 'idempotencia-prueba')
      ..categoria = CodigoCategoria.bache
      ..tipo = const TipoIncidencia('bache', 'Bache')
      ..descripcion = 'Bache profundo'
      ..latitud = -17.7834
      ..longitud = -63.1821
      ..direccion = const DireccionOsm(
        punto: LatLng(-17.7834, -63.1821),
        titulo: 'Av. Cañoto',
        detalle: 'Centro',
      )
      ..foto = Uint8List.fromList([1, 2, 3])
      ..tokenDispositivo = 'token-de-prueba';
    final creado = await ApiRepositorio(dio: dio).reportar(reporte);
    expect(creado.credenciales.codigo, 'FX-000001');
  });
  testWidgets('La app abre en el inicio, sin pedir cuenta', (tester) async {
    await _abrirApp(tester);
    expect(find.text('Tu ciudad mejora contigo.'), findsOneWidget);
    expect(find.text('Reportar un problema'), findsOneWidget);
    expect(find.text('Ingresar'), findsNothing);
  });

  testWidgets('Reportar empieza en el paso 1 con las 3 categorías',
      (tester) async {
    await _abrirApp(tester);
    await _tocarEnInicio(tester, find.text('Reportar un problema'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 3'), findsOneWidget);
    // Los nombres y las unidades llegan del repositorio, no están escritos en la app.
    expect(find.text('Baches y deterioro vial'), findsOneWidget);
    expect(find.text('Fallas de alumbrado público'), findsOneWidget);
    expect(find.text('Microbasurales y residuos'), findsOneWidget);
    expect(find.text('EMACRUZ'), findsOneWidget);
    expect(find.text('Otro'), findsNothing);

    await tester.tap(find.text('Fallas de alumbrado público'));
    await tester.pumpAndSettle();
    // Sin elegir el tipo todavía no se puede continuar.
    expect(find.text('¿Qué tipo de problema es?'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 3'), findsOneWidget);

    await tester.tap(find.text('Luminaria apagada'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cuántas luminarias no funcionan?'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Una más'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Una más'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Foto y lugar'), findsOneWidget);
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.text('Toma o sube una foto del problema para continuar.'),
        findsOneWidget);
    await tester.scrollUntilVisible(find.text('Editar'), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar ubicación'));
    await tester.pumpAndSettle();
    expect(find.text('Ubicación'), findsOneWidget);
  });

  test('El borrador del reporte se guarda y se recupera igual', () {
    final reporte = NuevoReporte(claveIdempotencia: 'clave-borrador')
      ..categoria = CodigoCategoria.bache
      ..fichaCategoria = const Categoria(
          codigo: CodigoCategoria.bache,
          nombre: 'Baches',
          descripcion: 'Calle dañada',
          unidad: 'Vialidad')
      ..tipo = const TipoIncidencia('bache', 'Bache')
      ..latitud = -17.7834
      ..longitud = -63.1821
      ..direccion = const DireccionOsm(
          punto: LatLng(-17.7834, -63.1821),
          titulo: 'Av. Cañoto',
          detalle: 'Centro')
      ..descripcion = 'Bache profundo';
    final foto = Uint8List.fromList([1, 2, 3]);
    final guardado = Borrador(
        reporte: reporte..foto = foto,
        paso: 3,
        guardarEnCelular: false,
        guardadoEl: DateTime(2026, 11, 25, 10));

    final leido = Borrador.desdeJson(guardado.aJson(), foto)!;

    expect(leido.paso, 3);
    expect(leido.guardarEnCelular, isFalse);
    expect(leido.reporte.claveIdempotencia, 'clave-borrador');
    expect(leido.reporte.fichaCategoria!.unidad, 'Vialidad');
    expect(leido.reporte.direccion!.titulo, 'Av. Cañoto');
    expect(leido.reporte.descripcion, 'Bache profundo');
    expect(leido.vigente(DateTime(2026, 11, 26, 9)), isTrue);
    expect(leido.vigente(DateTime(2026, 11, 26, 11)), isFalse);
    // Sin la foto no se puede quedar en el último paso.
    expect(Borrador.desdeJson(guardado.aJson(), null)!.paso, 2);
  });

  testWidgets('Reportar sigue donde se quedó si Android cerró la app',
      (tester) async {
    final reporte = NuevoReporte(claveIdempotencia: 'clave-borrador')
      ..categoria = CodigoCategoria.alumbrado
      ..fichaCategoria = const Categoria(
          codigo: CodigoCategoria.alumbrado,
          nombre: 'Alumbrado',
          descripcion: 'Foco sin luz',
          unidad: 'Alumbrado Público')
      ..tipo = const TipoIncidencia('alumbrado', 'Alumbrado')
      ..latitud = -17.7834
      ..longitud = -63.1821
      ..foto = Uint8List.fromList([1, 2, 3])
      ..descripcion = 'Poste apagado';
    await _abrirApp(
        tester,
        const [],
        Borrador(
            reporte: reporte,
            paso: 3,
            guardarEnCelular: true,
            guardadoEl: DateTime.now()));
    await _tocarEnInicio(tester, find.text('Reportar un problema'));
    await tester.pumpAndSettle();

    expect(find.text('3 de 3'), findsOneWidget);
    expect(find.text('Poste apagado'), findsOneWidget);
    expect(find.text('Seguimos con tu reporte sin terminar.'), findsOneWidget);

    await tester.tap(find.text('Empezar de nuevo'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 3'), findsOneWidget);
  });

  testWidgets('El aviso de cercano muestra la foto del reporte que ya existe',
      (tester) async {
    final caso = CasoCercano.desdeJson(const {
      'casoId': 7,
      'estado': 'Recibida',
      'tipo': 'Bache',
      'distanciaMetros': 50,
      'foto': 'https://res.cloudinary.com/fixa/image/upload/v1/original.webp',
    });
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (contexto) => TextButton(
          onPressed: () => mostrarAlertaCercano(
              contexto,
              caso,
              const Categoria(
                  codigo: CodigoCategoria.bache,
                  nombre: 'Baches',
                  descripcion: '',
                  unidad: 'Obras Públicas')),
          child: const Text('Abrir'),
        ),
      ),
    ));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    final foto = tester.widget<FotoReporte>(find.byType(FotoReporte));
    expect(foto.url, contains('original.webp'));
  });

  testWidgets('El buscador sugiere lugares desde la primera letra',
      (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://photon.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (solicitud, respuesta) {
      expect(solicitud.queryParameters['q'], 'h');
      Map<String, dynamic> lugar(String nombre) => {
            'properties': {'name': nombre, 'district': 'Centro'},
            'geometry': {
              'coordinates': [-63.18, -17.78]
            },
          };
      respuesta
          .resolve(Response(requestOptions: solicitud, statusCode: 200, data: {
        'features': [
          lugar('Hipermaxi'),
          lugar('Hipermaxi'),
          lugar('Hotel Lido'),
        ]
      }));
    }));
    DireccionOsm? elegido;
    final recientes = _RecientesEnMemoria();
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider.value(value: GeocodificadorOsm(sugerencias: dio)),
        Provider<LugaresRecientes>.value(value: recientes),
      ],
      child: MaterialApp(
          home: Scaffold(
              body: BuscarDireccion(alElegir: (lugar) => elegido = lugar))),
    ));
    await tester.enterText(find.byType(TextField), 'h');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    // El repetido sale una sola vez.
    expect(
        find.textContaining('Hipermaxi', findRichText: true), findsOneWidget);
    await tester.tap(find.textContaining('Hotel Lido', findRichText: true));
    await tester.pumpAndSettle();
    expect(elegido!.titulo, 'Hotel Lido');
    expect(find.textContaining('Hipermaxi', findRichText: true), findsNothing);
    expect((await recientes.leer()).single.titulo, 'Hotel Lido');
  });

  testWidgets('La confirmación pasa sola al comprobante en 2 segundos',
      (tester) async {
    var terminadas = 0;
    await tester.pumpWidget(MaterialApp(
        home: Confirmacion(
            texto: 'Reporte enviado', alTerminar: () => terminadas++)));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Reporte enviado'), findsOneWidget);
    expect(terminadas, 0);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(terminadas, 1);
  });

  testWidgets('Consultar seguimiento con clave equivocada muestra el error',
      (tester) async {
    await _abrirApp(tester);
    await _tocarEnInicio(tester, find.text('Consultar seguimiento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'FX-2026-999999');
    await tester.enterText(find.byType(TextField).last, 'AAA-BBBB');
    await tester.pump();
    await tester.ensureVisible(find.text('Ver seguimiento'));
    await tester.tap(find.text('Ver seguimiento'));
    await tester.pumpAndSettle();
    expect(find.textContaining('no coinciden'), findsOneWidget);
  });

  testWidgets(
      'El comprobante se recupera del almacén cifrado si Android cerró la app',
      (tester) async {
    const credenciales =
        Credenciales(codigo: 'FX-2026-000777', clave: 'K7M2QP');
    final almacen = AlmacenEnMemoria();
    await almacen.escribirComprobante(credenciales);
    final mis = MisReportes(MockRepositorio(), almacen);
    final router = crearRouter();
    final extra = (
      const ReporteCreado(
          credenciales: Credenciales(codigo: 'FX-2026-000777', clave: ''),
          unidad: 'EMACRUZ'),
      false
    );
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: mis,
        child: FixaApp(router: router, borrador: AlmacenBorradorEnMemoria())));
    router.go('/enviado', extra: extra);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('K7M2QP'), findsOneWidget);

    router.go('/mapa');
    await tester.pumpAndSettle();
    expect(await almacen.leerComprobante(), isNull);
  });

  testWidgets('Un reporte cerrado pide la conformidad', (tester) async {
    await _abrirApp(tester, [
      const Credenciales(
          codigo: 'FX-2026-000391', clave: 'ABC-1234', categoria: 'Alumbrado')
    ]);
    // En Inicio, «Mis reportes» está en la tarjeta y en la barra inferior.
    await _tocarEnInicio(tester, find.text('Mis reportes').first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Cerrado'), findsOneWidget);
    await tester.tap(find.text('FX-2026-000391'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sí, quedó bien'), 180);
    expect(find.text('Sí, quedó bien'), findsOneWidget);
    // Deja terminar la consulta simulada que lanza la pantalla al abrirse.
    await tester.pump(const Duration(seconds: 1));
  });

  test(
      'Los reportes guardados se ordenan con los abiertos primero y los más recientes arriba',
      () async {
    final hoy = DateTime.now();
    final antiguo = Credenciales(
        codigo: 'FX-2026-000100',
        clave: 'AAA111',
        guardadoEl: hoy.subtract(const Duration(days: 10)));
    final cerrado = Credenciales(
        codigo: 'FX-2026-000391', clave: 'ABC-1234', guardadoEl: hoy);
    final nuevo = Credenciales(
        codigo: 'FX-2026-000200',
        clave: 'BBB222',
        guardadoEl: hoy.subtract(const Duration(days: 1)));
    final mis = MisReportes(
        MockRepositorio(), AlmacenEnMemoria([antiguo, cerrado, nuevo]));
    await mis.cargar();
    await mis.actualizar();

    expect(mis.recientes.map((c) => c.codigo),
        ['FX-2026-000200', 'FX-2026-000100', 'FX-2026-000391']);
    expect(mis.vigente('FX-2026-000391'), isFalse);
  });

  testWidgets(
      'Consultar seguimiento muestra los guardados para no escribir el código',
      (tester) async {
    await _abrirApp(tester, [
      Credenciales(
          codigo: 'FX-2026-000391',
          clave: 'ABC-1234',
          categoria: 'Alumbrado',
          guardadoEl: DateTime.now()),
      Credenciales(
          codigo: 'FX-2026-000200',
          clave: 'BBB222',
          categoria: 'Bache',
          guardadoEl: DateTime.now()),
    ]);
    await _tocarEnInicio(tester, find.text('Consultar seguimiento'));
    await tester.pumpAndSettle();

    expect(find.text('Tus reportes en este celular'), findsOneWidget);
    expect(find.text('¿Tienes otro código?'), findsOneWidget);
    // El abierto va antes que el cerrado.
    expect(tester.getTopLeft(find.text('FX-2026-000200')).dy,
        lessThan(tester.getTopLeft(find.text('FX-2026-000391')).dy));
    await tester.pump(const Duration(seconds: 1));
  });
}
