import 'package:fixa/data/almacen_local.dart';
import 'package:fixa/data/mis_reportes.dart';
import 'package:fixa/data/mock_repositorio.dart';
import 'package:fixa/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Clave nueva al reintentar un envío', () {
    test('guardar reemplaza la clave vieja y conserva categoría y fecha',
        () async {
      final guardadoEl = DateTime(2026, 12, 1);
      final almacen = AlmacenEnMemoria([
        Credenciales(
            codigo: 'FX-2026-000001',
            clave: 'VIEJA1',
            categoria: 'Baches',
            guardadoEl: guardadoEl),
        const Credenciales(codigo: 'FX-2026-000002', clave: 'OTRA22'),
      ]);
      final mis = MisReportes(MockRepositorio(), almacen);

      await mis.guardar(
          const Credenciales(codigo: 'FX-2026-000001', clave: 'NUEVA1'));

      final actual = mis.credencialesDe('FX-2026-000001')!;
      expect(actual.clave, 'NUEVA1');
      expect(actual.categoria, 'Baches');
      expect(actual.guardadoEl, guardadoEl);
      expect(mis.guardados, hasLength(2));
      expect((await almacen.leer()).first.clave, 'NUEVA1');
    });

    test('guardar la misma clave no duplica el reporte', () async {
      final mis = MisReportes(
          MockRepositorio(),
          AlmacenEnMemoria(
              [const Credenciales(codigo: 'FX-1', clave: 'ABC123')]));

      await mis.guardar(const Credenciales(codigo: 'FX-1', clave: 'ABC123'));

      expect(mis.guardados, hasLength(1));
    });

    test('el comprobante pendiente gana sobre una clave guardada antes',
        () async {
      final almacen = AlmacenEnMemoria(
          [const Credenciales(codigo: 'FX-1', clave: 'VIEJA1')]);
      final mis = MisReportes(MockRepositorio(), almacen);
      await mis.recordarComprobante(
          const Credenciales(codigo: 'FX-1', clave: 'NUEVA1'));

      expect((await mis.recuperarComprobante('FX-1'))!.clave, 'NUEVA1');
    });
  });

  group('Pedir revisión después de decir que no quedó bien', () {
    final ahora = DateTime(2026, 12, 10);
    Seguimiento cerrado({bool? conformidad, String? revision}) => Seguimiento(
          codigo: 'FX-1',
          estado: const EstadoCaso('Cerrada'),
          categoria: 'Baches',
          fechaRegistro: DateTime(2026, 12, 1),
          fechaCierre: DateTime(2026, 12, 5),
          conformidad: conformidad,
          revisionDisponibleHasta: DateTime(2026, 12, 20),
          revisionEstado: revision,
        );

    test('sin respuesta todavía puede responder', () {
      expect(cerrado().faltaResponderCierre(ahora), isTrue);
    });

    test('si dijo que no y canceló el motivo, aún puede pedir la revisión', () {
      expect(cerrado(conformidad: false).faltaResponderCierre(ahora), isTrue);
    });

    test('si ya pidió la revisión o quedó conforme, no se vuelve a mostrar',
        () {
      expect(
          cerrado(conformidad: false, revision: 'Pendiente')
              .faltaResponderCierre(ahora),
          isFalse);
      expect(cerrado(conformidad: true).faltaResponderCierre(ahora), isFalse);
    });

    test('pasados los 15 días ya no se puede', () {
      expect(
          cerrado(conformidad: false)
              .faltaResponderCierre(DateTime(2026, 12, 21)),
          isFalse);
    });
  });
}
