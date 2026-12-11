import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../../../core/widgets/lista_paginada.dart';
import '../../autenticacion/presentation/autenticacion_providers.dart';
import '../data/selector_imagenes.dart';
import '../data/solicitudes_repository_impl.dart';
import '../domain/solicitud.dart';

final solicitudesRepositoryProvider = Provider<SolicitudesRepository>(
  (ref) => SolicitudesRepositoryImpl(ref.watch(apiClientProvider)),
);

/// Selector de imágenes del dispositivo (se sustituye en las pruebas).
final selectorImagenesProvider = Provider<SelectorImagenes>(
  (ref) => SelectorImagenesPicker(),
);

/// Lista paginada de las solicitudes de la clienta (solo las suyas, RN-05).
class MisSolicitudesController extends AsyncNotifier<ListaPaginada<Solicitud>> {
  static const porPagina = SolicitudesRepositoryImpl.porPaginaDefecto;

  @override
  Future<ListaPaginada<Solicitud>> build() async {
    ref.watch(usuarioActualProvider.select((u) => u?.id));
    final pagina = await ref
        .read(solicitudesRepositoryProvider)
        .listar(pagina: 1, porPagina: porPagina);
    return ListaPaginada(
      elementos: pagina.datos,
      pagina: pagina.pagina,
      hayMas: pagina.hayMas,
      total: pagina.total,
    );
  }

  Future<void> cargarMas() async {
    final actual = state.value;
    if (actual == null || !actual.hayMas || actual.cargandoMas) {
      return;
    }
    state = AsyncData(actual.copiar(cargandoMas: true));
    try {
      final siguiente = await ref
          .read(solicitudesRepositoryProvider)
          .listar(pagina: actual.pagina + 1, porPagina: porPagina);
      final ids = actual.elementos.map((s) => s.id).toSet();
      state = AsyncData(
        actual.copiar(
          elementos: [
            ...actual.elementos,
            ...siguiente.datos.where((s) => !ids.contains(s.id)),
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

final misSolicitudesProvider =
    AsyncNotifierProvider<MisSolicitudesController, ListaPaginada<Solicitud>>(
      MisSolicitudesController.new,
    );

/// Detalle de una solicitud (404 si es ajena, RN-05). Cada lectura trae
/// enlaces nuevos de las imágenes.
final miSolicitudProvider = FutureProvider.autoDispose
    .family<Solicitud, String>(
      (ref, id) => ref.watch(solicitudesRepositoryProvider).obtener(id),
    );
