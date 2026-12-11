import 'dart:typed_data';

import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/pedidos/data/pedidos_repository_impl.dart';
import 'package:creafacil_app/features/solicitudes/data/selector_imagenes.dart';
import 'package:creafacil_app/features/solicitudes/data/solicitudes_repository_impl.dart';
import 'package:creafacil_app/features/solicitudes/domain/solicitud.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/api_falsa.dart';

Map<String, Object?> _cotizacion() => {
  'id': 'cot-1',
  'servicio': {'id': 'srv-1', 'nombre': 'Piñata de números'},
  'complejidad': 'MEDIA',
  'cantidad': 1,
  'detallesDiseno': 'Piñata de unicornio',
  'estado': 'ENVIADA',
  'esEstimada': true,
  'valorEstimado': '38.63',
  'precioFinal': null,
  'creadaEn': '2026-12-10T17:00:00.000Z',
};

Map<String, Object?> _solicitud({
  String id = 'sol-1',
  Object? cotizacion,
  Object? imagenes,
  Object? pedido,
}) => {
  'id': id,
  'servicio': {'id': 'srv-1', 'nombre': 'Piñata de números'},
  'descripcion': 'Piñata de unicornio con arcoíris',
  'fechaDeseada': '2027-01-15',
  'estado': 'ENVIADA',
  'totalImagenes': 2,
  'origenCotizacion': cotizacion == null ? null : 'CALCULADA',
  'creadaEn': '2026-12-10T17:00:00.000Z',
  'actualizadaEn': '2026-12-10T17:00:00.000Z',
  'cotizacion': cotizacion,
  'imagenes': ?imagenes,
  'pedido': pedido,
};

Map<String, Object?> _pedido({String id = 'ped-1', Object? historial}) => {
  'id': id,
  'estado': 'EN_PROCESO',
  'servicio': {'id': 'srv-1', 'nombre': 'Piñata de números'},
  'precioAcordado': '38.63',
  'fechaInicio': '2027-01-10',
  'fechaEntregaPrevista': '2027-01-14',
  'duracionEstimadaDias': 5,
  'cotizacionId': 'cot-1',
  'solicitudId': 'sol-1',
  'entregadoEn': null,
  'creadoEn': '2026-12-10T17:00:00.000Z',
  'actualizadoEn': '2026-12-10T17:00:00.000Z',
  'historial': ?historial,
};

class _PickerFalso extends Mock implements ImagePicker {}

void main() {
  late AdaptadorHttpFalso adaptador;

  ApiClient api(Future<ResponseBody> Function(RequestOptions) responder) {
    adaptador = AdaptadorHttpFalso(responder);
    return ApiClient(
      baseUrl: 'http://localhost:3000/api/v1',
      proveedorToken: const ProveedorTokenSinSesion(),
      dio: Dio()..httpClientAdapter = adaptador,
    );
  }

  group('solicitudes [RF-10][RF-14]', () {
    test(
      'crear: multipart con campos, materialIds repetidos e imágenes',
      () async {
        final repo = SolicitudesRepositoryImpl(
          api(
            (_) async =>
                respuestaJson(201, _solicitud(cotizacion: _cotizacion())),
          ),
        );
        final datos = DatosSolicitud(
          servicioId: 'srv-1',
          descripcion: 'Piñata de unicornio',
          fechaDeseada: DateTime(2027, 1, 5),
          imagenes: [
            ImagenReferencia(nombre: 'a.jpg', bytes: Uint8List(10)),
            ImagenReferencia(nombre: 'b.png', bytes: Uint8List(20)),
          ],
          cotizacion: const DatosCotizacion(
            servicioId: 'srv-1',
            complejidad: Complejidad.alta,
            cantidad: 2,
            anchoCm: '30',
            materialIds: ['m1', 'm2'],
            detallesDiseno: 'no se envía',
          ),
        );

        final creada = await repo.crear(datos);

        final peticion = adaptador.peticiones.single;
        expect(peticion.method, 'POST');
        expect(peticion.path, '/solicitudes');
        final cuerpo = peticion.data as FormData;
        expect(cuerpo.fields.map((e) => '${e.key}=${e.value}'), [
          'servicioId=srv-1',
          'descripcion=Piñata de unicornio',
          'fechaDeseada=2027-01-05',
          'complejidad=ALTA',
          'cantidad=2',
          'anchoCm=30',
          'materialIds=m1',
          'materialIds=m2',
        ]);
        expect(cuerpo.files.map((e) => e.key), ['imagenes', 'imagenes']);
        expect(cuerpo.files.map((e) => e.value.filename), ['a.jpg', 'b.png']);
        expect(creada.cotizacion!.valorEstimado.formateado, r'$ 38,63');
        expect(creada.origenCotizacion, OrigenCotizacion.calculada);
      },
    );

    test('crear sin cotización: solo descripción y fecha', () {
      final datos = DatosSolicitud(
        servicioId: 'srv-1',
        descripcion: 'Mural de selva',
        fechaDeseada: DateTime(2027, 3, 9),
      );
      expect(datos.campos().map((e) => e.key), [
        'servicioId',
        'descripcion',
        'fechaDeseada',
      ]);
      expect(SolicitudesRepositoryImpl.formulario(datos).files, isEmpty);
    });

    test('crear: 413 y 422 llegan como ApiException', () async {
      final repo = SolicitudesRepositoryImpl(
        api(
          (_) async => respuestaJson(413, {
            'error': {
              'codigo': 'ARCHIVO_DEMASIADO_GRANDE',
              'mensaje': 'La imagen supera 10 MB.',
            },
          }),
        ),
      );
      final datos = DatosSolicitud(
        servicioId: 'srv-1',
        descripcion: 'Mural de selva',
        fechaDeseada: DateTime(2027, 3, 9),
      );
      await expectLater(
        repo.crear(datos),
        throwsA(
          isA<ApiException>()
              .having((e) => e.estadoHttp, 'estado', 413)
              .having((e) => e.mensaje, 'mensaje', 'La imagen supera 10 MB.'),
        ),
      );
    });

    test('listar y obtener: paginación, imágenes ordenadas y pedido', () async {
      final repo = SolicitudesRepositoryImpl(
        api((o) async {
          if (o.path == '/solicitudes') {
            return respuestaJson(200, {
              'datos': [_solicitud()],
              'paginacion': {'pagina': 1, 'total': 11, 'totalPaginas': 2},
            });
          }
          return respuestaJson(
            200,
            _solicitud(
              cotizacion: _cotizacion(),
              imagenes: [
                {'id': 'i2', 'orden': 1, 'url': 'http://x/2', 'caducaEn': null},
                {
                  'id': 'i1',
                  'orden': 0,
                  'url': 'http://x/1',
                  'caducaEn': '2026-12-10T17:05:00.000Z',
                },
                {'id': 'i3', 'orden': 2, 'url': null},
              ],
              pedido: {'id': 'ped-1', 'estado': 'LISTO'},
            ),
          );
        }),
      );

      final pagina = await repo.listar(pagina: 1);
      expect(pagina.hayMas, isTrue);
      expect(pagina.total, 11);
      expect(pagina.datos.single.cotizacion, isNull);
      expect(pagina.datos.single.pedido, isNull);
      expect(pagina.datos.single.fechaDeseada, DateTime(2027, 1, 15));
      expect(adaptador.peticiones.first.queryParameters, {
        'pagina': 1,
        'porPagina': 10,
      });

      final detalle = await repo.obtener('sol 1');
      expect(adaptador.peticiones.last.path, '/solicitudes/sol%201');
      expect(detalle.imagenes.map((i) => i.id), ['i1', 'i2', 'i3']);
      expect(detalle.imagenes.first.caducaEn, isNotNull);
      expect(detalle.imagenes.last.url, isNull);
      expect(detalle.pedido!.estado, EstadoPedido.listo);
      expect(detalle.cotizacion!.sePuedeResponder, isTrue);
    });

    test('respuesta ilegible → RESPUESTA_INVALIDA', () async {
      final repo = SolicitudesRepositoryImpl(
        api((_) async => respuestaJson(200, {'id': 'x', 'estado': 'RARO'})),
      );
      await expectLater(
        repo.obtener('x'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.codigo,
            'codigo',
            'RESPUESTA_INVALIDA',
          ),
        ),
      );
      expect(() => SolicitudModelo.pagina({}), throwsFormatException);
      expect(() => SolicitudModelo.solicitud('x'), throwsFormatException);
      expect(
        () => SolicitudModelo.solicitud({
          ..._solicitud(),
          'imagenes': [1],
        }),
        throwsFormatException,
      );
    });
  });

  group('pedidos [RF-14][RN-02]', () {
    test('listar con filtro de estado y obtener con historial', () async {
      final repo = PedidosRepositoryImpl(
        api((o) async {
          if (o.path == '/pedidos') {
            return respuestaJson(200, {
              'datos': [_pedido()],
              'paginacion': {'pagina': 1, 'total': 1, 'totalPaginas': 1},
            });
          }
          return respuestaJson(
            200,
            _pedido(
              historial: [
                {
                  'estadoAnterior': null,
                  'estadoNuevo': 'PENDIENTE',
                  'comentario': '',
                  'fecha': '2026-12-10T17:00:00.000Z',
                },
                {
                  'estadoAnterior': 'PENDIENTE',
                  'estadoNuevo': 'EN_PROCESO',
                  'comentario': 'Empezamos hoy',
                  'fecha': '2026-12-11T15:00:00.000Z',
                },
              ],
            ),
          );
        }),
      );

      final pagina = await repo.listar(
        pagina: 1,
        estado: EstadoPedido.enProceso,
      );
      expect(adaptador.peticiones.single.queryParameters, {
        'pagina': 1,
        'porPagina': 10,
        'estado': 'EN_PROCESO',
      });
      final p = pagina.datos.single;
      expect(p.precioAcordado.formateado, r'$ 38,63');
      expect(p.fechaEntregaPrevista, DateTime(2027, 1, 14));
      expect(p.duracionEstimadaDias, 5);
      expect(p.historial, isEmpty);
      expect(pagina.hayMas, isFalse);

      await repo.listar(pagina: 1);
      expect(
        adaptador.peticiones.last.queryParameters.containsKey('estado'),
        isFalse,
      );

      final detalle = await repo.obtener('ped-1');
      expect(detalle.historial, hasLength(2));
      expect(detalle.historial.first.estadoAnterior, isNull);
      expect(detalle.historial.first.comentario, isNull);
      expect(detalle.historial.last.estadoAnterior, EstadoPedido.pendiente);
      expect(detalle.historial.last.comentario, 'Empezamos hoy');
    });

    test('lectura defensiva', () {
      expect(() => PedidoModelo.pagina('x'), throwsFormatException);
      expect(() => PedidoModelo.pedido('x'), throwsFormatException);
      expect(() => PedidoModelo.pedido({'id': ''}), throwsFormatException);
      expect(
        () => PedidoModelo.pedido({..._pedido(), 'fechaInicio': '2027-1'}),
        throwsFormatException,
      );
      expect(
        () => PedidoModelo.pedido({
          ..._pedido(),
          'historial': ['x'],
        }),
        throwsFormatException,
      );
      expect(() => EstadoPedido.desdeApi('OTRO'), throwsFormatException);
      expect(PedidoModelo.resumen(null), isNull);
      final sinServicio = PedidoModelo.pedido({
        ..._pedido(),
        'servicio': null,
        'duracionEstimadaDias': null,
      });
      expect(sinServicio.servicioNombre, 'Servicio');
      expect(sinServicio.duracionEstimadaDias, isNull);
    });
  });

  group('validaciones de la solicitud', () {
    final ahora = DateTime(2026, 12, 31, 23, 30);

    test('fecha: obligatoria y desde mañana; máximo dos años', () {
      expect(ValidacionesSolicitud.fechaMinima(ahora), DateTime(2027));
      expect(
        ValidacionesSolicitud.fechaMaxima(ahora),
        DateTime(2026, 12, 31 + 730),
      );
      expect(
        ValidacionesSolicitud.fecha(null, ahora),
        ValidacionesSolicitud.mensajeFecha,
      );
      expect(
        ValidacionesSolicitud.fecha(DateTime(2026, 12, 31), ahora),
        'La fecha deseada debe ser a partir del 01/01/2027.',
      );
      expect(ValidacionesSolicitud.fecha(DateTime(2027), ahora), isNull);
      expect(
        ValidacionesSolicitud.fechaApi(DateTime(2027, 2, 3)),
        '2027-02-03',
      );
    });

    test('descripción de 10 a 2000 caracteres', () {
      expect(ValidacionesSolicitud.descripcion('  '), isNotNull);
      expect(ValidacionesSolicitud.descripcion('corto'), contains('10'));
      expect(ValidacionesSolicitud.descripcion('a' * 2001), contains('2000'));
      expect(ValidacionesSolicitud.descripcion('Mural de la selva'), isNull);
    });
  });

  group('SelectorImagenesPicker', () {
    late _PickerFalso picker;

    setUp(() => picker = _PickerFalso());

    test('galería: varias hasta el máximo, con nombre y bytes', () async {
      when(() => picker.pickMultiImage(limit: 3)).thenAnswer(
        (_) async => [
          XFile.fromData(Uint8List(5), path: '/tmp/cache/f0.jpg'),
          XFile.fromData(Uint8List(6), path: r'C:\fotos\f1.jpg'),
          XFile.fromData(Uint8List(7)),
          XFile.fromData(Uint8List(8)),
        ],
      );
      final elegidas = await SelectorImagenesPicker(picker)
          .elegir(OrigenImagen.galeria, maximo: 3);
      expect(elegidas.map((i) => i.nombre), [
        'f0.jpg',
        'f1.jpg',
        'imagen-3.jpg',
      ]);
      expect(elegidas.first.tamano, 5);
    });

    test('galería con un solo hueco y cámara usan pickImage', () async {
      when(() => picker.pickImage(source: ImageSource.gallery))
          .thenAnswer((_) async => XFile.fromData(Uint8List(3), path: 'g.jpg'));
      when(() => picker.pickImage(source: ImageSource.camera))
          .thenAnswer((_) async => null);
      final selector = SelectorImagenesPicker(picker);

      final una = await selector.elegir(OrigenImagen.galeria, maximo: 1);
      expect(una.single.nombre, 'g.jpg');
      expect(await selector.elegir(OrigenImagen.camara), isEmpty);
    });
  });
}
