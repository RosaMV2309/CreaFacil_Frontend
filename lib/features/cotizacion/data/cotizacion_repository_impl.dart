import '../../../core/network/red.dart';
import '../domain/cotizacion.dart';

/// Acceso a `/cotizaciones` [RF-06][RF-07].
///
/// La app solo envía lo que eligió la clienta: el valor estimado lo calcula
/// siempre el servidor (RN-01).
class CotizacionRepositoryImpl implements CotizacionRepository {
  const CotizacionRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<Precio> calcular(DatosCotizacion datos) async {
    // Los detalles no intervienen en el cálculo: no se envían.
    final respuesta = await _api.post(
      '/cotizaciones/calcular',
      datos: datos.aJson(conDetalles: false),
    );
    return _leer(() {
      final json = respuesta.data;
      if (json is! Map) {
        throw const FormatException('Respuesta sin datos.');
      }
      return Precio.desdeApi(json['valorEstimado']);
    });
  }

  @override
  Future<CotizacionEnviada> crear(DatosCotizacion datos) async {
    final respuesta = await _api.post('/cotizaciones', datos: datos.aJson());
    return _leer(() => CotizacionModelo.desdeJson(respuesta.data));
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

/// Lectura de la vista de cliente de una cotización:
/// `{id, servicio: {id, nombre}, estado, esEstimada, valorEstimado, …}`
/// (con o sin envoltorio `cotizacion`).
abstract final class CotizacionModelo {
  static CotizacionEnviada desdeJson(Object? json) {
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
    final nombre = servicio is Map ? servicio['nombre'] : null;
    return CotizacionEnviada(
      id: id,
      estado: EstadoCotizacion.desdeApi(raiz['estado']),
      valorEstimado: Precio.desdeApi(raiz['valorEstimado']),
      esEstimada: raiz['esEstimada'] != false,
      servicioNombre: nombre is String ? nombre : null,
    );
  }
}
