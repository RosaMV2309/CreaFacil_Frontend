import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../../../core/widgets/lista_paginada.dart';
import '../../autenticacion/presentation/autenticacion_providers.dart';
import '../data/pedidos_repository_impl.dart';
import '../domain/pedido.dart';

final pedidosRepositoryProvider = Provider<PedidosRepository>(
  (ref) => PedidosRepositoryImpl(ref.watch(apiClientProvider)),
);

/// Estado elegido en el filtro de «Mis pedidos» (`null` = todos).
class FiltroPedidos extends Notifier<EstadoPedido?> {
  @override
  EstadoPedido? build() => null;

  void elegir(EstadoPedido? estado) => state = estado;
}

final filtroPedidosProvider = NotifierProvider<FiltroPedidos, EstadoPedido?>(
  FiltroPedidos.new,
);

/// Lista paginada de los pedidos de la clienta, filtrada por estado en el
/// servidor (RN-05).
class MisPedidosController extends AsyncNotifier<ListaPaginada<PedidoCliente>> {
  static const porPagina = PedidosRepositoryImpl.porPaginaDefecto;

  EstadoPedido? _filtro;

  @override
  Future<ListaPaginada<PedidoCliente>> build() async {
    ref.watch(usuarioActualProvider.select((u) => u?.id));
    _filtro = ref.watch(filtroPedidosProvider);
    final pagina = await ref
        .read(pedidosRepositoryProvider)
        .listar(pagina: 1, porPagina: porPagina, estado: _filtro);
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
          .read(pedidosRepositoryProvider)
          .listar(
            pagina: actual.pagina + 1,
            porPagina: porPagina,
            estado: _filtro,
          );
      final ids = actual.elementos.map((p) => p.id).toSet();
      state = AsyncData(
        actual.copiar(
          elementos: [
            ...actual.elementos,
            ...siguiente.datos.where((p) => !ids.contains(p.id)),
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

final misPedidosProvider =
    AsyncNotifierProvider<MisPedidosController, ListaPaginada<PedidoCliente>>(
      MisPedidosController.new,
    );

/// Detalle de un pedido con su historial (404 si es ajeno, RN-05).
final miPedidoProvider = FutureProvider.autoDispose
    .family<PedidoCliente, String>(
      (ref, id) => ref.watch(pedidosRepositoryProvider).obtener(id),
    );
