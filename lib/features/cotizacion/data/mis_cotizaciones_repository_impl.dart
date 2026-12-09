import '../../../core/network/red.dart';
import '../domain/mis_cotizaciones.dart';

/// Acceso a «Mis cotizaciones» (`/cotizaciones`, sesión de CLIENTE)
/// [RF-09][RF-12][RN-05].
class MisCotizacionesRepositoryImpl implements MisCotizacionesRepository {
  const MisCotizacionesRepositoryImpl(this._api);

  final ApiClient _api;

  static const porPaginaDefecto = 10;

  @override
  Future<PaginaCotizaciones> listar({
    required int pagina,
    int porPagina = porPaginaDefecto,
  }) async {
    final respuesta = await _api.get(
      '/cotizaciones',
      consulta: {'pagina': pagina, 'porPagina': porPagina},
    );
    return _leer(() => MisCotizacionesModelo.pagina(respuesta.data));
  }

  @override
  Future<CotizacionCliente> obtener(String id) async {
    final respuesta = await _api.get(
      '/cotizaciones/${Uri.encodeComponent(id)}',
    );
    return _leer(() => MisCotizacionesModelo.cotizacion(respuesta.data));
  }

  @override
  Future<CotizacionCliente> aceptar(String id) => _responder(id, 'aceptar');

  @override
  Future<CotizacionCliente> rechazar(String id) => _responder(id, 'rechazar');

  Future<CotizacionCliente> _responder(String id, String accion) async {
    final respuesta = await _api.patch(
      '/cotizaciones/${Uri.encodeComponent(id)}/$accion',
    );
    return _leer(() => MisCotizacionesModelo.cotizacion(respuesta.data));
  }

  T _leer<T>(T Function() leer) {
    try {
      return leer();
    } on FormatException {
      throw const ApiException(
        tipo: TipoErrorApi.desconocido,
        codigo: 'RESPUESTA_INVALIDA',
        mensaje: 'El servidor respondió con datos que no se pueden leer.',
      );
    }
  }
}

/// Lectura de la vista de cliente de `cotizaciones.service.ts`.
abstract final class MisCotizacionesModelo {
  static PaginaCotizaciones pagina(Object? json) {
    if (json is! Map || json['datos'] is! List) {
      throw const FormatException('Falta la lista de cotizaciones.');
    }
    final paginacion = json['paginacion'];
    final datos = (json['datos'] as List).map(cotizacion).toList();
    int entero(String clave, int defecto) {
      final valor = paginacion is Map ? paginacion[clave] : null;
      return valor is int ? valor : defecto;
    }

    return PaginaCotizaciones(
      datos: datos,
      pagina: entero('pagina', 1),
      totalPaginas: entero('totalPaginas', 1),
      total: entero('total', datos.length),
    );
  }

  static CotizacionCliente cotizacion(Object? json) {
    final raiz = json is Map && json['cotizacion'] is Map
        ? json['cotizacion']
        : json;
    if (raiz is! Map) {
      throw const FormatException('Falta la cotización.');
    }
    final id = raiz['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Falta el id.');
    }
    final servicio = raiz['servicio'];
    final cantidad = raiz['cantidad'];
    final precioFinal = raiz['precioFinal'];
    return CotizacionCliente(
      id: id,
      servicioId: servicio is Map && servicio['id'] is String
          ? servicio['id'] as String
          : '',
      servicioNombre: servicio is Map && servicio['nombre'] is String
          ? servicio['nombre'] as String
          : 'Servicio',
      complejidad: _complejidad(raiz['complejidad']),
      cantidad: cantidad is int ? cantidad : 1,
      anchoCm: _texto(raiz['anchoCm']),
      altoCm: _texto(raiz['altoCm']),
      detallesDiseno: _texto(raiz['detallesDiseno']) ?? '',
      estado: EstadoCotizacion.desdeApi(raiz['estado']),
      esEstimada: raiz['esEstimada'] != false,
      valorEstimado: Precio.desdeApi(raiz['valorEstimado']),
      precioFinal: precioFinal == null ? null : Precio.desdeApi(precioFinal),
      observacionesAdmin: _texto(raiz['observacionesAdmin']),
      creadaEn: _fecha(raiz['creadaEn']) ?? DateTime.now(),
      enviadaEn: _fecha(raiz['enviadaEn']),
      respondidaEn: _fecha(raiz['respondidaEn']),
    );
  }

  static Complejidad? _complejidad(Object? valor) {
    for (final c in Complejidad.values) {
      if (c.valorApi == valor) {
        return c;
      }
    }
    return null;
  }

  static String? _texto(Object? valor) =>
      valor is String && valor.trim().isNotEmpty ? valor : null;

  static DateTime? _fecha(Object? valor) =>
      valor is String ? DateTime.tryParse(valor)?.toLocal() : null;
}
