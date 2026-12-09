import 'dart:convert';

import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/catalogo/data/catalogo_modelo.dart';
import 'package:creafacil_app/features/cotizacion/data/cotizacion_repository_impl.dart';
import 'package:creafacil_app/features/cotizacion/domain/cotizacion.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_falsa.dart';

const _datos = DatosCotizacion(
  servicioId: 'srv-1',
  complejidad: Complejidad.media,
  cantidad: 2,
  anchoCm: '30',
  materialIds: ['m1', 'm2'],
  detallesDiseno: 'Diseño de unicornio',
);

Map<String, Object?> _vistaCliente({String estado = 'PENDIENTE'}) => {
  'id': 'cot-1',
  'servicio': {'id': 'srv-1', 'nombre': 'Piñata de números'},
  'complejidad': 'MEDIA',
  'cantidad': 2,
  'anchoCm': '30.00',
  'altoCm': null,
  'detallesDiseno': 'Diseño de unicornio',
  'estado': estado,
  'esEstimada': true,
  'valorEstimado': '49.60',
  'precioFinal': null,
  'observacionesAdmin': null,
  'creadaEn': '2026-12-08T12:00:00.000Z',
  'enviadaEn': null,
  'respondidaEn': null,
};

void main() {
  late AdaptadorHttpFalso adaptador;

  CotizacionRepositoryImpl repositorio(
    Future<ResponseBody> Function(RequestOptions) responder,
  ) {
    adaptador = AdaptadorHttpFalso(responder);
    return CotizacionRepositoryImpl(
      ApiClient(
        baseUrl: 'http://localhost:3000/api/v1',
        proveedorToken: const ProveedorTokenSinSesion(),
        dio: Dio()..httpClientAdapter = adaptador,
      ),
    );
  }

  Map<String, dynamic> cuerpo(RequestOptions o) =>
      (o.data is String ? jsonDecode(o.data as String) : o.data)
          as Map<String, dynamic>;

  group('DatosCotizacion.aJson', () {
    test('con detalles y sin campos vacíos', () {
      expect(_datos.aJson(), {
        'servicioId': 'srv-1',
        'complejidad': 'MEDIA',
        'cantidad': 2,
        'anchoCm': '30',
        'materialIds': ['m1', 'm2'],
        'detallesDiseno': 'Diseño de unicornio',
      });
      expect(
        const DatosCotizacion(
          servicioId: 's',
          complejidad: Complejidad.baja,
          cantidad: 1,
        ).aJson(),
        {'servicioId': 's', 'complejidad': 'BAJA', 'cantidad': 1},
      );
    });
  });

  group('CotizacionRepositoryImpl', () {
    test('calcular: POST /cotizaciones/calcular sin detalles', () async {
      final repo = repositorio(
        (o) async =>
            respuestaJson(200, {'valorEstimado': '10.30', 'esEstimada': true}),
      );

      expect(await repo.calcular(_datos), const Precio.centavos(1030));
      final peticion = adaptador.peticiones.single;
      expect(peticion.method, 'POST');
      expect(peticion.path, endsWith('/cotizaciones/calcular'));
      expect(cuerpo(peticion).containsKey('detallesDiseno'), isFalse);
      expect(cuerpo(peticion)['materialIds'], ['m1', 'm2']);
    });

    test(
      'crear: POST /cotizaciones con detalles y vista del cliente',
      () async {
        final repo = repositorio(
          (o) async => respuestaJson(201, _vistaCliente()),
        );

        final creada = await repo.crear(_datos);

        expect(creada.id, 'cot-1');
        expect(creada.estado, EstadoCotizacion.pendiente);
        expect(creada.valorEstimado, const Precio.centavos(4960));
        expect(creada.esEstimada, isTrue);
        expect(creada.servicioNombre, 'Piñata de números');
        final peticion = adaptador.peticiones.single;
        expect(peticion.path, endsWith('/cotizaciones'));
        expect(cuerpo(peticion)['detallesDiseno'], 'Diseño de unicornio');
      },
    );

    test('422 y 429 llegan como ApiException con su código', () async {
      final repo = repositorio(
        (o) async => respuestaJson(422, {
          'error': {
            'codigo': 'NO_COTIZABLE',
            'mensaje': 'Este servicio se cotiza por WhatsApp.',
          },
        }),
      );
      await expectLater(
        repo.calcular(_datos),
        throwsA(
          isA<ApiException>()
              .having((e) => e.codigo, 'codigo', 'NO_COTIZABLE')
              .having((e) => e.estadoHttp, 'estado', 422),
        ),
      );

      final limitado = repositorio(
        (o) async => respuestaJson(429, {
          'error': {'codigo': 'DEMASIADOS_INTENTOS', 'mensaje': 'Espera.'},
        }),
      );
      await expectLater(
        limitado.calcular(_datos),
        throwsA(
          isA<ApiException>().having(
            (e) => e.codigo,
            'codigo',
            'DEMASIADOS_INTENTOS',
          ),
        ),
      );
    });

    test('respuestas ilegibles → RESPUESTA_INVALIDA', () async {
      for (final json in <Object>[
        {'valorEstimado': 10.3},
        ['x'],
      ]) {
        final repo = repositorio((o) async => respuestaJson(200, json));
        await expectLater(
          repo.calcular(_datos),
          throwsA(
            isA<ApiException>().having(
              (e) => e.codigo,
              'codigo',
              'RESPUESTA_INVALIDA',
            ),
          ),
        );
      }
      for (final json in <Object>[
        {..._vistaCliente(), 'estado': 'RARO'},
        {..._vistaCliente(), 'id': ''},
        ['x'],
      ]) {
        final repo = repositorio((o) async => respuestaJson(201, json));
        await expectLater(
          repo.crear(_datos),
          throwsA(
            isA<ApiException>().having(
              (e) => e.codigo,
              'codigo',
              'RESPUESTA_INVALIDA',
            ),
          ),
        );
      }
    });

    test('CotizacionModelo acepta el envoltorio «cotizacion»', () {
      final c = CotizacionModelo.desdeJson({
        'cotizacion': _vistaCliente(estado: 'ENVIADA'),
      });
      expect(c.estado, EstadoCotizacion.enviada);
      expect(c.estado.etiqueta, 'Enviada');
    });
  });

  group('ficha: cotizable y materialesCotizables', () {
    Map<String, Object?> ficha([Map<String, Object?> extra = const {}]) => {
      'servicio': {
        'id': 's1',
        'nombre': 'Piñata',
        'categoria': {'id': 'c1', 'nombre': 'Piñatas'},
        ...extra,
      },
    };

    test('API nueva: lista con id y nombre', () {
      final f = CatalogoModelo.ficha(
        ficha({
          'cotizable': true,
          'materialesCotizables': [
            {'id': 'm1', 'nombre': 'Fomix'},
          ],
        }),
        apiUrl: 'http://localhost:3000/api/v1',
      );
      expect(f.cotizable, isTrue);
      expect(f.materialesCotizables!.single.id, 'm1');
      expect(f.materialesCotizables!.single.nombre, 'Fomix');
      expect(f.sePuedeCotizar, isTrue);
    });

    test('API anterior: sin lista → null; cotizable ausente → false', () {
      final antigua = CatalogoModelo.ficha(
        ficha({'cotizable': true}),
        apiUrl: 'http://x',
      );
      expect(antigua.materialesCotizables, isNull);
      expect(antigua.sePuedeCotizar, isTrue);

      final sinCampo = CatalogoModelo.ficha(ficha(), apiUrl: 'http://x');
      expect(sinCampo.cotizable, isFalse);
      expect(sinCampo.sePuedeCotizar, isFalse);
    });

    test('lista vacía → se cotiza por WhatsApp', () {
      final f = CatalogoModelo.ficha(
        ficha({'cotizable': true, 'materialesCotizables': <Object>[]}),
        apiUrl: 'http://x',
      );
      expect(f.sePuedeCotizar, isFalse);
    });

    test('lista con formato inválido → FormatException', () {
      for (final valor in <Object>[
        'x',
        ['x'],
        [
          {'id': 'm1'},
        ],
      ]) {
        expect(
          () => CatalogoModelo.ficha(
            ficha({'materialesCotizables': valor}),
            apiUrl: 'http://x',
          ),
          throwsFormatException,
          reason: '$valor',
        );
      }
    });
  });

  group('ValidacionesCotizacion', () {
    test('cantidad', () {
      expect(
        ValidacionesCotizacion.cantidad(null),
        'Este campo es obligatorio',
      );
      for (final v in ['0', '101', 'x', '-1']) {
        expect(
          ValidacionesCotizacion.cantidad(v),
          ValidacionesCotizacion.mensajeCantidad,
          reason: v,
        );
      }
      expect(ValidacionesCotizacion.cantidad(' 1 '), isNull);
      expect(ValidacionesCotizacion.cantidad('100'), isNull);
    });

    test('medida opcional', () {
      expect(ValidacionesCotizacion.medida(''), isNull);
      expect(ValidacionesCotizacion.medida('99999.99'), isNull);
      expect(ValidacionesCotizacion.medida('12.5'), isNull);
      expect(ValidacionesCotizacion.medida('1,5'), contains('punto'));
      expect(ValidacionesCotizacion.medida('1.234'), contains('2 decimales'));
      expect(ValidacionesCotizacion.medida('123456'), contains('2 decimales'));
      expect(ValidacionesCotizacion.medida('0.00'), contains('mayor que 0'));
    });

    test('detalles: opcionales al calcular, obligatorios al enviar', () {
      expect(ValidacionesCotizacion.detalles('', obligatorios: false), isNull);
      expect(
        ValidacionesCotizacion.detalles('corto', obligatorios: false),
        isNull,
      );
      expect(
        ValidacionesCotizacion.detalles('  ', obligatorios: true),
        'Este campo es obligatorio',
      );
      expect(
        ValidacionesCotizacion.detalles('corto', obligatorios: true),
        ValidacionesCotizacion.mensajeDetallesMinimo,
      );
      expect(
        ValidacionesCotizacion.detalles('x' * 2001, obligatorios: false),
        contains('2000'),
      );
      expect(
        ValidacionesCotizacion.detalles('0123456789', obligatorios: true),
        isNull,
      );
    });

    test('EstadoCotizacion.desdeApi', () {
      expect(EstadoCotizacion.desdeApi('ACEPTADA'), EstadoCotizacion.aceptada);
      expect(() => EstadoCotizacion.desdeApi(null), throwsFormatException);
    });
  });
}
