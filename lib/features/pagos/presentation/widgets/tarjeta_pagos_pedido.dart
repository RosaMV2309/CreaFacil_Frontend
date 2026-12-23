import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/router/rutas.dart';
import '../../../pedidos/domain/pedido.dart';
import 'comunes_pagos.dart';

/// Tarjeta «Pagos» del detalle de «Mis pedidos»: mínimo, saldo pendiente,
/// total confirmado y en revisión (todo lo da el servidor) [RN-02][RN-05].
class TarjetaPagosPedido extends StatelessWidget {
  const TarjetaPagosPedido({required this.pedido, super.key});

  final PedidoCliente pedido;

  static const clave = ValueKey('tarjeta-pagos');
  static const clavePagar = ValueKey('tarjeta-pagos-pagar');
  static const claveVer = ValueKey('tarjeta-pagos-ver');
  static const textoPagar = 'Pagar anticipo';
  static const textoAbonar = 'Abonar al saldo';
  static const textoVer = 'Ver pagos del pedido';
  static const textoAgenda =
      'Tu fecha se reserva en la agenda cuando se confirma el mínimo.';

  @override
  Widget build(BuildContext context) {
    final r = pedido.pagos;
    if (r == null) {
      return const SizedBox.shrink();
    }
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final cancelado = pedido.estado == EstadoPedido.cancelado;
    return CfCard(
      key: clave,
      title: 'Pagos',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilaMonto(
            etiqueta: 'Mínimo para asegurar (${r.porcentajeAnticipo} %)',
            monto: r.minimo.formateado,
            estado: CfTag(
              label: FormatoPagos.etiquetaMinimo(r),
              rounded: true,
              severity: FormatoPagos.severidadAnticipo(r.estadoAnticipo),
            ),
          ),
          FilaMonto(
            etiqueta: 'Saldo pendiente',
            monto: FormatoPagos.pendiente(r).formateado,
            estado: CfTag(
              label: r.estadoSaldo.etiqueta,
              rounded: true,
              severity: FormatoPagos.severidadSaldo(r.estadoSaldo),
            ),
          ),
          FilaMonto(
            etiqueta: 'Total confirmado',
            monto: r.totalPagado.formateado,
          ),
          if ((r.totalEnRevision?.centavos ?? 0) > 0)
            FilaMonto(
              etiqueta: 'En revisión',
              monto: r.totalEnRevision!.formateado,
            ),
          if (pedido.anticipoPendiente && pedido.anticipoVencido) ...[
            SizedBox(height: tokens.espacioXs),
            CfMessage(
              severity: CfMessageSeverity.warning,
              text: FormatoPagos.vencido(pedido.anticipoVenceEn),
            ),
          ] else if (pedido.anticipoPendiente &&
              pedido.anticipoVenceEn != null) ...[
            Text(
              FormatoPagos.venceEn(pedido.anticipoVenceEn!),
              style: textos.bodyMedium,
            ),
          ],
          if (!cancelado && !pedido.ocupaAgenda) ...[
            SizedBox(height: tokens.espacioXs),
            Text(textoAgenda, style: textos.bodySmall),
          ],
          SizedBox(height: tokens.espacioMd),
          Align(
            alignment: Alignment.centerLeft,
            child: pedido.puedeAbonar
                ? CfButton(
                    key: clavePagar,
                    label: pedido.anticipoPendiente ? textoPagar : textoAbonar,
                    icon: Icons.payments_outlined,
                    onPressed: () => context.go(Rutas.pagoPedido(pedido.id)),
                  )
                : CfButton(
                    key: claveVer,
                    label: textoVer,
                    icon: Icons.receipt_long_outlined,
                    variant: CfButtonVariant.outlined,
                    onPressed: () => context.go(Rutas.pagoPedido(pedido.id)),
                  ),
          ),
        ],
      ),
    );
  }
}
