import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/cotizacion/data/mis_cotizaciones_repository_impl.dart';
import 'package:creafacil_app/features/cotizacion/domain/mis_cotizaciones.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_falsa.dart';

Map<String, Object?> _vista({
  String id = 'cot-1',
  String estado = 'ENVIADA',
  Object? precioFinal = '55.00',
}) => {
  'id': id,
  'servicio': {'id': 'srv-1', 'nombre': 'Piñata de números'},
  'complejidad': 'ALTA',
  'cantidad': 2,
  'anchoCm': '30.00',
  'altoCm': null,
  'detallesDiseno': 'Diseño de unicornio',
  'estado': estado,
  'esEstimada': precioFinal == null,
  'valorEstimado': '49.60',
  'precioFinal': precioFinal,
  'observacionesAdmin': 'Incluye el palo',
  'creadaEn': '2026-12-08T12:00:00.000Z',
  'enviadaEn': '2026-12-09T12:00:00.000Z',
  'respondidaEn': null,
};

void main() {
  late AdaptadorHttpFalso adaptador;

  MisCotizacionesRepositoryImpl repositorio(
    Future<ResponseBody> Function(RequestOptions) responder,
  ) {
    adaptador = AdaptadorHttpFalso(responder);
    return MisCotizacionesRepositoryImpl(
      ApiClient(
        baseUrl: 'http://localhost:3000/api/v1',
        proveedorToken: const ProveedorTokenSinSesion(),
        dio: Dio()..httpClientAdapter = adaptador,
      ),
    );
  }

  test('listar: GET /cotizaciones con página y lee la paginación', () async {
    final repo = repositorio(
      (_) async => respuestaJson(200, {
        'datos': [_vista(), _vista(id: 'cot-2', precioFinal: null)],
        'paginacion': {
          'pagina': 2,
          'porPagina': 10,
          'total': 12,
          'totalPaginas': 2,
        },
      }),
    );

    final pagina = await repo.listar(pagina: 2);

    final peticion = adaptador.peticiones.single;
    expect(peticion.method, 'GET');
    expect(peticion.path, endsWith('/cotizaciones'));
    expect(peticion.queryParameters, {'pagina': 2, 'porPagina': 10});
    expect(pagina.datos, hasLength(2));
    expect(pagina.total, 12);
    expect(pagina.hayMas, isFalse);
    final primera = pagina.datos.first;
    expect(primera.estado, EstadoCotizacion.enviada);
    expect(primera.complejidad, Complejidad.alta);
    expect(primera.precioFinal, const Precio.centavos(5500));
    expect(primera.esEstimada, isFalse);
    expect(primera.observacionesAdmin, 'Incluye el palo');
    expect(primera.enviadaEn, isNotNull);
    expect(primera.respondidaEn, isNull);
    expect(pagina.datos.last.precioFinal, isNull);
    expect(pagina.datos.last.esEstimada, isTrue);
  });

  test('obtener y responder usan las rutas del contrato', () async {
    final repo = repositorio((o) async => respuestaJson(200, _vista()));

    await repo.obtener('cot 1');
    await repo.aceptar('cot-1');
    await repo.rechazar('cot-1');

    expect(adaptador.peticiones.map((p) => '${p.method} ${p.path}'), [
      'GET /cotizaciones/cot%201',
      'PATCH /cotizaciones/cot-1/aceptar',
      'PATCH /cotizaciones/cot-1/rechazar',
    ]);
  });

  test('409 y 404 llegan como ApiException', () async {
    final conflicto = repositorio(
      (_) async => respuestaJson(409, {
        'error': {'codigo': 'CONFLICTO', 'mensaje': 'Solo se puede aceptar…'},
      }),
    );
    await expectLater(
      conflicto.aceptar('cot-1'),
      throwsA(isA<ApiException>().having((e) => e.estadoHttp, 'estado', 409)),
    );

    final noExiste = repositorio(
      (_) async => respuestaJson(404, {
        'error': {
          'codigo': 'NO_ENCONTRADO',
          'mensaje': 'La cotización no existe.',
        },
      }),
    );
    await expectLater(
      noExiste.obtener('x'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.tipo,
          'tipo',
          TipoErrorApi.noEncontrado,
        ),
      ),
    );
  });

  test('respuesta ilegible → RESPUESTA_INVALIDA', () async {
    final repo = repositorio((_) async => respuestaJson(200, {'otro': 1}));
    await expectLater(
      repo.listar(pagina: 1),
      throwsA(
        isA<ApiException>().having(
          (e) => e.codigo,
          'codigo',
          'RESPUESTA_INVALIDA',
        ),
      ),
    );
    final sinId = repositorio((_) async => respuestaJson(200, {'id': ''}));
    await expectLater(sinId.obtener('x'), throwsA(isA<ApiException>()));
  });

  test('modelo: envoltorio, valores ausentes y paginación por defecto', () {
    final c = MisCotizacionesModelo.cotizacion({
      'cotizacion': {
        'id': 'c',
        'estado': 'PENDIENTE',
        'valorEstimado': '10.00',
        'complejidad': 'RARA',
      },
    });
    expect(c.servicioNombre, 'Servicio');
    expect(c.complejidad, isNull);
    expect(c.cantidad, 1);
    expect(c.detallesDiseno, '');
    expect(c.esEstimada, isTrue);

    final pagina = MisCotizacionesModelo.pagina({'datos': <Object?>[]});
    expect(pagina.pagina, 1);
    expect(pagina.total, 0);
    expect(() => MisCotizacionesModelo.cotizacion('x'), throwsFormatException);
  });
}
