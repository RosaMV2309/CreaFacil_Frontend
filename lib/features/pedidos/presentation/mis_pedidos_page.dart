import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/lista_paginada.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../pagos/presentation/widgets/comunes_pagos.dart';
import '../domain/pedido.dart';
import 'pedidos_providers.dart';
import 'widgets/comunes_pedidos.dart';

/// «Mis pedidos»: lista paginada, filtrable por estado en el servidor
/// [RF-14][RN-02][RN-05][RNF-05]. Exige sesión (ruta protegida).
class MisPedidosPage extends ConsumerWidget {
  const MisPedidosPage({super.key});

  static const titulo = 'Mis pedidos';
  static const textoVacio = 'Aún no tienes pedidos';
  static const textoVacioFiltro = 'No tienes pedidos en este estado';
  static const textoTodos = 'Todos';
  static const anchoMaximo = 760.0;

  static const claveRecargar = ValueKey('mis-pedidos-recargar');
  static const claveCargarMas = ValueKey('mis-pedidos-cargar-mas');
  static ValueKey<String> claveTarjeta(String id) =>
      ValueKey('mis-pedidos-$id');
  static ValueKey<String> claveFiltro(EstadoPedido? e) =>
      ValueKey('mis-pedidos-filtro-${e?.valorApi ?? 'todos'}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(misPedidosProvider);
    final tokens = CfTokens.of(context);
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    final relleno = movil ? tokens.espacioMd : tokens.espacioXl;
    return Scaffold(
      appBar: AppBar(
        title: const Text(titulo),
        actions: [
          IconButton(
            key: claveRecargar,
            tooltip: 'Recargar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(misPedidosProvider),
          ),
          const AccionCuenta(),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(relleno, relleno, relleno, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: anchoMaximo),
                  child: const _FiltroEstado(),
                ),
              ),
            ),
            Expanded(child: _cuerpo(context, ref, lista, relleno)),
          ],
        ),
      ),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<ListaPaginada<PedidoCliente>> lista,
    double relleno,
  ) {
    if (lista.hasError && !lista.isLoading) {
      final error = lista.error;
      return Center(
        child: SingleChildScrollView(
          child: CfErrorState(
            title: 'No pudimos cargar tus pedidos',
            message: error is ApiException
                ? error.mensaje
                : 'Revisa tu conexión e inténtalo de nuevo.',
            onRetry: () => ref.invalidate(misPedidosProvider),
          ),
        ),
      );
    }
    final datos = lista.value;
    if (datos == null || lista.isLoading && !lista.isRefreshing) {
      return const Center(child: CfSpinner(label: 'Cargando tus pedidos…'));
    }
    final tokens = CfTokens.of(context);
    if (datos.elementos.isEmpty) {
      final filtrado = ref.watch(filtroPedidosProvider) != null;
      return RefreshIndicator(
        onRefresh: () => ref.refresh(misPedidosProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            CfEmptyState(
              icon: Icons.inventory_2_outlined,
              title: filtrado ? textoVacioFiltro : textoVacio,
              message: filtrado
                  ? 'Prueba con otro estado.'
                  : 'Cuando la administradora convierta una cotización '
                        'aceptada en pedido, aparecerá aquí.',
              action: CfButton(
                label: 'Ver mis solicitudes',
                icon: Icons.assignment_outlined,
                variant: CfButtonVariant.outlined,
                onPressed: () => context.go(Rutas.misSolicitudes),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.refresh(misPedidosProvider.future),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(relleno),
        itemCount: datos.elementos.length + 1,
        separatorBuilder: (_, _) => SizedBox(height: tokens.espacioMd),
        itemBuilder: (context, indice) {
          final hijo = indice < datos.elementos.length
              ? _TarjetaPedido(pedido: datos.elementos[indice])
              : PieListaPaginada(
                  lista: datos,
                  claveCargarMas: claveCargarMas,
                  textoError: 'No pudimos cargar más pedidos',
                  alCargarMas: () =>
                      ref.read(misPedidosProvider.notifier).cargarMas(),
                );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: anchoMaximo),
              child: hijo,
            ),
          );
        },
      ),
    );
  }
}

/// Chips de estado (como las categorías del catálogo).
class _FiltroEstado extends ConsumerWidget {
  const _FiltroEstado();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = CfTokens.of(context);
    final elegido = ref.watch(filtroPedidosProvider);
    final opciones = <EstadoPedido?>[null, ...EstadoPedido.values];
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: opciones.length,
        separatorBuilder: (_, _) => SizedBox(width: tokens.espacioSm),
        itemBuilder: (context, i) {
          final estado = opciones[i];
          final seleccionado = estado == elegido;
          final etiqueta = estado?.etiqueta ?? MisPedidosPage.textoTodos;
          return Semantics(
            button: true,
            selected: seleccionado,
            label: 'Filtrar: $etiqueta',
            excludeSemantics: true,
            child: InkWell(
              key: MisPedidosPage.claveFiltro(estado),
              onTap: () =>
                  ref.read(filtroPedidosProvider.notifier).elegir(estado),
              borderRadius: BorderRadius.circular(999),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                child: Center(
                  widthFactor: 1,
                  child: CfTag(
                    label: etiqueta,
                    rounded: true,
                    icon: seleccionado ? Icons.check_rounded : null,
                    severity: seleccionado
                        ? CfTagSeverity.primary
                        : CfTagSeverity.neutral,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaPedido extends StatelessWidget {
  const _TarjetaPedido({required this.pedido});

  final PedidoCliente pedido;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final p = pedido;
    final saldo = p.saldoPorPagar;
    final entrega =
        'Entrega prevista: ${FormatoPedidos.fecha(p.fechaEntregaPrevista)}';
    final etiquetaPago = p.anticipoPendiente
        ? '. ${EtiquetaAnticipoPendiente.texto}'
        : saldo != null
        ? '. ${EtiquetaSaldoPendiente.texto(saldo)}'
        : '';
    return CfCard(
      key: MisPedidosPage.claveTarjeta(p.id),
      semanticLabel:
          '${p.servicioNombre}. ${p.estado.etiqueta}. '
          '${FormatoPedidos.precioAcordado(p)}. $entrega$etiquetaPago',
      onTap: () => context.go(Rutas.miPedido(p.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: tokens.espacioSm,
                  runSpacing: tokens.espacioXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(p.servicioNombre, style: textos.titleMedium),
                    EtiquetaEstadoPedido(estado: p.estado),
                    if (p.anticipoPendiente)
                      const EtiquetaAnticipoPendiente()
                    else if (saldo != null)
                      EtiquetaSaldoPendiente(saldo: saldo),
                  ],
                ),
                SizedBox(height: tokens.espacioXs),
                Text(entrega, style: textos.bodySmall),
                SizedBox(height: tokens.espacioXs),
                Text(
                  FormatoPedidos.precioAcordado(p),
                  style: textos.titleSmall?.copyWith(
                    color: AppColors.complementario,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.texto),
        ],
      ),
    );
  }
}
