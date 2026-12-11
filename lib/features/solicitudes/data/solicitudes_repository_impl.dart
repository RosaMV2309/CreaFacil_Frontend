import 'package:dio/dio.dart';

import '../../../core/network/red.dart';
import '../../cotizacion/data/mis_cotizaciones_repository_impl.dart';
import '../../pedidos/data/pedidos_repository_impl.dart';
import '../domain/solicitud.dart';

/// Acceso a las solicitudes de la clienta (`/solicitudes`) [RF-10][RF-14].
class SolicitudesRepositoryImpl implements SolicitudesRepository {
  const SolicitudesRepositoryImpl(this._api);

  final ApiClient _api;

  static const porPaginaDefecto = 10;
  static const campoImagenes = 'imagenes';

  /// Cuerpo multipart: campos de texto e imágenes en «imagenes».
  static FormData formulario(DatosSolicitud datos) {
    final formulario = FormData()..fields.addAll(datos.campos());
    for (final imagen in datos.imagenes) {
      formulario.files.add(
        MapEntry(
          campoImagenes,
          MultipartFile.fromBytes(imagen.bytes, filename: imagen.nombre),
        ),
      );
    }
    return formulario;
  }

  @override
  Future<Solicitud> crear(DatosSolicitud datos) async {
    final respuesta = await _api.post('/solicitudes', datos: formulario(datos));
    return leerRespuesta(() => SolicitudModelo.solicitud(respuesta.data));
  }

  @override
  Future<PaginaSolicitudes> listar({
    required int pagina,
    int porPagina = porPaginaDefecto,
  }) async {
    final respuesta = await _api.get(
      '/solicitudes',
      consulta: {'pagina': pagina, 'porPagina': porPagina},
    );
    return leerRespuesta(() => SolicitudModelo.pagina(respuesta.data));
  }

  @override
  Future<Solicitud> obtener(String id) async {
    final respuesta = await _api.get('/solicitudes/${Uri.encodeComponent(id)}');
    return leerRespuesta(() => SolicitudModelo.solicitud(respuesta.data));
  }
}

/// Lectura de la vista de cliente de `solicitudes.service.ts`.
abstract final class SolicitudModelo {
  static PaginaSolicitudes pagina(Object? json) {
    if (json is! Map || json['datos'] is! List) {
      throw const FormatException('Falta la lista de solicitudes.');
    }
    final paginacion = json['paginacion'];
    final datos = (json['datos'] as List).map(solicitud).toList();
    int entero(String clave, int defecto) {
      final valor = paginacion is Map ? paginacion[clave] : null;
      return valor is int ? valor : defecto;
    }

    return PaginaSolicitudes(
      datos: datos,
      pagina: entero('pagina', 1),
      totalPaginas: entero('totalPaginas', 1),
      total: entero('total', datos.length),
    );
  }

  static Solicitud solicitud(Object? json) {
    if (json is! Map) {
      throw const FormatException('Falta la solicitud.');
    }
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Falta el id.');
    }
    final servicio = json['servicio'];
    final cotizacion = json['cotizacion'];
    final imagenes = json['imagenes'];
    final total = json['totalImagenes'];
    final lista = imagenes is List
        ? ([for (final i in imagenes) _imagen(i)]
            ..sort((a, b) => a.orden.compareTo(b.orden)))
        : const <ImagenSolicitud>[];
    return Solicitud(
      id: id,
      servicioId: servicio is Map && servicio['id'] is String
          ? servicio['id'] as String
          : null,
      servicioNombre: servicio is Map && servicio['nombre'] is String
          ? servicio['nombre'] as String
          : 'Servicio',
      descripcion: PedidoModelo.texto(json['descripcion']) ?? '',
      fechaDeseada: PedidoModelo.dia(json['fechaDeseada']),
      estado: EstadoCotizacion.desdeApi(json['estado']),
      totalImagenes: total is int ? total : lista.length,
      origenCotizacion: _origen(json['origenCotizacion']),
      creadaEn: PedidoModelo.instante(json['creadaEn']) ?? DateTime.now(),
      // La vista de la cotización es la misma de «Mis cotizaciones».
      cotizacion: cotizacion is Map
          ? MisCotizacionesModelo.cotizacion(cotizacion)
          : null,
      imagenes: lista,
      pedido: PedidoModelo.resumen(json['pedido']),
    );
  }

  static ImagenSolicitud _imagen(Object? json) {
    if (json is! Map || json['id'] is! String) {
      throw const FormatException('Imagen no válida.');
    }
    final orden = json['orden'];
    return ImagenSolicitud(
      id: json['id'] as String,
      orden: orden is int ? orden : 0,
      url: PedidoModelo.texto(json['url']),
      caducaEn: PedidoModelo.instante(json['caducaEn']),
    );
  }

  static OrigenCotizacion? _origen(Object? valor) {
    for (final o in OrigenCotizacion.values) {
      if (o.valorApi == valor) {
        return o;
      }
    }
    return null;
  }
}
