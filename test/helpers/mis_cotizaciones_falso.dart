import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/cotizacion/domain/mis_cotizaciones.dart';
import 'package:creafacil_app/features/cotizacion/presentation/mis_cotizaciones_providers.dart';
import 'package:flutter_riverpod/misc.dart';

import 'sesion_falsa.dart';

/// Cotización de prueba con la vista de cliente (sin desglose).
CotizacionCliente cotizacionCliente({
  String id = 'cot-1',
  EstadoCotizacion estado = EstadoCotizacion.pendiente,
  String servicio = 'Piñata de números',
  int valorCentavos = 4960,
  int? precioFinalCentavos,
  String? observaciones,
  String? anchoCm = '30.00',
  String? altoCm,
}) => CotizacionCliente(
  id: id,
  servicioId: 'srv-pinata-numeros',
  servicioNombre: servicio,
  complejidad: Complejidad.media,
  cantidad: 2,
  anchoCm: anchoCm,
  altoCm: altoCm,
  detallesDiseno: 'Piñata del número 5 en tonos rosados',
  estado: estado,
  esEstimada: precioFinalCentavos == null,
  valorEstimado: Precio.centavos(valorCentavos),
  precioFinal: precioFinalCentavos == null
      ? null
      : Precio.centavos(precioFinalCentavos),
  observacionesAdmin: observaciones,
  creadaEn: DateTime(2026, 12, 8, 12),
  enviadaEn: estado == EstadoCotizacion.pendiente
      ? null
      : DateTime(2026, 12, 9, 10),
  respondidaEn:
      estado == EstadoCotizacion.aceptada ||
          estado == EstadoCotizacion.rechazada
      ? DateTime(2026, 12, 9, 11)
      : null,
);

/// Repositorio de «Mis cotizaciones» en memoria: pagina, imita el 404 de
/// las ajenas y el 409 de responder fuera de ENVIADA, como el servidor.
class RepositorioMisCotizacionesFalso implements MisCotizacionesRepository {
  RepositorioMisCotizacionesFalso([List<CotizacionCliente>? iniciales])
    : cotizaciones = [...?iniciales];

  final List<CotizacionCliente> cotizaciones;

  /// Si no es `null`, todas las llamadas fallan con este error.
  ApiException? error;

  /// Error solo para la página indicada (para probar «Cargar más»).
  int? paginaConError;

  /// Estado al que «cambia» la cotización justo antes de responder
  /// (simula que la administradora u otra sesión la cambió).
  EstadoCotizacion? estadoAntesDeResponder;

  /// Error solo al responder (aceptar o rechazar).
  ApiException? errorAlResponder;

  final llamadas = <String>[];

  @override
  Future<PaginaCotizaciones> listar({
    required int pagina,
    int porPagina = 10,
  }) async {
    llamadas.add('listar:$pagina');
    if (error != null) {
      throw error!;
    }
    if (paginaConError == pagina) {
      throw errorApi(500, 'ERROR_INTERNO', 'Error interno del servidor.');
    }
    final inicio = (pagina - 1) * porPagina;
    final datos = cotizaciones.skip(inicio).take(porPagina).toList();
    return PaginaCotizaciones(
      datos: datos,
      pagina: pagina,
      total: cotizaciones.length,
      totalPaginas: (cotizaciones.length / porPagina).ceil(),
    );
  }

  @override
  Future<CotizacionCliente> obtener(String id) async {
    llamadas.add('obtener:$id');
    if (error != null) {
      throw error!;
    }
    return _buscar(id);
  }

  @override
  Future<CotizacionCliente> aceptar(String id) =>
      _responder(id, EstadoCotizacion.aceptada, 'aceptar');

  @override
  Future<CotizacionCliente> rechazar(String id) =>
      _responder(id, EstadoCotizacion.rechazada, 'rechazar');

  Future<CotizacionCliente> _responder(
    String id,
    EstadoCotizacion nuevo,
    String accion,
  ) async {
    llamadas.add('$accion:$id');
    if (errorAlResponder != null) {
      throw errorAlResponder!;
    }
    final actual = _buscar(id);
    if (estadoAntesDeResponder != null) {
      _reemplazar(_conEstado(actual, estadoAntesDeResponder!));
    }
    final vigente = _buscar(id);
    if (vigente.estado != EstadoCotizacion.enviada) {
      throw errorApi(
        409,
        'CONFLICTO',
        'Solo se puede $accion una cotización enviada. Esta cotización está '
            '${vigente.estado.etiqueta.toLowerCase()}.',
      );
    }
    final respondida = _conEstado(vigente, nuevo);
    _reemplazar(respondida);
    return respondida;
  }

  CotizacionCliente _buscar(String id) => cotizaciones.firstWhere(
    (c) => c.id == id,
    orElse: () =>
        throw errorApi(404, 'NO_ENCONTRADO', 'La cotización no existe.'),
  );

  void _reemplazar(CotizacionCliente nueva) {
    final i = cotizaciones.indexWhere((c) => c.id == nueva.id);
    cotizaciones[i] = nueva;
  }

  CotizacionCliente _conEstado(CotizacionCliente c, EstadoCotizacion e) =>
      cotizacionCliente(
        id: c.id,
        estado: e,
        servicio: c.servicioNombre,
        valorCentavos: c.valorEstimado.centavos,
        precioFinalCentavos: c.precioFinal?.centavos,
        observaciones: c.observacionesAdmin,
        anchoCm: c.anchoCm,
        altoCm: c.altoCm,
      );
}

List<Override> misCotizacionesSimuladas(
  RepositorioMisCotizacionesFalso repositorio,
) => [misCotizacionesRepositoryProvider.overrideWithValue(repositorio)];
