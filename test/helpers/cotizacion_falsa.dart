import 'package:creafacil_app/features/cotizacion/domain/cotizacion.dart';
import 'package:creafacil_app/features/cotizacion/presentation/cotizacion_providers.dart';
import 'package:flutter_riverpod/misc.dart';

/// Repositorio de cotizaciones sin red: registra lo que se le pide y
/// responde con [alCalcular] y [alCrear] (configurables por prueba).
class RepositorioCotizacionFalso implements CotizacionRepository {
  Future<Precio> Function(DatosCotizacion datos) alCalcular = (_) async =>
      const Precio.centavos(1030);

  Future<CotizacionEnviada> Function(DatosCotizacion datos) alCrear =
      (datos) async => const CotizacionEnviada(
        id: 'cot-1',
        estado: EstadoCotizacion.pendiente,
        valorEstimado: Precio.centavos(1030),
        esEstimada: true,
        servicioNombre: 'Piñata de números',
      );

  final calculos = <DatosCotizacion>[];
  final creadas = <DatosCotizacion>[];

  @override
  Future<Precio> calcular(DatosCotizacion datos) {
    calculos.add(datos);
    return alCalcular(datos);
  }

  @override
  Future<CotizacionEnviada> crear(DatosCotizacion datos) {
    creadas.add(datos);
    return alCrear(datos);
  }
}

List<Override> cotizacionSimulada(RepositorioCotizacionFalso repositorio) => [
  cotizacionRepositoryProvider.overrideWithValue(repositorio),
];
