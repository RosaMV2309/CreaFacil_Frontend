import '../../catalogo/domain/precio.dart';
import '../../solicitudes/domain/solicitud.dart' show ImagenReferencia;

export '../../catalogo/domain/precio.dart';
export '../../solicitudes/domain/solicitud.dart' show ImagenReferencia;

/// Lee un valor de un enum del contrato o lanza [FormatException].
T _desdeApi<T extends Enum>(
  List<T> valores,
  String Function(T) api,
  Object? v,
) => valores.firstWhere(
  (e) => api(e) == v,
  orElse: () => throw FormatException('Valor no válido: $v'),
);

/// Estado del anticipo de un pedido (lo decide el servidor) [RN-02].
enum EstadoAnticipo {
  pendiente('PENDIENTE', 'Pendiente'),
  enRevision('EN_REVISION', 'En revisión'),
  confirmado('CONFIRMADO', 'Confirmado'),
  noAplica('NO_APLICA', 'No aplica');

  const EstadoAnticipo(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoAnticipo desdeApi(Object? v) =>
      _desdeApi(values, (e) => e.valorApi, v);
}

/// Estado del saldo (pago final al entregar).
enum EstadoSaldo {
  pendiente('PENDIENTE', 'Pendiente'),
  pagado('PAGADO', 'Pagado'),
  noAplica('NO_APLICA', 'No aplica');

  const EstadoSaldo(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoSaldo desdeApi(Object? v) =>
      _desdeApi(values, (e) => e.valorApi, v);
}

/// Estado de un pago registrado.
enum EstadoPago {
  pendienteRevision('PENDIENTE_REVISION', 'En revisión'),
  confirmado('CONFIRMADO', 'Confirmado'),
  rechazado('RECHAZADO', 'Rechazado');

  const EstadoPago(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoPago desdeApi(Object? v) =>
      _desdeApi(values, (e) => e.valorApi, v);
}

enum TipoPago {
  anticipo('ANTICIPO', 'Anticipo'),
  saldo('SALDO', 'Saldo'),

  /// Desde la 4.8a todo pago nuevo es un abono (los anteriores cuentan igual).
  abono('ABONO', 'Abono');

  const TipoPago(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoPago desdeApi(Object? v) =>
      _desdeApi(values, (e) => e.valorApi, v);
}

enum MetodoPago {
  transferencia('TRANSFERENCIA', 'Transferencia'),
  efectivo('EFECTIVO', 'Efectivo');

  const MetodoPago(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static MetodoPago desdeApi(Object? v) =>
      _desdeApi(values, (e) => e.valorApi, v);
}

enum TipoCuenta {
  ahorros('AHORROS', 'Ahorros'),
  corriente('CORRIENTE', 'Corriente');

  const TipoCuenta(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoCuenta desdeApi(Object? v) =>
      _desdeApi(values, (e) => e.valorApi, v);
}

/// Bloque `pagos` de las vistas de pedido. Todos los montos los calcula el
/// servidor; la app solo les da formato.
class ResumenPagos {
  const ResumenPagos({
    required this.porcentajeAnticipo,
    required this.anticipo,
    required this.saldo,
    required this.estadoAnticipo,
    required this.estadoSaldo,
    required this.anticipoConfirmado,
    required this.saldoPagado,
    required this.totalPagado,
    Precio? minimo,
    this.totalEnRevision,
    this.saldoPendiente,
    this.maximoPermitido,
    this.faltaParaMinimo,
  }) : minimo = minimo ?? anticipo;

  final int porcentajeAnticipo;

  /// Mínimo para asegurar el pedido (igual que [minimo]).
  final Precio anticipo;
  final Precio saldo;

  // --- Abonos (4.8a). `null` si el servidor es anterior y no los envía. ---

  /// Mínimo confirmado para asegurar el pedido y reservar la fecha (RN-06).
  final Precio minimo;

  /// Suma de los abonos en revisión.
  final Precio? totalEnRevision;

  /// Precio − confirmados: lo que aún se debe.
  final Precio? saldoPendiente;

  /// El mayor abono que admite ahora el servidor (cuenta lo que está en
  /// revisión).
  final Precio? maximoPermitido;

  /// Lo que falta CONFIRMAR para llegar al mínimo.
  final Precio? faltaParaMinimo;

  /// Lo que falta para el mínimo sin contar lo que ya está en revisión
  /// (`null` si ya está cubierto o el servidor no lo envía). Solo combina
  /// valores del servidor para rellenar el formulario; el servidor decide.
  Precio? get _minimoSinCubrir {
    final falta = faltaParaMinimo;
    if (falta == null) {
      return null;
    }
    final resto = falta.centavos - (totalEnRevision?.centavos ?? 0);
    return resto > 0 ? Precio.centavos(resto) : null;
  }

  /// Monto del botón «Pagar el mínimo»: `null` si ya se cubrió o si coincide
  /// con el máximo (entonces basta «Pagar el total»).
  Precio? get montoParaMinimo {
    final sinCubrir = _minimoSinCubrir;
    final maximo = maximoPermitido;
    if (sinCubrir == null || maximo == null) {
      return null;
    }
    return sinCubrir.centavos < maximo.centavos ? sinCubrir : null;
  }

  /// `true` si con [monto] (y lo ya en revisión) no se completa el mínimo.
  bool esParcial(Precio monto) {
    final sinCubrir = _minimoSinCubrir;
    return sinCubrir != null && monto.centavos < sinCubrir.centavos;
  }

  /// `true` si queda algo por abonar según el servidor.
  bool get quedaPorAbonar => (maximoPermitido?.centavos ?? 0) > 0;
  final EstadoAnticipo estadoAnticipo;
  final EstadoSaldo estadoSaldo;

  /// `true` si el anticipo está confirmado o no aplica (el servidor lo envía
  /// como booleano, no como monto).
  final bool anticipoConfirmado;

  /// `true` si el saldo está pagado o no aplica (booleano del servidor).
  final bool saldoPagado;
  final Precio totalPagado;
}

/// Cuenta del negocio para transferir (solo al cliente dueño que debe algo).
class CuentaBancaria {
  const CuentaBancaria({
    required this.banco,
    required this.tipoCuenta,
    required this.numeroCuenta,
    required this.titular,
    required this.cedulaTitular,
  });

  final String banco;
  final TipoCuenta tipoCuenta;
  final String numeroCuenta;
  final String titular;
  final String cedulaTitular;
}

/// Un pago del pedido tal como lo ve la clienta (sin datos internos).
class PagoRegistrado {
  const PagoRegistrado({
    required this.id,
    required this.tipo,
    required this.metodo,
    required this.monto,
    required this.estado,
    required this.fechaPago,
    required this.creadoEn,
    this.referencia,
    this.motivoRechazo,
    this.tieneComprobante = false,
    this.revisadoEn,
  });

  final String id;
  final TipoPago tipo;
  final MetodoPago metodo;
  final Precio monto;
  final EstadoPago estado;
  final String? referencia;
  final DateTime fechaPago;
  final String? motivoRechazo;
  final bool tieneComprobante;
  final DateTime creadoEn;
  final DateTime? revisadoEn;
}

/// `GET /pedidos/:id/pago`: lo que la clienta debe y cómo pagarlo.
class PagoPedido {
  const PagoPedido({
    required this.pedidoId,
    required this.estadoPedido,
    required this.precioAcordado,
    required this.resumen,
    required this.ocupaAgenda,
    required this.anticipoVencido,
    required this.puedeSubirComprobante,
    this.plazoAnticipoHoras,
    this.anticipoVenceEn,
    this.politicaDevolucion,
    this.cuenta,
    this.mensajeCuenta,
    this.pagos = const [],
  });

  final String pedidoId;
  final String estadoPedido;
  final Precio precioAcordado;
  final ResumenPagos resumen;
  final bool ocupaAgenda;
  final int? plazoAnticipoHoras;
  final DateTime? anticipoVenceEn;
  final bool anticipoVencido;
  final String? politicaDevolucion;

  /// El servidor decide si se puede subir otro abono (queda algo por pagar).
  final bool puedeSubirComprobante;
  final CuentaBancaria? cuenta;
  final String? mensajeCuenta;
  final List<PagoRegistrado> pagos;
}

/// Enlace temporal de un comprobante privado (RN-05).
class EnlaceComprobante {
  const EnlaceComprobante({this.url, this.caducaEn});

  /// `null` si el servidor no pudo generar el enlace en este momento.
  final String? url;
  final DateTime? caducaEn;
}

/// Datos del formulario «Subir comprobante».
class DatosComprobante {
  const DatosComprobante({
    required this.referencia,
    required this.fechaPago,
    required this.comprobante,
    this.monto,
  });

  final String referencia;
  final DateTime fechaPago;
  final ImagenReferencia comprobante;

  /// Monto a transferir. `null` solo con un servidor anterior a los abonos
  /// (entonces el servidor usa lo que falta para el mínimo).
  final Precio? monto;

  /// Fecha `AAAA-MM-DD`.
  String get fechaApi =>
      '${fechaPago.year.toString().padLeft(4, '0')}-'
      '${fechaPago.month.toString().padLeft(2, '0')}-'
      '${fechaPago.day.toString().padLeft(2, '0')}';
}

/// Validaciones del formulario (las mismas reglas que el servidor, que
/// vuelve a validar todo).
abstract final class ValidacionesPago {
  static const maximoMb = 10;
  static const maximoBytes = maximoMb * 1024 * 1024;
  static const diasAtras = 365;

  static const avisoComprobante =
      'Una imagen de hasta $maximoMb MB; se ajusta sola y se quita la '
      'ubicación.';
  static const mensajeSinComprobante = 'Adjunta la imagen del comprobante.';
  static const mensajeSinReferencia =
      'Escribe el número de referencia de la transferencia.';
  static const mensajeReferencia =
      'La referencia debe tener entre 4 y 30 letras o números (los espacios '
      'y guiones no cuentan).';
  static const mensajeSinFecha = 'Elige la fecha del pago.';
  static const mensajeFechaFutura = 'La fecha del pago no puede ser futura.';
  static const mensajeFechaAntigua =
      'La fecha del pago no puede ser de hace más de un año.';

  static String mensajeTamano(String nombre) =>
      'La imagen «$nombre» pesa más de $maximoMb MB.';

  static const mensajeSinMonto = 'Escribe el monto a transferir.';
  static const mensajeComaMonto =
      'Usa el punto como separador decimal (por ejemplo, 12.50).';
  static const mensajeFormatoMonto =
      'Escribe un monto válido con hasta 2 decimales, por ejemplo 12.50.';
  static const mensajeMontoCero = 'El monto debe ser mayor que 0.';

  static String mensajeTope(Precio maximo) =>
      'El monto no puede superar ${maximo.formateado}: es lo que puedes abonar '
      'ahora.';

  static String textoParcial(Precio minimo) =>
      'Se registrará como abono parcial: tu pedido se asegura al completar '
      '${minimo.formateado} confirmados.';

  /// Monto del abono: obligatorio, > 0, 2 decimales y ≤ [maximo] (el tope
  /// que envía el servidor, que vuelve a comprobarlo).
  static String? monto(String? valor, Precio maximo) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) {
      return mensajeSinMonto;
    }
    if (texto.contains(',')) {
      return mensajeComaMonto;
    }
    final precio = Precio.intentar(texto);
    if (precio == null) {
      return mensajeFormatoMonto;
    }
    if (precio.centavos <= 0) {
      return mensajeMontoCero;
    }
    if (precio.centavos > maximo.centavos) {
      return mensajeTope(maximo);
    }
    return null;
  }

  static String? referencia(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) {
      return mensajeSinReferencia;
    }
    final limpia = texto.replaceAll(RegExp(r'[\s-]'), '');
    if (!RegExp(r'^[A-Za-z0-9]{4,30}$').hasMatch(limpia)) {
      return mensajeReferencia;
    }
    return null;
  }

  static DateTime hoy(DateTime ahora) =>
      DateTime(ahora.year, ahora.month, ahora.day);

  static DateTime fechaMinima(DateTime ahora) =>
      hoy(ahora).subtract(const Duration(days: diasAtras));

  static String? fecha(DateTime? valor, DateTime ahora) {
    if (valor == null) {
      return mensajeSinFecha;
    }
    final dia = DateTime(valor.year, valor.month, valor.day);
    if (dia.isAfter(hoy(ahora))) {
      return mensajeFechaFutura;
    }
    if (dia.isBefore(fechaMinima(ahora))) {
      return mensajeFechaAntigua;
    }
    return null;
  }
}

/// Contrato de pagos del cliente (`/pedidos/:id/pago…`) [RN-05].
abstract interface class PagosRepository {
  /// `GET /pedidos/:id/pago` (ajeno → 404).
  Future<PagoPedido> obtener(String pedidoId);

  /// `POST /pedidos/:id/pagos` (multipart) → la misma vista actualizada.
  Future<PagoPedido> subirComprobante(String pedidoId, DatosComprobante datos);

  /// `GET /pedidos/:id/pagos/:pagoId/comprobante` → enlace temporal.
  Future<EnlaceComprobante> enlaceComprobante(String pedidoId, String pagoId);
}
