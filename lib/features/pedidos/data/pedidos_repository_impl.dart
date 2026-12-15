import '../../../core/network/red.dart';
import '../../pagos/data/pagos_repository_impl.dart';
import '../domain/pedido.dart';

/// Acceso a «Mis pedidos» (`/pedidos`, sesión de CLIENTE) [RF-14][RN-05].
class PedidosRepositoryImpl implements PedidosRepository {
  const PedidosRepositoryImpl(this._api);

  final ApiClient _api;

  static const porPaginaDefecto = 10;

  @override
  Future<PaginaPedidos> listar({
    required int pagina,
    int porPagina = porPaginaDefecto,
    EstadoPedido? estado,
  }) async {
    final respuesta = await _api.get(
      '/pedidos',
      consulta: {
        'pagina': pagina,
        'porPagina': porPagina,
        'estado': ?estado?.valorApi,
      },
    );
    return leerRespuesta(() => PedidoModelo.pagina(respuesta.data));
  }

  @override
  Future<PedidoCliente> obtener(String id) async {
    final respuesta = await _api.get('/pedidos/${Uri.encodeComponent(id)}');
    return leerRespuesta(() => PedidoModelo.pedido(respuesta.data));
  }
}

/// Convierte un fallo de lectura en un [ApiException] con mensaje claro.
T leerRespuesta<T>(T Function() leer) {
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

/// Lectura de la vista de cliente de `pedidos.service.ts`.
abstract final class PedidoModelo {
  static PaginaPedidos pagina(Object? json) {
    if (json is! Map || json['datos'] is! List) {
      throw const FormatException('Falta la lista de pedidos.');
    }
    final paginacion = json['paginacion'];
    final datos = (json['datos'] as List).map(pedido).toList();
    int entero(String clave, int defecto) {
      final valor = paginacion is Map ? paginacion[clave] : null;
      return valor is int ? valor : defecto;
    }

    return PaginaPedidos(
      datos: datos,
      pagina: entero('pagina', 1),
      totalPaginas: entero('totalPaginas', 1),
      total: entero('total', datos.length),
    );
  }

  static PedidoCliente pedido(Object? json) {
    if (json is! Map) {
      throw const FormatException('Falta el pedido.');
    }
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Falta el id.');
    }
    final servicio = json['servicio'];
    final duracion = json['duracionEstimadaDias'];
    final historial = json['historial'];
    return PedidoCliente(
      id: id,
      estado: EstadoPedido.desdeApi(json['estado']),
      servicioNombre: servicio is Map && servicio['nombre'] is String
          ? servicio['nombre'] as String
          : 'Servicio',
      precioAcordado: Precio.desdeApi(json['precioAcordado']),
      fechaInicio: dia(json['fechaInicio']),
      fechaEntregaPrevista: dia(json['fechaEntregaPrevista']),
      duracionEstimadaDias: duracion is int ? duracion : null,
      solicitudId: texto(json['solicitudId']),
      cotizacionId: texto(json['cotizacionId']),
      entregadoEn: instante(json['entregadoEn']),
      creadoEn: instante(json['creadoEn']) ?? DateTime.now(),
      historial: historial is List
          ? [for (final c in historial) _cambio(c)]
          : const [],
      pagos: PagosModelo.resumen(json['pagos']),
      ocupaAgenda: json['ocupaAgenda'] == true,
      anticipoVenceEn: instante(json['anticipoVenceEn']),
      anticipoVencido: json['anticipoVencido'] == true,
    );
  }

  /// `{ id, estado }` o `null`.
  static ResumenPedido? resumen(Object? json) {
    if (json is! Map || json['id'] is! String) {
      return null;
    }
    return ResumenPedido(
      id: json['id'] as String,
      estado: EstadoPedido.desdeApi(json['estado']),
    );
  }

  static CambioPedido _cambio(Object? json) {
    if (json is! Map) {
      throw const FormatException('Cambio de estado no válido.');
    }
    final anterior = json['estadoAnterior'];
    return CambioPedido(
      estadoAnterior: anterior == null ? null : EstadoPedido.desdeApi(anterior),
      estadoNuevo: EstadoPedido.desdeApi(json['estadoNuevo']),
      comentario: texto(json['comentario']),
      fecha: instante(json['fecha']) ?? DateTime.now(),
    );
  }

  /// Día `AAAA-MM-DD` como fecha local sin hora.
  static DateTime dia(Object? valor) {
    final partes = valor is String ? valor.split('-') : const <String>[];
    final numeros = partes.map(int.tryParse).toList();
    if (numeros.length != 3 || numeros.contains(null)) {
      throw FormatException('Fecha no válida: $valor');
    }
    return DateTime(numeros[0]!, numeros[1]!, numeros[2]!);
  }

  static String? texto(Object? valor) =>
      valor is String && valor.trim().isNotEmpty ? valor : null;

  static DateTime? instante(Object? valor) =>
      valor is String ? DateTime.tryParse(valor)?.toLocal() : null;
}
