import 'cotizacion.dart';

export 'cotizacion.dart';

/// Cotización de la clienta tal como la devuelve el servidor, SIN desglose
/// [RF-09][RN-01][RN-05].
///
/// La app no calcula nada: muestra el `valorEstimado` y, si la
/// administradora lo confirmó, el `precioFinal`.
class CotizacionCliente {
  const CotizacionCliente({
    required this.id,
    required this.servicioId,
    required this.servicioNombre,
    required this.complejidad,
    required this.cantidad,
    required this.detallesDiseno,
    required this.estado,
    required this.esEstimada,
    required this.valorEstimado,
    required this.creadaEn,
    this.anchoCm,
    this.altoCm,
    this.precioFinal,
    this.observacionesAdmin,
    this.enviadaEn,
    this.respondidaEn,
  });

  final String id;
  final String servicioId;
  final String servicioNombre;
  final Complejidad? complejidad;
  final int cantidad;

  /// Medidas en cm como las envía el servidor (`"120.50"`) o `null`.
  final String? anchoCm;
  final String? altoCm;
  final String detallesDiseno;
  final EstadoCotizacion estado;

  /// RN-01: `true` hasta que la administradora confirma un precio final.
  final bool esEstimada;
  final Precio valorEstimado;
  final Precio? precioFinal;
  final String? observacionesAdmin;
  final DateTime creadaEn;
  final DateTime? enviadaEn;
  final DateTime? respondidaEn;

  /// Solo una cotización enviada se puede aceptar o rechazar (el servidor
  /// lo vuelve a comprobar y responde 409 si no) [RF-12].
  bool get sePuedeResponder => estado == EstadoCotizacion.enviada;
}

/// Página de resultados de `GET /cotizaciones`.
class PaginaCotizaciones {
  const PaginaCotizaciones({
    required this.datos,
    required this.pagina,
    required this.totalPaginas,
    required this.total,
  });

  final List<CotizacionCliente> datos;
  final int pagina;
  final int totalPaginas;
  final int total;

  bool get hayMas => pagina < totalPaginas;
}

/// Contrato de «Mis cotizaciones» (rutas de CLIENTE de `/cotizaciones`).
abstract interface class MisCotizacionesRepository {
  /// `GET /cotizaciones?pagina&porPagina`: solo las de la clienta (RN-05).
  Future<PaginaCotizaciones> listar({required int pagina, int porPagina});

  /// `GET /cotizaciones/:id`: 404 si no existe o es ajena (RN-05).
  Future<CotizacionCliente> obtener(String id);

  /// `PATCH /cotizaciones/:id/aceptar`: solo desde ENVIADA (409 si no).
  Future<CotizacionCliente> aceptar(String id);

  /// `PATCH /cotizaciones/:id/rechazar`: solo desde ENVIADA (409 si no).
  Future<CotizacionCliente> rechazar(String id);
}
