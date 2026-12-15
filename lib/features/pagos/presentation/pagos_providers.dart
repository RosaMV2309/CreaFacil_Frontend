import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../../pedidos/presentation/pedidos_providers.dart';
import '../data/pagos_repository_impl.dart';
import '../domain/pago.dart';

final pagosRepositoryProvider = Provider<PagosRepository>(
  (ref) => PagosRepositoryImpl(ref.watch(apiClientProvider)),
);

/// Datos de pago de un pedido propio (404 si es ajeno, RN-05).
final pagoPedidoProvider = FutureProvider.autoDispose
    .family<PagoPedido, String>(
      (ref, pedidoId) => ref.watch(pagosRepositoryProvider).obtener(pedidoId),
    );

/// Enlace temporal del comprobante: cada lectura pide uno nuevo.
final comprobanteProvider = FutureProvider.autoDispose
    .family<EnlaceComprobante, ({String pedidoId, String pagoId})>(
      (ref, clave) => ref
          .watch(pagosRepositoryProvider)
          .enlaceComprobante(clave.pedidoId, clave.pagoId),
    );

/// Tras subir un comprobante: vuelve a leer el pago, el detalle y la lista.
void recargarPagos(WidgetRef ref, String pedidoId) {
  ref
    ..invalidate(pagoPedidoProvider(pedidoId))
    ..invalidate(miPedidoProvider(pedidoId))
    ..invalidate(misPedidosProvider);
}
