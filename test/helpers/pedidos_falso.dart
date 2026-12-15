import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/pedidos/domain/pedido.dart';
import 'package:creafacil_app/features/pedidos/presentation/pedidos_providers.dart';
import 'package:flutter_riverpod/misc.dart';

import 'sesion_falsa.dart';

/// Pedido de prueba (vista de cliente).
PedidoCliente pedidoPrueba({
  String id = 'ped-1',
  EstadoPedido estado = EstadoPedido.pendiente,
  String servicio = 'Piñata de números',
  int precioCentavos = 4960,
  List<CambioPedido> historial = const [],
  String? solicitudId = 'sol-1',
  ResumenPagos? pagos,
  bool ocupaAgenda = false,
  DateTime? anticipoVenceEn,
  bool anticipoVencido = false,
}) => PedidoCliente(
  pagos: pagos,
  ocupaAgenda: ocupaAgenda,
  anticipoVenceEn: anticipoVenceEn,
  anticipoVencido: anticipoVencido,
  id: id,
  estado: estado,
  servicioNombre: servicio,
  precioAcordado: Precio.centavos(precioCentavos),
  fechaInicio: DateTime(2026, 12, 15),
  fechaEntregaPrevista: DateTime(2026, 12, 18),
  duracionEstimadaDias: 3,
  creadoEn: DateTime(2026, 12, 10, 9),
  solicitudId: solicitudId,
  historial: historial,
);

/// Repositorio de pedidos en memoria: filtra por estado y pagina como el
/// servidor.
class RepositorioPedidosFalso implements PedidosRepository {
  RepositorioPedidosFalso([List<PedidoCliente>? iniciales])
    : pedidos = [...?iniciales];

  final List<PedidoCliente> pedidos;
  final llamadas = <String>[];
  ApiException? error;
  int? paginaConError;

  @override
  Future<PaginaPedidos> listar({
    required int pagina,
    int porPagina = 10,
    EstadoPedido? estado,
  }) async {
    llamadas.add('listar:$pagina:${estado?.valorApi ?? 'todos'}');
    if (error != null) {
      throw error!;
    }
    if (paginaConError == pagina) {
      throw errorApi(500, 'ERROR_INTERNO', 'Error interno del servidor.');
    }
    final filtrados = pedidos
        .where((p) => estado == null || p.estado == estado)
        .toList();
    return PaginaPedidos(
      datos: filtrados.skip((pagina - 1) * porPagina).take(porPagina).toList(),
      pagina: pagina,
      total: filtrados.length,
      totalPaginas: (filtrados.length / porPagina).ceil(),
    );
  }

  @override
  Future<PedidoCliente> obtener(String id) async {
    llamadas.add('obtener:$id');
    if (error != null) {
      throw error!;
    }
    return pedidos.firstWhere(
      (p) => p.id == id,
      orElse: () =>
          throw errorApi(404, 'NO_ENCONTRADO', 'El pedido no existe.'),
    );
  }
}

List<Override> pedidosSimulados(RepositorioPedidosFalso repositorio) => [
  pedidosRepositoryProvider.overrideWithValue(repositorio),
];
