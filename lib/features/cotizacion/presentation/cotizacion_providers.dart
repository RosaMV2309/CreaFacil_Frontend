import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../../solicitudes/domain/solicitud.dart' show ImagenReferencia;
import '../data/cotizacion_repository_impl.dart';
import '../domain/cotizacion.dart';

final cotizacionRepositoryProvider = Provider<CotizacionRepository>(
  (ref) => CotizacionRepositoryImpl(ref.watch(apiClientProvider)),
);

/// Lo escrito en el formulario «Pedir cotización», para no perderlo al ir a
/// iniciar sesión o crear una cuenta y volver [RF-06].
class BorradorCotizacion {
  const BorradorCotizacion({
    this.complejidad = Complejidad.baja,
    this.cantidad = '1',
    this.ancho = '',
    this.alto = '',
    this.detalles = '',
    this.materiales,
    this.fechaDeseada,
    this.imagenes = const [],
  });

  final Complejidad complejidad;
  final String cantidad;
  final String ancho;
  final String alto;
  final String detalles;

  /// Ids elegidos; `null` = todos (el valor por defecto).
  final Set<String>? materiales;

  /// Fecha deseada e imágenes de referencia de la solicitud [RF-10]. Las
  /// imágenes solo viven en memoria.
  final DateTime? fechaDeseada;
  final List<ImagenReferencia> imagenes;
}

/// Borradores por servicio. Vive mientras la app está abierta (no se
/// guarda en el dispositivo) y se borra al enviar la solicitud.
class BorradoresCotizacion extends Notifier<Map<String, BorradorCotizacion>> {
  @override
  Map<String, BorradorCotizacion> build() => const {};

  void guardar(String servicioId, BorradorCotizacion borrador) =>
      state = {...state, servicioId: borrador};

  void descartar(String servicioId) => state = {...state}..remove(servicioId);
}

final borradoresCotizacionProvider =
    NotifierProvider<BorradoresCotizacion, Map<String, BorradorCotizacion>>(
      BorradoresCotizacion.new,
    );
