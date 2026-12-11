import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/router/rutas.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../cotizacion/presentation/widgets/comunes_mis_cotizaciones.dart';
import '../../domain/solicitud.dart';

/// Confirmación tras el 201 de `POST /solicitudes` [RF-10][RN-01].
class ExitoSolicitud extends StatelessWidget {
  const ExitoSolicitud({
    required this.solicitud,
    required this.servicioId,
    this.extra,
    super.key,
  });

  final Solicitud solicitud;
  final String servicioId;

  /// Contenido adicional (por ejemplo, el estimado de la cotización).
  final Widget? extra;

  static const texto =
      'Tu solicitud se envió. La administradora la revisará y te responderá.';
  static const clave = ValueKey('solicitud-exito');
  static const claveVerMisSolicitudes = ValueKey('solicitud-ver-mis');

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return CfCard(
      key: clave,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 56,
            color: AppColors.complementario,
          ),
          SizedBox(height: tokens.espacioMd),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              texto,
              textAlign: TextAlign.center,
              style: textos.titleLarge,
            ),
          ),
          SizedBox(height: tokens.espacioLg),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: tokens.espacioSm,
            runSpacing: tokens.espacioSm,
            children: [
              Text(solicitud.servicioNombre, style: textos.titleSmall),
              Text(
                'Para el '
                '${ValidacionesSolicitud.fechaVisible(solicitud.fechaDeseada)}'
                ' ·',
                style: textos.bodyMedium,
              ),
              EtiquetaEstadoCotizacion(estado: solicitud.estado),
            ],
          ),
          if (extra != null) ...[SizedBox(height: tokens.espacioLg), extra!],
          SizedBox(height: tokens.espacioLg),
          CfButton(
            key: claveVerMisSolicitudes,
            label: 'Ver mis solicitudes',
            icon: Icons.assignment_outlined,
            expanded: true,
            onPressed: () => context.go(Rutas.misSolicitudes),
          ),
          SizedBox(height: tokens.espacioSm),
          CfButton(
            label: 'Volver al servicio',
            icon: Icons.arrow_back_rounded,
            variant: CfButtonVariant.outlined,
            expanded: true,
            onPressed: () => context.go(Rutas.servicioCatalogo(servicioId)),
          ),
          SizedBox(height: tokens.espacioSm),
          CfButton(
            label: 'Ver el catálogo',
            icon: Icons.storefront_outlined,
            variant: CfButtonVariant.text,
            expanded: true,
            onPressed: () => context.go(Rutas.catalogo),
          ),
        ],
      ),
    );
  }
}
