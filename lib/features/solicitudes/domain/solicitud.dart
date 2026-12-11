import 'dart:typed_data';

import '../../cotizacion/domain/mis_cotizaciones.dart';
import '../../pedidos/domain/pedido.dart';

export '../../cotizacion/domain/mis_cotizaciones.dart';
export '../../pedidos/domain/pedido.dart' show EstadoPedido, ResumenPedido;

/// Imagen de referencia elegida en el dispositivo, aún sin enviar [RF-10].
class ImagenReferencia {
  const ImagenReferencia({required this.nombre, required this.bytes});

  final String nombre;
  final Uint8List bytes;

  int get tamano => bytes.length;
}

/// Imagen ya guardada: el servidor da un enlace temporal privado (RN-05).
class ImagenSolicitud {
  const ImagenSolicitud({
    required this.id,
    required this.orden,
    this.url,
    this.caducaEn,
  });

  final String id;
  final int orden;

  /// `null` si el almacenamiento no pudo firmar el enlace.
  final String? url;
  final DateTime? caducaEn;
}

/// De dónde salió la cotización de la solicitud.
enum OrigenCotizacion {
  calculada('CALCULADA'),
  manual('MANUAL');

  const OrigenCotizacion(this.valorApi);

  final String valorApi;
}

/// Solicitud de la clienta (vista de cliente) [RF-10][RF-14][RN-05].
///
/// Su estado sigue al de la cotización enlazada (PENDIENTE, ENVIADA,
/// ACEPTADA o RECHAZADA): lo decide siempre el servidor.
class Solicitud {
  const Solicitud({
    required this.id,
    required this.servicioNombre,
    required this.descripcion,
    required this.fechaDeseada,
    required this.estado,
    required this.totalImagenes,
    required this.creadaEn,
    this.servicioId,
    this.origenCotizacion,
    this.cotizacion,
    this.imagenes = const [],
    this.pedido,
  });

  final String id;
  final String? servicioId;
  final String servicioNombre;
  final String descripcion;

  /// Día deseado (sin hora).
  final DateTime fechaDeseada;
  final EstadoCotizacion estado;
  final int totalImagenes;
  final OrigenCotizacion? origenCotizacion;
  final DateTime creadaEn;
  final CotizacionCliente? cotizacion;

  /// Solo en el detalle (`GET /solicitudes/:id`).
  final List<ImagenSolicitud> imagenes;
  final ResumenPedido? pedido;
}

/// Página de `GET /solicitudes`.
class PaginaSolicitudes {
  const PaginaSolicitudes({
    required this.datos,
    required this.pagina,
    required this.totalPaginas,
    required this.total,
  });

  final List<Solicitud> datos;
  final int pagina;
  final int totalPaginas;
  final int total;

  bool get hayMas => pagina < totalPaginas;
}

/// Datos del formulario listos para `POST /solicitudes` [RF-10].
class DatosSolicitud {
  const DatosSolicitud({
    required this.servicioId,
    required this.descripcion,
    required this.fechaDeseada,
    this.imagenes = const [],
    this.cotizacion,
  });

  final String servicioId;
  final String descripcion;
  final DateTime fechaDeseada;
  final List<ImagenReferencia> imagenes;

  /// Datos de la cotización estimada (solo servicios cotizables).
  final DatosCotizacion? cotizacion;

  /// `AAAA-MM-DD`.
  String get fechaApi => ValidacionesSolicitud.fechaApi(fechaDeseada);

  /// Campos de texto del formulario multipart (sin las imágenes). Los
  /// `materialIds` van repetidos, como admite la API.
  List<MapEntry<String, String>> campos() => [
    MapEntry('servicioId', servicioId),
    MapEntry('descripcion', descripcion),
    MapEntry('fechaDeseada', fechaApi),
    if (cotizacion != null) ...[
      MapEntry('complejidad', cotizacion!.complejidad.valorApi),
      MapEntry('cantidad', '${cotizacion!.cantidad}'),
      if (cotizacion!.anchoCm != null)
        MapEntry('anchoCm', cotizacion!.anchoCm!),
      if (cotizacion!.altoCm != null) MapEntry('altoCm', cotizacion!.altoCm!),
      for (final id in cotizacion!.materialIds ?? const <String>[])
        MapEntry('materialIds', id),
    ],
  ];
}

/// Reglas del formulario: las mismas que valida el servidor
/// (`solicitudes.schemas.ts`), solo para avisar antes de enviar.
abstract final class ValidacionesSolicitud {
  static const maximoImagenes = 5;
  static const maximoMb = 10;
  static const maximoBytes = maximoMb * 1024 * 1024;
  static const descripcionMinimo = 10;
  static const descripcionMaximo = 2000;

  static const mensajeFecha = 'Elige la fecha deseada';
  static const avisoImagenes =
      'Hasta 10 MB por imagen; se ajustan solas y se quita la ubicación.';

  static String mensajeFechaMinima(DateTime minima) =>
      'La fecha deseada debe ser a partir del ${fechaVisible(minima)}.';

  static String mensajeTamano(String nombre) =>
      'La imagen «$nombre» pesa más de $maximoMb MB.';

  static const mensajeLimite =
      'Puedes adjuntar como máximo $maximoImagenes imágenes.';

  /// Primer día que se puede pedir: mañana (el servidor usa la hora de
  /// Ecuador y vuelve a comprobarlo).
  static DateTime fechaMinima(DateTime ahora) =>
      DateTime(ahora.year, ahora.month, ahora.day + 1);

  /// Último día: dos años desde hoy.
  static DateTime fechaMaxima(DateTime ahora) =>
      DateTime(ahora.year, ahora.month, ahora.day + 730);

  static String? fecha(DateTime? valor, DateTime ahora) {
    if (valor == null) {
      return mensajeFecha;
    }
    final minima = fechaMinima(ahora);
    if (valor.isBefore(minima)) {
      return mensajeFechaMinima(minima);
    }
    return null;
  }

  static String? descripcion(String? texto) {
    final valor = (texto ?? '').trim();
    if (valor.isEmpty) {
      return ValidacionesCotizacion.obligatorio;
    }
    if (valor.length < descripcionMinimo) {
      return 'La descripción debe tener al menos 10 caracteres';
    }
    if (valor.length > descripcionMaximo) {
      return 'La descripción no puede superar 2000 caracteres';
    }
    return null;
  }

  static String _dos(int n) => n.toString().padLeft(2, '0');

  static String fechaApi(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_dos(d.month)}-${_dos(d.day)}';

  static String fechaVisible(DateTime d) =>
      '${_dos(d.day)}/${_dos(d.month)}/${d.year}';
}

/// Contrato de las solicitudes de la clienta (`/solicitudes`).
abstract interface class SolicitudesRepository {
  /// `POST /solicitudes` (multipart). 400 por campo, 413 si una imagen es
  /// demasiado grande y 422 `NO_COTIZABLE`.
  Future<Solicitud> crear(DatosSolicitud datos);

  /// `GET /solicitudes?pagina&porPagina`: solo las suyas (RN-05).
  Future<PaginaSolicitudes> listar({required int pagina, int porPagina});

  /// `GET /solicitudes/:id` con enlaces temporales de las imágenes.
  Future<Solicitud> obtener(String id);
}
