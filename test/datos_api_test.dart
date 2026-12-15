import 'package:fixa/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('La categoría trae su nombre y su unidad desde la API', () {
    final categoria = Categoria.desdeJson(const {
      'codigo': 'alumbrado',
      'nombre': 'Fallas de alumbrado público',
      'descripcion': 'Focos apagados',
      'unidad': 'UOD de Alumbrado Público',
    })!;

    expect(categoria.codigo, CodigoCategoria.alumbrado);
    expect(categoria.nombre, 'Fallas de alumbrado público');
    expect(categoria.unidad, 'UOD de Alumbrado Público');
  });

  test('El seguimiento trae el código de categoría y las fotos del cierre', () {
    final seguimiento = Seguimiento.desdeJson(const {
      'codigo': 'FX-2026-000001',
      'estado': 'Cerrada',
      'categoria': 'Baches y deterioro vial',
      'codigoCategoria': 'bache',
      'unidad': 'Obras Públicas',
      'fechaRegistro': '2026-12-01T10:00:00',
      'fotosCierre': ['https://res.cloudinary.com/fixa/cierre.jpg'],
    });

    expect(seguimiento.codigoCategoria, CodigoCategoria.bache);
    expect(seguimiento.fotosCierre,
        ['https://res.cloudinary.com/fixa/cierre.jpg']);
  });

  test('Sin fotos del cierre la lista queda vacía', () {
    final seguimiento = Seguimiento.desdeJson(const {
      'codigo': 'FX-2026-000002',
      'estado': 'Recibida',
      'categoria': 'Baches y deterioro vial',
      'fechaRegistro': '2026-12-01T10:00:00',
    });

    expect(seguimiento.fotosCierre, isEmpty);
  });

  test('El caso cercano trae su ubicación aproximada para el pin', () {
    final caso = CasoCercano.desdeJson(const {
      'casoId': 3,
      'estado': 'Recibida',
      'tipo': 'Bache',
      'distanciaMetros': 20,
      'latitud': -17.7834,
      'longitud': -63.1821,
    });

    expect(caso.latitud, -17.7834);
    expect(caso.longitud, -63.1821);
  });
}
