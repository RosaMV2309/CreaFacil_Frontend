import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/network/red.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/pago.dart';
import '../pagos_providers.dart';
import 'comunes_pagos.dart';

/// Historial de pagos del pedido con su estado y, si lo tiene, el
/// comprobante (enlace temporal privado, RN-05).
class HistorialPagos extends StatelessWidget {
  const HistorialPagos({
    required this.pedidoId,
    required this.pagos,
    super.key,
  });

  final String pedidoId;
  final List<PagoRegistrado> pagos;

  static const clave = ValueKey('historial-pagos');
  static const textoVacio = 'Aún no hay pagos registrados.';
  static ValueKey<String> clavePago(String id) => ValueKey('pago-$id');
  static ValueKey<String> claveVerComprobante(String id) =>
      ValueKey('pago-ver-$id');

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return CfCard(
      key: clave,
      title: 'Pagos registrados',
      child: pagos.isEmpty
          ? Text(textoVacio, style: textos.bodyMedium)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < pagos.length; i++) ...[
                  if (i > 0) Divider(height: tokens.espacioLg),
                  _Pago(pedidoId: pedidoId, pago: pagos[i]),
                ],
              ],
            ),
    );
  }
}

class _Pago extends StatelessWidget {
  const _Pago({required this.pedidoId, required this.pago});

  final String pedidoId;
  final PagoRegistrado pago;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final p = pago;
    return Column(
      key: HistorialPagos.clavePago(p.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: tokens.espacioSm,
          runSpacing: tokens.espacioXs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${p.tipo.etiqueta}: ${p.monto.formateado}',
              style: textos.titleSmall,
            ),
            CfTag(
              label: p.estado.etiqueta,
              rounded: true,
              severity: FormatoPagos.severidadPago(p.estado),
            ),
          ],
        ),
        SizedBox(height: tokens.espacioXs),
        Text(
          '${p.metodo.etiqueta} del ${FormatoPagos.fecha(p.fechaPago)}'
          '${p.referencia == null ? '' : ' · Referencia ${p.referencia}'}',
          style: textos.bodyMedium,
        ),
        if (p.estado == EstadoPago.rechazado && p.motivoRechazo != null) ...[
          SizedBox(height: tokens.espacioSm),
          CfMessage(
            severity: CfMessageSeverity.error,
            title: 'Motivo del rechazo',
            text: p.motivoRechazo!,
          ),
        ],
        if (p.tieneComprobante) ...[
          SizedBox(height: tokens.espacioXs),
          CfButton(
            key: HistorialPagos.claveVerComprobante(p.id),
            label: 'Ver comprobante',
            icon: Icons.image_outlined,
            variant: CfButtonVariant.text,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) =>
                  DialogoComprobante(pedidoId: pedidoId, pagoId: p.id),
            ),
          ),
        ],
      ],
    );
  }
}

/// Muestra el comprobante con un enlace temporal; si caduca o falla, se
/// puede pedir otro con «Recargar imagen».
class DialogoComprobante extends ConsumerWidget {
  const DialogoComprobante({
    required this.pedidoId,
    required this.pagoId,
    super.key,
  });

  final String pedidoId;
  final String pagoId;

  static const claveImagen = ValueKey('comprobante-imagen');
  static const claveRecargar = ValueKey('comprobante-recargar');
  static const textoNoDisponible =
      'No se pudo mostrar el comprobante. Es posible que el enlace haya '
      'caducado.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final clave = (pedidoId: pedidoId, pagoId: pagoId);
    final enlace = ref.watch(comprobanteProvider(clave));
    void recargar() => ref.invalidate(comprobanteProvider(clave));

    Widget fallo(String mensaje) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CfMessage(severity: CfMessageSeverity.warning, text: mensaje),
        SizedBox(height: tokens.espacioSm),
        CfButton(
          key: claveRecargar,
          label: 'Recargar imagen',
          icon: Icons.refresh_rounded,
          variant: CfButtonVariant.outlined,
          onPressed: recargar,
        ),
      ],
    );

    final Widget contenido = switch (enlace) {
      AsyncData(value: EnlaceComprobante(url: null)) when !enlace.isLoading =>
        fallo(textoNoDisponible),
      AsyncData(value: EnlaceComprobante(:final url?)) when !enlace.isLoading =>
        Image.network(
          url,
          key: claveImagen,
          fit: BoxFit.contain,
          semanticLabel: 'Comprobante del pago',
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, _, _) => fallo(textoNoDisponible),
        ),
      AsyncError(:final error) when !enlace.isLoading => fallo(
        error is ApiException ? error.mensaje : textoNoDisponible,
      ),
      _ => const CfSpinner(label: 'Cargando el comprobante.'),
    };

    return AlertDialog(
      backgroundColor: AppColors.blanco,
      title: Text('Comprobante', style: textos.titleLarge),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 520),
        child: Center(child: contenido),
      ),
      actions: [
        CfButton(
          label: 'Cerrar',
          variant: CfButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
