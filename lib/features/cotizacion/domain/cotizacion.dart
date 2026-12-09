import '../../catalogo/domain/precio.dart';

export '../../catalogo/domain/precio.dart';

/// Complejidad del diseño que elige la clienta [RF-06].
///
/// El factor que aplica cada una lo configura la administradora y lo usa
/// solo el servidor: la app nunca calcula el precio (RF-07, RN-01).
enum Complejidad {
  baja('BAJA', 'Baja', 'Diseño sencillo: formas y colores básicos.'),
  media('MEDIA', 'Media', 'Algunos detalles, letras o personajes.'),
  alta('ALTA', 'Alta', 'Muchos detalles, relieve o técnicas especiales.');

  const Complejidad(this.valorApi, this.etiqueta, this.explicacion);

  final String valorApi;
  final String etiqueta;
  final String explicacion;
}

/// Estados de una cotización tal como los envía el servidor.
enum EstadoCotizacion {
  pendiente('PENDIENTE', 'Pendiente'),
  enviada('ENVIADA', 'Enviada'),
  aceptada('ACEPTADA', 'Aceptada'),
  rechazada('RECHAZADA', 'Rechazada');

  const EstadoCotizacion(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  /// Lanza [FormatException] si el estado no es uno del contrato.
  static EstadoCotizacion desdeApi(Object? valor) => values.firstWhere(
    (e) => e.valorApi == valor,
    orElse: () => throw FormatException('Estado no válido: $valor'),
  );
}

/// Datos del formulario «Pedir cotización» listos para la API [RF-06].
class DatosCotizacion {
  const DatosCotizacion({
    required this.servicioId,
    required this.complejidad,
    required this.cantidad,
    this.anchoCm,
    this.altoCm,
    this.materialIds,
    this.detallesDiseno,
  });

  final String servicioId;
  final Complejidad complejidad;
  final int cantidad;

  /// Medidas en cm como texto con punto decimal (`"120.5"`) o `null`.
  final String? anchoCm;
  final String? altoCm;

  /// Ids elegidos entre los materiales de la receta, o `null` para no
  /// enviarlos (API anterior: el servidor usa toda la receta).
  final List<String>? materialIds;
  final String? detallesDiseno;

  /// Cuerpo de `POST /cotizaciones/calcular` y `POST /cotizaciones`.
  Map<String, Object?> aJson({bool conDetalles = true}) => {
    'servicioId': servicioId,
    'complejidad': complejidad.valorApi,
    'cantidad': cantidad,
    'anchoCm': ?anchoCm,
    'altoCm': ?altoCm,
    'materialIds': ?materialIds,
    if (conDetalles) 'detallesDiseno': ?detallesDiseno,
  };
}

/// Cotización ya guardada, vista de la clienta (sin desglose) [RF-06].
class CotizacionEnviada {
  const CotizacionEnviada({
    required this.id,
    required this.estado,
    required this.valorEstimado,
    required this.esEstimada,
    this.servicioNombre,
  });

  final String id;
  final EstadoCotizacion estado;
  final Precio valorEstimado;
  final bool esEstimada;
  final String? servicioNombre;
}

/// Reglas del formulario: las mismas que valida el servidor
/// (`cotizaciones.schemas.ts`), solo para avisar antes de enviar.
abstract final class ValidacionesCotizacion {
  static const cantidadMinima = 1;
  static const cantidadMaxima = 100;
  static const detallesMinimo = 10;
  static const detallesMaximo = 2000;
  static const medidaMaximaCentavos = 9999999;

  static const obligatorio = 'Este campo es obligatorio';
  static const mensajeCantidad =
      'La cantidad debe ser un número entero entre 1 y 100';
  static const mensajeMateriales = 'Elige al menos un material';
  static const mensajeDetallesMinimo =
      'Los detalles del diseño deben tener al menos 10 caracteres';

  static final _medida = RegExp(r'^\d{1,5}(\.\d{1,2})?$');

  static String? cantidad(String? texto) {
    final valor = (texto ?? '').trim();
    if (valor.isEmpty) {
      return obligatorio;
    }
    final numero = int.tryParse(valor);
    if (numero == null || numero < cantidadMinima || numero > cantidadMaxima) {
      return mensajeCantidad;
    }
    return null;
  }

  /// Medida opcional en cm: vacía o un número > 0 con punto decimal.
  static String? medida(String? texto) {
    final valor = (texto ?? '').trim();
    if (valor.isEmpty) {
      return null;
    }
    if (valor.contains(',')) {
      return 'Usa el punto como separador decimal (por ejemplo, 120.5).';
    }
    if (!_medida.hasMatch(valor)) {
      return 'Escribe un número de hasta 99999.99 con máximo 2 decimales.';
    }
    final centavos = Precio.intentar(valor)?.centavos ?? 0;
    if (centavos <= 0) {
      return 'La medida debe ser mayor que 0.';
    }
    if (centavos > medidaMaximaCentavos) {
      return 'La medida no puede superar 99999.99 cm.';
    }
    return null;
  }

  /// Detalles del diseño: opcionales al calcular y obligatorios al enviar.
  static String? detalles(String? texto, {required bool obligatorios}) {
    final valor = (texto ?? '').trim();
    if (valor.isEmpty) {
      return obligatorios ? obligatorio : null;
    }
    if (valor.length < detallesMinimo) {
      return obligatorios ? mensajeDetallesMinimo : null;
    }
    if (valor.length > detallesMaximo) {
      return 'Los detalles del diseño no pueden superar 2000 caracteres';
    }
    return null;
  }
}

/// Contrato del acceso a las cotizaciones (`/cotizaciones`).
abstract interface class CotizacionRepository {
  /// `POST /cotizaciones/calcular` (público): valor estimado del servidor.
  ///
  /// Lanza `ApiException` 422 `NO_COTIZABLE` si el servicio se cotiza por
  /// WhatsApp y 429 `DEMASIADOS_INTENTOS` si se superó el límite.
  Future<Precio> calcular(DatosCotizacion datos);

  /// `POST /cotizaciones` (cliente con sesión): guarda en estado pendiente.
  Future<CotizacionEnviada> crear(DatosCotizacion datos);
}
