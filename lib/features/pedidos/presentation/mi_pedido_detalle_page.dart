import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../pagos/presentation/widgets/tarjeta_pagos_pedido.dart';
import '../domain/pedido.dart';
import 'pedidos_providers.dart';
import 'widgets/comunes_pedidos.dart';

/// Detalle de un pedido de la clienta: fechas, precio acordado (RN-02) y
/// línea de tiempo del historial con los comentarios [RF-14][RN-05].
class MiPedidoDetallePage extends ConsumerWidget {
  const MiPedidoDetallePage({required this.pedidoId, super.key});

  final String pedidoId;

  static const titulo = 'Detalle del pedido';
  static const textoNoEncontrado = 'No encontramos este pedido';
  static const notaPrecio =
      'Es el precio que acordaste; no cambia aunque cambien los costos.';
  static const anchoMaximo = 760.0;

  static const claveHistorial = ValueKey('mi-pedido-historial');
  static const claveVerSolicitud = ValueKey('mi-pedido-ver-solicitud');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detalle = ref.watch(miPedidoProvider(pedidoId));
    return Scaffold(
      appBar: AppBar(
        title: const Text(titulo),
        actions: const [AccionCuenta(), SizedBox(width: 8)],
      ),
      body: SafeArea(child: _cuerpo(context, ref, detalle)),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<PedidoCliente> detalle,
  ) {
    if (detalle.hasError && !detalle.isLoading) {
      final error = detalle.error;
      final noEncontrado =
          error is ApiException && error.tipo == TipoErrorApi.noEncontrado;
      return Center(
        child: SingleChildScrollView(
          child: noEncontrado
              ? CfEmptyState(
                  icon: Icons.search_off_rounded,
                  title: textoNoEncontrado,
                  message: 'Puede que no exista o que no sea tuyo.',
                  action: CfButton(
                    label: 'Volver a mis pedidos',
                    icon: Icons.arrow_back_rounded,
                    variant: CfButtonVariant.outlined,
                    onPressed: () => context.go(Rutas.misPedidos),
                  ),
                )
              : CfErrorState(
                  title: 'No pudimos cargar el pedido',
                  message: error is ApiException
                      ? error.mensaje
                      : 'Revisa tu conexión e inténtalo de nuevo.',
                  onRetry: () => ref.invalidate(miPedidoProvider(pedidoId)),
                ),
        ),
      );
    }
    final p = detalle.value;
    if (p == null) {
      return const Center(child: CfSpinner(label: 'Cargando el pedido…'));
    }
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(miPedidoProvider(pedidoId).future),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(movil ? tokens.espacioMd : tokens.espacioXl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: anchoMaximo),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CfCard(
                  variant: CfCardVariant.pastel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: tokens.espacioSm,
                        runSpacing: tokens.espacioXs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              p.servicioNombre,
                              style: textos.titleLarge,
                            ),
                          ),
                          EtiquetaEstadoPedido(estado: p.estado),
                        ],
                      ),
                      SizedBox(height: tokens.espacioMd),
                      Text(
                        FormatoPedidos.precioAcordado(p),
                        style: textos.headlineSmall?.copyWith(
                          color: AppColors.complementario,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: tokens.espacioXs),
                      Text(notaPrecio, style: textos.bodyMedium),
                    ],
                  ),
                ),
                if (p.pagos != null) ...[
                  SizedBox(height: tokens.espacioLg),
                  TarjetaPagosPedido(pedido: p),
                ],
                SizedBox(height: tokens.espacioLg),
                CfCard(
                  title: 'Fechas',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Dato(
                        'Inicio previsto',
                        FormatoPedidos.fecha(p.fechaInicio),
                      ),
                      _Dato(
                        'Entrega prevista',
                        FormatoPedidos.fecha(p.fechaEntregaPrevista),
                      ),
                      if (p.duracionEstimadaDias != null)
                        _Dato(
                          'Duración estimada',
                          p.duracionEstimadaDias == 1
                              ? '1 día'
                              : '${p.duracionEstimadaDias} días',
                        ),
                      if (p.entregadoEn != null)
                        _Dato(
                          'Entregado el',
                          FormatoPedidos.fechaHora(p.entregadoEn!),
                        ),
                      _Dato('Creado el', FormatoPedidos.fecha(p.creadoEn)),
                    ],
                  ),
                ),
                SizedBox(height: tokens.espacioLg),
                CfCard(
                  key: claveHistorial,
                  title: 'Seguimiento',
                  child: p.historial.isEmpty
                      ? Text('Aún no hay cambios.', style: textos.bodyMedium)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < p.historial.length; i++)
                              _PasoHistorial(
                                cambio: p.historial[i],
                                ultimo: i == p.historial.length - 1,
                              ),
                          ],
                        ),
                ),
                if (p.solicitudId != null) ...[
                  SizedBox(height: tokens.espacioLg),
                  CfButton(
                    key: claveVerSolicitud,
                    label: 'Ver la solicitud',
                    icon: Icons.assignment_outlined,
                    variant: CfButtonVariant.outlined,
                    expanded: movil,
                    onPressed: () =>
                        context.go(Rutas.miSolicitud(p.solicitudId!)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un paso de la línea de tiempo: punto, estado, fecha y comentario.
class _PasoHistorial extends StatelessWidget {
  const _PasoHistorial({required this.cambio, required this.ultimo});

  final CambioPedido cambio;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: ultimo ? AppColors.primario : AppColors.blanco,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ultimo
                          ? AppColors.primario
                          : AppColors.complementario,
                      width: 2,
                    ),
                  ),
                ),
                if (!ultimo)
                  const Expanded(
                    child: VerticalDivider(
                      width: 2,
                      thickness: 2,
                      color: AppColors.borde,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(width: tokens.espacioSm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: ultimo ? 0 : tokens.espacioLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: tokens.espacioSm,
                    runSpacing: tokens.espacioXs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      EtiquetaEstadoPedido(estado: cambio.estadoNuevo),
                      Text(
                        FormatoPedidos.fechaHora(cambio.fecha),
                        style: textos.bodySmall,
                      ),
                    ],
                  ),
                  if (cambio.comentario != null) ...[
                    SizedBox(height: tokens.espacioXs),
                    Text(cambio.comentario!, style: textos.bodyMedium),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: tokens.espacioSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(etiqueta, style: textos.labelMedium),
          Text(valor, style: textos.bodyLarge),
        ],
      ),
    );
  }
}
