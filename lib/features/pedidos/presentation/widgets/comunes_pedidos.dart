import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../domain/pedido.dart';

/// Formatos de «Mis pedidos». Solo formato: los valores y los estados los
/// da el servidor (RN-02).
abstract final class FormatoPedidos {
  static final _fecha = DateFormat('dd/MM/yyyy');
  static final _fechaHora = DateFormat('dd/MM/yyyy HH:mm');

  static String fecha(DateTime fecha) => _fecha.format(fecha);
  static String fechaHora(DateTime fecha) => _fechaHora.format(fecha);

  static String precioAcordado(PedidoCliente p) =>
      'Precio acordado: ${p.precioAcordado.formateado}';

  static CfTagSeverity severidad(EstadoPedido estado) => switch (estado) {
    EstadoPedido.pendiente => CfTagSeverity.warning,
    EstadoPedido.enProceso => CfTagSeverity.info,
    EstadoPedido.listo => CfTagSeverity.primary,
    EstadoPedido.entregado => CfTagSeverity.success,
    EstadoPedido.cancelado => CfTagSeverity.danger,
  };
}

/// Estado del pedido con `CfTag`.
class EtiquetaEstadoPedido extends StatelessWidget {
  const EtiquetaEstadoPedido({required this.estado, super.key});

  final EstadoPedido estado;

  @override
  Widget build(BuildContext context) => CfTag(
    label: estado.etiqueta,
    rounded: true,
    severity: FormatoPedidos.severidad(estado),
  );
}
