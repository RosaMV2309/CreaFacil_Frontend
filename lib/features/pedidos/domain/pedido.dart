import '../../catalogo/domain/precio.dart';
import '../../pagos/domain/pago.dart' show EstadoAnticipo, ResumenPagos;

export '../../catalogo/domain/precio.dart';
export '../../pagos/domain/pago.dart'
    show EstadoAnticipo, EstadoSaldo, ResumenPagos;

/// Estados de un pedido tal como los envía el servidor [RF-13][RF-14].
///
/// La app no decide transiciones: solo muestra el estado que guarda la API.
enum EstadoPedido {
  pendiente('PENDIENTE', 'Pendiente'),
  enProceso('EN_PROCESO', 'En proceso'),
  listo('LISTO', 'Listo'),
  entregado('ENTREGADO', 'Entregado'),
  cancelado('CANCELADO', 'Cancelado');

  const EstadoPedido(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  /// Lanza [FormatException] si el estado no es uno del contrato.
  static EstadoPedido desdeApi(Object? valor) => values.firstWhere(
    (e) => e.valorApi == valor,
    orElse: () => throw FormatException('Estado de pedido no válido: $valor'),
  );
}

/// Resumen `{ id, estado }` del pedido enlazado a una solicitud o cotización.
class ResumenPedido {
  const ResumenPedido({required this.id, required this.estado});

  final String id;
  final EstadoPedido estado;
}

/// Un cambio del historial visible para la clienta (sin quién lo hizo).
class CambioPedido {
  const CambioPedido({
    required this.estadoNuevo,
    required this.fecha,
    this.estadoAnterior,
    this.comentario,
  });

  final EstadoPedido? estadoAnterior;
  final EstadoPedido estadoNuevo;
  final String? comentario;
  final DateTime fecha;
}

/// Pedido de la clienta (vista de cliente: sin notas internas) [RF-14].
class PedidoCliente {
  const PedidoCliente({
    required this.id,
    required this.estado,
    required this.servicioNombre,
    required this.precioAcordado,
    required this.fechaInicio,
    required this.fechaEntregaPrevista,
    required this.creadoEn,
    this.duracionEstimadaDias,
    this.solicitudId,
    this.cotizacionId,
    this.entregadoEn,
    this.historial = const [],
    this.pagos,
    this.ocupaAgenda = false,
    this.anticipoVenceEn,
    this.anticipoVencido = false,
  });

  final String id;
  final EstadoPedido estado;
  final String servicioNombre;

  /// RN-02: precio guardado por el servidor al crear el pedido.
  final Precio precioAcordado;

  /// Días `AAAA-MM-DD` (sin hora).
  final DateTime fechaInicio;
  final DateTime fechaEntregaPrevista;
  final int? duracionEstimadaDias;
  final String? solicitudId;
  final String? cotizacionId;
  final DateTime? entregadoEn;
  final DateTime creadoEn;

  /// Solo en el detalle; vacío en el listado.
  final List<CambioPedido> historial;

  /// Anticipo, saldo y lo pagado, calculados por el servidor (`null` si la
  /// API aún no los envía).
  final ResumenPagos? pagos;

  /// RN-06 (propuesta): la fecha se reserva al confirmarse el anticipo.
  final bool ocupaAgenda;
  final DateTime? anticipoVenceEn;

  /// Solo aviso: el servidor no cancela nada por el plazo.
  final bool anticipoVencido;

  bool get _vigente => estado != EstadoPedido.cancelado;

  /// `true` si no se alcanzó el mínimo confirmado y el pedido sigue vigente
  /// (lo dice el booleano `anticipoConfirmado` del servidor).
  bool get anticipoPendiente =>
      _vigente && pagos != null && !pagos!.anticipoConfirmado;

  /// Saldo que queda tras asegurar el pedido (`null` si no hay o si aún no
  /// se alcanzó el mínimo).
  Precio? get saldoPorPagar {
    final r = pagos;
    final saldo = r?.saldoPendiente;
    if (r == null || saldo == null || !_vigente || !r.anticipoConfirmado) {
      return null;
    }
    return saldo.centavos > 0 ? saldo : null;
  }

  /// `true` si el servidor admite otro abono (con un servidor anterior: si
  /// el anticipo está pendiente).
  bool get puedeAbonar {
    final r = pagos;
    if (!_vigente || r == null) {
      return false;
    }
    return r.maximoPermitido == null
        ? r.estadoAnticipo == EstadoAnticipo.pendiente
        : r.quedaPorAbonar;
  }
}

/// Página de `GET /pedidos`.
class PaginaPedidos {
  const PaginaPedidos({
    required this.datos,
    required this.pagina,
    required this.totalPaginas,
    required this.total,
  });

  final List<PedidoCliente> datos;
  final int pagina;
  final int totalPaginas;
  final int total;

  bool get hayMas => pagina < totalPaginas;
}

/// Contrato de «Mis pedidos» (rutas de CLIENTE de `/pedidos`).
abstract interface class PedidosRepository {
  /// `GET /pedidos?estado&pagina&porPagina`: solo los suyos (RN-05).
  Future<PaginaPedidos> listar({
    required int pagina,
    int porPagina,
    EstadoPedido? estado,
  });

  /// `GET /pedidos/:id` con su historial; ajeno → 404 (RN-05).
  Future<PedidoCliente> obtener(String id);
}
