import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../../autenticacion/presentation/autenticacion_providers.dart';
import '../data/mis_cotizaciones_repository_impl.dart';
import '../domain/mis_cotizaciones.dart';

final misCotizacionesRepositoryProvider = Provider<MisCotizacionesRepository>(
  (ref) => MisCotizacionesRepositoryImpl(ref.watch(apiClientProvider)),
);

/// Estado de la lista «Mis cotizaciones»: páginas ya cargadas [RF-09].
class ListaMisCotizaciones {
  const ListaMisCotizaciones({
    required this.cotizaciones,
    required this.pagina,
    required this.hayMas,
    required this.total,
    this.cargandoMas = false,
    this.errorMas,
  });

  final List<CotizacionCliente> cotizaciones;
  final int pagina;
  final bool hayMas;
  final int total;
  final bool cargandoMas;

  /// Error al cargar la página siguiente (la lista ya cargada se conserva).
  final ApiException? errorMas;

  ListaMisCotizaciones copiar({
    List<CotizacionCliente>? cotizaciones,
    int? pagina,
    bool? hayMas,
    int? total,
    bool cargandoMas = false,
    ApiException? errorMas,
  }) => ListaMisCotizaciones(
    cotizaciones: cotizaciones ?? this.cotizaciones,
    pagina: pagina ?? this.pagina,
    hayMas: hayMas ?? this.hayMas,
    total: total ?? this.total,
    cargandoMas: cargandoMas,
    errorMas: errorMas,
  );
}

/// Lista paginada de las cotizaciones de la clienta (solo las suyas, RN-05).
///
/// Depende del usuario de la sesión: al cambiar de cuenta se recarga.
class MisCotizacionesController extends AsyncNotifier<ListaMisCotizaciones> {
  static const porPagina = MisCotizacionesRepositoryImpl.porPaginaDefecto;

  @override
  Future<ListaMisCotizaciones> build() async {
    ref.watch(usuarioActualProvider.select((u) => u?.id));
    final pagina = await ref
        .read(misCotizacionesRepositoryProvider)
        .listar(pagina: 1, porPagina: porPagina);
    return ListaMisCotizaciones(
      cotizaciones: pagina.datos,
      pagina: pagina.pagina,
      hayMas: pagina.hayMas,
      total: pagina.total,
    );
  }

  /// Carga la página siguiente y la añade al final.
  Future<void> cargarMas() async {
    final actual = state.value;
    if (actual == null || !actual.hayMas || actual.cargandoMas) {
      return;
    }
    state = AsyncData(actual.copiar(cargandoMas: true));
    try {
      final siguiente = await ref
          .read(misCotizacionesRepositoryProvider)
          .listar(pagina: actual.pagina + 1, porPagina: porPagina);
      final ids = actual.cotizaciones.map((c) => c.id).toSet();
      state = AsyncData(
        actual.copiar(
          cotizaciones: [
            ...actual.cotizaciones,
            ...siguiente.datos.where((c) => !ids.contains(c.id)),
          ],
          pagina: siguiente.pagina,
          hayMas: siguiente.hayMas,
          total: siguiente.total,
        ),
      );
    } on ApiException catch (error) {
      state = AsyncData(actual.copiar(errorMas: error));
    }
  }
}

final misCotizacionesProvider =
    AsyncNotifierProvider<MisCotizacionesController, ListaMisCotizaciones>(
      MisCotizacionesController.new,
    );

/// Detalle de una cotización de la clienta (404 si es ajena, RN-05).
final miCotizacionProvider = FutureProvider.autoDispose
    .family<CotizacionCliente, String>(
      (ref, id) => ref.watch(misCotizacionesRepositoryProvider).obtener(id),
    );
