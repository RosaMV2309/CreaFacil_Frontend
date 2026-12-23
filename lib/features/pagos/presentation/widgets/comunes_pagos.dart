import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../domain/pago.dart';

/// Textos y formatos de pagos. Solo formato: los montos y los estados los da
/// el servidor (RN-02); la app no calcula nada.
abstract final class FormatoPagos {
  static final _fecha = DateFormat('dd/MM/yyyy');
  static final _fechaHora = DateFormat('dd/MM/yyyy HH:mm');

  static String fecha(DateTime f) => _fecha.format(f);
  static String fechaHora(DateTime f) => _fechaHora.format(f);

  static const textoAsegurado = 'Pedido asegurado';

  static String minimo(ResumenPagos r) =>
      'Mínimo para asegurar tu pedido (${r.porcentajeAnticipo} %): '
      '${r.minimo.formateado}';

  static String puedesAbonar(Precio maximo) =>
      'Puedes abonar hasta ${maximo.formateado} ahora.';

  static String faltaMinimo(Precio falta) =>
      'Te faltan ${falta.formateado} confirmados para asegurar el pedido.';

  /// Etiqueta del mínimo: «Pedido asegurado» si ya se confirmó.
  static String etiquetaMinimo(ResumenPagos r) =>
      r.estadoAnticipo == EstadoAnticipo.confirmado
      ? textoAsegurado
      : r.estadoAnticipo.etiqueta;

  /// Lo que se debe: `saldoPendiente` del servidor (o el saldo si es un
  /// servidor anterior).
  static Precio pendiente(ResumenPagos r) => r.saldoPendiente ?? r.saldo;

  static String venceEn(DateTime f) =>
      'Paga el anticipo antes del ${fechaHora(f)}.';

  static String vencido(DateTime? f) {
    final inicio = f == null
        ? 'El plazo para pagar el anticipo ya venció'
        : 'El plazo para pagar el anticipo venció el ${fechaHora(f)}';
    return '$inicio. Es solo un aviso: escríbenos por WhatsApp para '
        'coordinar tu pedido.';
  }

  static CfTagSeverity severidadAnticipo(EstadoAnticipo e) => switch (e) {
    EstadoAnticipo.pendiente => CfTagSeverity.warning,
    EstadoAnticipo.enRevision => CfTagSeverity.info,
    EstadoAnticipo.confirmado => CfTagSeverity.success,
    EstadoAnticipo.noAplica => CfTagSeverity.neutral,
  };

  static CfTagSeverity severidadSaldo(EstadoSaldo e) => switch (e) {
    EstadoSaldo.pendiente => CfTagSeverity.warning,
    EstadoSaldo.pagado => CfTagSeverity.success,
    EstadoSaldo.noAplica => CfTagSeverity.neutral,
  };

  static CfTagSeverity severidadPago(EstadoPago e) => switch (e) {
    EstadoPago.pendienteRevision => CfTagSeverity.info,
    EstadoPago.confirmado => CfTagSeverity.success,
    EstadoPago.rechazado => CfTagSeverity.danger,
  };
}

/// Etiqueta «Anticipo pendiente» de la lista de pedidos.
class EtiquetaAnticipoPendiente extends StatelessWidget {
  const EtiquetaAnticipoPendiente({super.key});

  static const texto = 'Anticipo pendiente';

  @override
  Widget build(BuildContext context) => const CfTag(
    label: texto,
    rounded: true,
    icon: Icons.payments_outlined,
    severity: CfTagSeverity.warning,
  );
}

/// Etiqueta «Saldo pendiente $ X» de la lista (pedido ya asegurado).
class EtiquetaSaldoPendiente extends StatelessWidget {
  const EtiquetaSaldoPendiente({required this.saldo, super.key});

  final Precio saldo;

  static String texto(Precio saldo) => 'Saldo pendiente ${saldo.formateado}';

  @override
  Widget build(BuildContext context) => CfTag(
    label: texto(saldo),
    rounded: true,
    icon: Icons.account_balance_wallet_outlined,
    severity: CfTagSeverity.info,
  );
}

/// Fila «etiqueta: monto» con su estado.
class FilaMonto extends StatelessWidget {
  const FilaMonto({
    required this.etiqueta,
    required this.monto,
    this.estado,
    super.key,
  });

  final String etiqueta;
  final String monto;
  final Widget? estado;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: tokens.espacioSm),
      child: Wrap(
        spacing: tokens.espacioSm,
        runSpacing: tokens.espacioXs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('$etiqueta: ', style: textos.labelLarge),
          Text(monto, style: textos.titleMedium),
          ?estado,
        ],
      ),
    );
  }
}
