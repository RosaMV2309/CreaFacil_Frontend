import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/router/rutas.dart';
import '../../domain/mis_cotizaciones.dart';

/// Textos y formatos de «Mis cotizaciones». Solo formato: los valores los
/// da siempre el servidor (RN-01).
abstract final class FormatoMisCotizaciones {
  static final _fecha = DateFormat('dd/MM/yyyy');

  static String fecha(DateTime fecha) => _fecha.format(fecha);

  /// Etiqueta del estado pensada para la clienta.
  static String etiquetaEstado(EstadoCotizacion estado) => switch (estado) {
    EstadoCotizacion.pendiente => 'En revisión',
    EstadoCotizacion.enviada => 'Lista para responder',
    EstadoCotizacion.aceptada => 'Aceptada',
    EstadoCotizacion.rechazada => 'Rechazada',
  };

  /// «Precio final: $ X» si la administradora lo confirmó; si no,
  /// «Estimado: $ X».
  static String valor(CotizacionCliente c) => c.precioFinal == null
      ? 'Estimado: ${c.valorEstimado.formateado}'
      : 'Precio final: ${c.precioFinal!.formateado}';

  /// Medidas «120.50 × 80 cm», o `null` si no se indicaron.
  static String? medidas(CotizacionCliente c) {
    if (c.anchoCm == null && c.altoCm == null) {
      return null;
    }
    return '${c.anchoCm ?? '—'} × ${c.altoCm ?? '—'} cm';
  }
}

/// Estado de la cotización con `CfTag` (mismas severidades que el panel).
class EtiquetaEstadoCotizacion extends StatelessWidget {
  const EtiquetaEstadoCotizacion({required this.estado, super.key});

  final EstadoCotizacion estado;

  @override
  Widget build(BuildContext context) => CfTag(
    label: FormatoMisCotizaciones.etiquetaEstado(estado),
    rounded: true,
    severity: switch (estado) {
      EstadoCotizacion.pendiente => CfTagSeverity.warning,
      EstadoCotizacion.enviada => CfTagSeverity.info,
      EstadoCotizacion.aceptada => CfTagSeverity.success,
      EstadoCotizacion.rechazada => CfTagSeverity.danger,
    },
  );
}

/// Acceso a «Mis cotizaciones» para el AppBar. Sin sesión, el router lleva
/// a iniciar sesión y vuelve aquí (ruta protegida).
class AccionMisCotizaciones extends StatelessWidget {
  const AccionMisCotizaciones({super.key});

  static const clave = ValueKey('appbar-mis-cotizaciones');

  @override
  Widget build(BuildContext context) => IconButton(
    key: clave,
    tooltip: 'Mis cotizaciones',
    icon: const Icon(Icons.request_quote_outlined),
    onPressed: () => context.go(Rutas.misCotizaciones),
  );
}
