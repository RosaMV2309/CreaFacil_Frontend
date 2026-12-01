import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/catalogo/data/catalogo_modelo.dart';
import 'package:creafacil_app/features/catalogo/data/catalogo_repository_impl.dart';
import 'package:creafacil_app/features/catalogo/data/url_foto.dart';
import 'package:creafacil_app/features/catalogo/domain/catalogo.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_falsa.dart';

const apiLocal = 'http://localhost:3000/api/v1';
const apiEmulador = 'http://10.0.2.2:3000/api/v1';

/// Cuerpo real de `GET /catalogo` del backend (subfase 2.3).
Map<String, Object?> cuerpoCatalogo() => {
  'categorias': [
    {
      'id': 'c1',
      'nombre': 'Murales',
      'descripcion': 'Pintados a mano',
      'servicios': [
        {
          'id': 's1',
          'nombre': 'Mural infantil',
          'portadaUrl': 'http://localhost:3000/uploads/a.png',
          'precioReferencial': {'desde': '120.50', 'esReferencial': true},
        },
        {
          'id': 's2',
          'nombre': 'Mural sin foto',
          'portadaUrl': null,
          'precioReferencial': null,
        },
      ],
    },
    {
      'id': 'c2',
      'nombre': 'Piñatas',
      'descripcion': null,
      'servicios': [
        {
          'id': 's3',
          'nombre': 'Piñata',
          'portadaUrl': null,
          'precioReferencial': null,
        },
      ],
    },
  ],
};

/// Cuerpo real de `GET /catalogo/servicios/:id` del backend (subfase 2.3).
Map<String, Object?> cuerpoFicha() => {
  'servicio': {
    'id': 's1',
    'nombre': 'Mural infantil',
    'categoria': {'id': 'c1', 'nombre': 'Murales'},
    'descripcion': 'Pintado a mano',
    'dimensionesOrientativas': '2 x 3 m',
    'observaciones': 'Con boceto previo',
    'materialesHabituales': ['Barniz', 'Pintura acrílica'],
    'fotos': [
      {'url': 'http://localhost:3000/uploads/a.png'},
      {'url': 'http://localhost:3000/uploads/b.png'},
    ],
    'precioReferencial': {'desde': '120.50', 'esReferencial': true},
  },
};

void main() {
  group('normalizarUrlFoto', () {
    test('cambia localhost por el host de la API del emulador', () {
      expect(
        normalizarUrlFoto('http://localhost:3000/uploads/a.png', apiEmulador),
        'http://10.0.2.2:3000/uploads/a.png',
      );
      expect(
        normalizarUrlFoto('http://127.0.0.1:3000/uploads/b.webp', apiEmulador),
        'http://10.0.2.2:3000/uploads/b.webp',
      );
    });

    test('conserva el esquema, el puerto y la ruta de la foto', () {
      expect(
        normalizarUrlFoto(
          'http://localhost:3100/uploads/x.jpg?v=2',
          'https://192.168.1.5/api/v1',
        ),
        'http://192.168.1.5:3100/uploads/x.jpg?v=2',
      );
    });

    test('no cambia nada con adb reverse ni con la API en localhost', () {
      const foto = 'http://localhost:3000/uploads/a.png';
      expect(normalizarUrlFoto(foto, apiLocal), foto);
      expect(normalizarUrlFoto(foto, 'http://127.0.0.1:3000/api/v1'), foto);
    });

    test('no cambia las fotos de un servidor publicado', () {
      const foto = 'https://api.creafacil.com/uploads/a.png';
      expect(normalizarUrlFoto(foto, apiEmulador), foto);
    });

    test('deja igual las URL relativas o no válidas', () {
      expect(
        normalizarUrlFoto('/uploads/a.png', apiEmulador),
        '/uploads/a.png',
      );
      expect(normalizarUrlFoto('http://[::1', apiEmulador), 'http://[::1');
      expect(
        normalizarUrlFoto('http://localhost/a.png', '/api/v1'),
        'http://localhost/a.png',
      );
    });
  });

  group('CatalogoModelo', () {
    test('lee categorías, servicios, portada y precio exacto', () {
      final categorias = CatalogoModelo.categorias(
        cuerpoCatalogo(),
        apiUrl: apiLocal,
      );

      expect(categorias, hasLength(2));
      final murales = categorias.first;
      expect(murales.nombre, 'Murales');
      expect(murales.descripcion, 'Pintados a mano');
      final conPrecio = murales.servicios.first;
      expect(conPrecio.portadaUrl, 'http://localhost:3000/uploads/a.png');
      expect(conPrecio.precioDesde, const Precio.centavos(12050));
      expect(conPrecio.textoPrecio, r'Desde $ 120,50 (referencial)');
      expect(
        conPrecio.descripcionAccesible,
        r'Mural infantil. Desde $ 120,50 (referencial)',
      );
    });

    test('precio y portada null: sin texto de precio ni foto', () {
      final categorias = CatalogoModelo.categorias(
        cuerpoCatalogo(),
        apiUrl: apiLocal,
      );
      final sinNada = categorias.first.servicios[1];

      expect(sinNada.portadaUrl, isNull);
      expect(sinNada.precioDesde, isNull);
      expect(sinNada.textoPrecio, isNull);
      expect(sinNada.descripcionAccesible, 'Mural sin foto');
      expect(categorias[1].descripcion, isNull);
    });

    test('adapta la URL de la portada al host de la API', () {
      final categorias = CatalogoModelo.categorias(
        cuerpoCatalogo(),
        apiUrl: apiEmulador,
      );
      expect(
        categorias.first.servicios.first.portadaUrl,
        'http://10.0.2.2:3000/uploads/a.png',
      );
    });

    test('formatea miles con punto y decimales con coma', () {
      final servicio = CatalogoModelo.servicio({
        'id': 's',
        'nombre': 'Grande',
        'precioReferencial': {'desde': '1234.5', 'esReferencial': true},
      }, apiUrl: apiLocal);
      expect(servicio.textoPrecio, r'Desde $ 1.234,50 (referencial)');
    });

    test('rechaza respuestas con otro formato', () {
      for (final cuerpo in <Object?>[
        null,
        <String, Object?>{},
        {
          'categorias': [1],
        },
        {
          'categorias': [
            {'id': 'c', 'nombre': 'X'},
          ],
        },
        {
          'categorias': [
            {
              'id': 'c',
              'nombre': 'X',
              'servicios': ['s'],
            },
          ],
        },
        {
          'categorias': [
            {'id': '', 'nombre': 'X', 'servicios': <Object?>[]},
          ],
        },
        {
          'categorias': [
            {
              'id': 'c',
              'nombre': 'X',
              'servicios': [
                {
                  'id': 's',
                  'nombre': 'S',
                  'precioReferencial': {'desde': 12.5},
                },
              ],
            },
          ],
        },
      ]) {
        expect(
          () => CatalogoModelo.categorias(cuerpo, apiUrl: apiLocal),
          throwsFormatException,
          reason: '$cuerpo',
        );
      }
    });
  });

  group('CatalogoModelo.ficha', () {
    test('lee todos los campos, las fotos en orden y el precio exacto', () {
      final ficha = CatalogoModelo.ficha(cuerpoFicha(), apiUrl: apiLocal);

      expect(ficha.id, 's1');
      expect(ficha.nombre, 'Mural infantil');
      expect(ficha.categoriaId, 'c1');
      expect(ficha.categoriaNombre, 'Murales');
      expect(ficha.descripcion, 'Pintado a mano');
      expect(ficha.dimensionesOrientativas, '2 x 3 m');
      expect(ficha.observaciones, 'Con boceto previo');
      expect(ficha.materialesHabituales, ['Barniz', 'Pintura acrílica']);
      expect(ficha.fotos, [
        'http://localhost:3000/uploads/a.png',
        'http://localhost:3000/uploads/b.png',
      ]);
      expect(ficha.portadaUrl, 'http://localhost:3000/uploads/a.png');
      expect(ficha.precioDesde, const Precio.centavos(12050));
      expect(ficha.textoPrecio, r'Desde $ 120,50 (referencial)');
    });

    test('campos nulos o vacíos: sin secciones, sin fotos ni precio', () {
      final ficha = CatalogoModelo.ficha({
        'servicio': {
          'id': 's2',
          'nombre': 'Piñata',
          'categoria': {'id': 'c2', 'nombre': 'Piñatas'},
          'descripcion': null,
          'dimensionesOrientativas': '  ',
          'observaciones': null,
          'materialesHabituales': <Object?>[],
          'fotos': <Object?>[],
          'precioReferencial': null,
        },
      }, apiUrl: apiLocal);

      expect(ficha.descripcion, isNull);
      expect(ficha.dimensionesOrientativas, isNull);
      expect(ficha.observaciones, isNull);
      expect(ficha.materialesHabituales, isEmpty);
      expect(ficha.fotos, isEmpty);
      expect(ficha.portadaUrl, isNull);
      expect(ficha.precioDesde, isNull);
      expect(ficha.textoPrecio, isNull);
    });

    test('sin listas en la respuesta: listas vacías', () {
      final ficha = CatalogoModelo.ficha({
        'servicio': {
          'id': 's',
          'nombre': 'S',
          'categoria': {'id': 'c', 'nombre': 'C'},
        },
      }, apiUrl: apiLocal);
      expect(ficha.fotos, isEmpty);
      expect(ficha.materialesHabituales, isEmpty);
    });

    test('adapta las URL de las fotos al host de la API', () {
      final ficha = CatalogoModelo.ficha(cuerpoFicha(), apiUrl: apiEmulador);
      expect(ficha.fotos, [
        'http://10.0.2.2:3000/uploads/a.png',
        'http://10.0.2.2:3000/uploads/b.png',
      ]);
    });

    test('rechaza respuestas con otro formato', () {
      Map<String, Object?> con(Map<String, Object?> cambios) => {
        'servicio': {...(cuerpoFicha()['servicio']! as Map), ...cambios},
      };
      for (final cuerpo in <Object?>[
        null,
        <String, Object?>{},
        {'servicio': 1},
        con({'categoria': null}),
        con({
          'categoria': {'id': '', 'nombre': 'X'},
        }),
        con({'fotos': 'a.png'}),
        con({'materialesHabituales': 'Barniz'}),
        con({
          'fotos': ['a.png'],
        }),
        con({
          'fotos': [<String, Object?>{}],
        }),
        con({
          'precioReferencial': {'desde': 12.5},
        }),
      ]) {
        expect(
          () => CatalogoModelo.ficha(cuerpo, apiUrl: apiLocal),
          throwsFormatException,
          reason: '$cuerpo',
        );
      }
    });
  });

  group('Precio (sincronizado con el panel)', () {
    test('convierte texto a céntimos sin double', () {
      expect(Precio.intentar('0.75')!.centavos, 75);
      expect(Precio.intentar('4.5')!.centavos, 450);
      expect(Precio.intentar('12')!.centavos, 1200);
      expect(Precio.intentar('1,5'), isNull);
      expect(Precio.intentar('1234567890'), isNull);
      expect(Precio.intentar('0.1')!.textoApi, '0.10');
      expect(const Precio.centavos(450).toString(), '4.50');
      expect(() => Precio.desdeApi('abc'), throwsFormatException);
    });

    test('compara e iguala por céntimos', () {
      expect(
        const Precio.centavos(1).compareTo(const Precio.centavos(2)),
        lessThan(0),
      );
      expect(
        const Precio.centavos(5).hashCode,
        const Precio.centavos(5).hashCode,
      );
    });

    test('valida con las reglas del servidor', () {
      expect(Precio.validar(''), isNotNull);
      expect(Precio.validar('1,5'), contains('punto'));
      expect(Precio.validar('abc'), isNotNull);
      expect(Precio.validar('1.234'), contains('2 decimales'));
      expect(Precio.validar('100000'), contains('99999.99'));
      expect(Precio.validar('0'), contains('mayor que 0'));
      expect(Precio.validar('4.50'), isNull);
    });
  });

  group('CatalogoRepositoryImpl con Dio simulado', () {
    late AdaptadorHttpFalso adaptador;

    CatalogoRepositoryImpl repositorio(
      Future<ResponseBody> Function(RequestOptions) responder, {
      String apiUrl = apiLocal,
    }) {
      adaptador = AdaptadorHttpFalso(responder);
      return CatalogoRepositoryImpl(
        ApiClient(
          baseUrl: apiUrl,
          proveedorToken: const ProveedorTokenSinSesion(),
          dio: Dio()..httpClientAdapter = adaptador,
        ),
        apiUrl: apiUrl,
      );
    }

    test('200 con datos: GET /catalogo sin token ni filtros', () async {
      final repo = repositorio(
        (o) async => respuestaJson(200, cuerpoCatalogo()),
      );

      final categorias = await repo.obtener();

      expect(categorias, hasLength(2));
      final peticion = adaptador.peticiones.single;
      expect(peticion.method, 'GET');
      expect(peticion.uri.toString(), '$apiLocal/catalogo');
      expect(peticion.headers.containsKey('Authorization'), isFalse);
    });

    test('envía q (sin espacios) y categoriaId', () async {
      final repo = repositorio(
        (o) async => respuestaJson(200, cuerpoCatalogo()),
      );

      await repo.obtener(q: '  mural ', categoriaId: 'c1');

      expect(adaptador.peticiones.single.queryParameters, {
        'q': 'mural',
        'categoriaId': 'c1',
      });
    });

    test('200 vacío: lista vacía', () async {
      final repo = repositorio(
        (o) async => respuestaJson(200, {'categorias': <Object?>[]}),
      );
      expect(await repo.obtener(q: 'nada', categoriaId: ''), isEmpty);
      expect(adaptador.peticiones.single.queryParameters, {'q': 'nada'});
    });

    test('400: error de validación con el mensaje del servidor', () async {
      final repo = repositorio(
        (o) async => respuestaJson(400, {
          'error': {
            'codigo': 'VALIDACION',
            'mensaje': 'La búsqueda no es válida.',
            'detalles': [
              {'campo': 'q', 'ubicacion': 'query', 'mensaje': 'Muy larga.'},
            ],
          },
        }),
      );
      await expectLater(
        repo.obtener(q: 'x'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.tipo, 'tipo', TipoErrorApi.validacion)
              .having((e) => e.estadoHttp, 'estado', 400),
        ),
      );
    });

    test('500: error del servidor', () async {
      final repo = repositorio(
        (o) async => respuestaJson(500, {
          'error': {'codigo': 'ERROR_INTERNO', 'mensaje': 'Fallo.'},
        }),
      );
      await expectLater(
        repo.obtener(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.tipo,
            'tipo',
            TipoErrorApi.servidor,
          ),
        ),
      );
    });

    test('sin conexión: error en español', () async {
      final repo = repositorio(sinConexion);
      await expectLater(
        repo.obtener(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.tipo,
            'tipo',
            TipoErrorApi.sinConexion,
          ),
        ),
      );
    });

    test('200 con otro formato: RESPUESTA_INVALIDA', () async {
      final repo = repositorio((o) async => respuestaJson(200, {'otra': 1}));
      await expectLater(
        repo.obtener(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.codigo, 'codigo', 'RESPUESTA_INVALIDA')
              .having((e) => e.estadoHttp, 'estado', 200),
        ),
      );
    });

    test('ficha 200: GET /catalogo/servicios/:id sin token', () async {
      final repo = repositorio(
        (o) async => respuestaJson(200, cuerpoFicha()),
        apiUrl: apiEmulador,
      );

      final ficha = await repo.obtenerServicio('s1');

      final peticion = adaptador.peticiones.single;
      expect(peticion.method, 'GET');
      expect(peticion.uri.toString(), '$apiEmulador/catalogo/servicios/s1');
      expect(peticion.headers.containsKey('Authorization'), isFalse);
      expect(ficha.nombre, 'Mural infantil');
      expect(ficha.fotos.first, 'http://10.0.2.2:3000/uploads/a.png');
    });

    test('ficha: el id se codifica en la ruta', () async {
      final repo = repositorio((o) async => respuestaJson(200, cuerpoFicha()));
      await repo.obtenerServicio('a/b c');
      expect(
        adaptador.peticiones.single.uri.path,
        '/api/v1/catalogo/servicios/a%2Fb%20c',
      );
    });

    test('ficha 404: noEncontrado con el mensaje del servidor', () async {
      final repo = repositorio(
        (o) async => respuestaJson(404, {
          'error': {
            'codigo': 'NO_ENCONTRADO',
            'mensaje': 'El servicio no existe o no está disponible.',
          },
        }),
      );
      await expectLater(
        repo.obtenerServicio('00000000-0000-4000-8000-000000000000'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.tipo, 'tipo', TipoErrorApi.noEncontrado)
              .having(
                (e) => e.mensaje,
                'mensaje',
                'El servicio no existe o no está disponible.',
              ),
        ),
      );
    });

    test('ficha 400: id no válido', () async {
      final repo = repositorio(
        (o) async => respuestaJson(400, {
          'error': {
            'codigo': 'VALIDACION',
            'mensaje': 'Los datos enviados no son válidos.',
            'detalles': [
              {'campo': 'id', 'ubicacion': 'params', 'mensaje': 'No válido.'},
            ],
          },
        }),
      );
      await expectLater(
        repo.obtenerServicio('no-es-uuid'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.tipo, 'tipo', TipoErrorApi.validacion)
              .having((e) => e.estadoHttp, 'estado', 400),
        ),
      );
    });

    test('ficha 200 con otro formato: RESPUESTA_INVALIDA', () async {
      final repo = repositorio((o) async => respuestaJson(200, {'otra': 1}));
      await expectLater(
        repo.obtenerServicio('s1'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.codigo,
            'codigo',
            'RESPUESTA_INVALIDA',
          ),
        ),
      );
    });

    test('en el emulador, las fotos llegan con el host 10.0.2.2', () async {
      final repo = repositorio(
        (o) async => respuestaJson(200, cuerpoCatalogo()),
        apiUrl: apiEmulador,
      );
      final categorias = await repo.obtener();
      expect(
        categorias.first.servicios.first.portadaUrl,
        'http://10.0.2.2:3000/uploads/a.png',
      );
    });
  });
}
