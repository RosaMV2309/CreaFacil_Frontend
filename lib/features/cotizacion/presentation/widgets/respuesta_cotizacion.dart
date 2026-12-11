import 'package:flutter/material.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/network/red.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/mis_cotizaciones.dart';
import 'comunes_mis_cotizaciones.dart';

/// Textos compartidos de la cotización vista por la clienta (RN-01).
abstract final class TextosCotizacionCliente {
  static const notaEstimada =
      'Es un valor aproximado. El precio final lo confirma la administradora.';
  static const notaConfirmada = 'Precio confirmado por la administradora';
  static const mensajeConfirmarAceptar =
      'Al aceptarla, la administradora podrá convertirla en pedido.';
  static const mensajeConfirmarRechazar =
      'Si la rechazas, ya no podrás aceptarla. Puedes pedir una nueva '
      'cotización cuando quieras.';
  static const textoAceptada =
      'Aceptaste la cotización. La administradora podrá convertirla en '
      'pedido.';
  static const textoRechazada = 'Rechazaste la cotización.';
  static const textoNoEncontrada = 'No encontramos esta cotización';

  static const claveAceptar = ValueKey('mi-cotizacion-aceptar');
  static const claveRechazar = ValueKey('mi-cotizacion-rechazar');
}

/// Aviso tras responder una cotización.
typedef AvisoRespuesta = ({
  CfMessageSeverity severidad,
  String? titulo,
  String texto,
  bool recargar,
});

/// Pide confirmación y acepta o rechaza la cotización [id] [RF-12]. El
/// servidor decide si se puede (409 si ya no está ENVIADA). Devuelve `null`
/// si la clienta cancela.
Future<AvisoRespuesta?> responderCotizacion(
  BuildContext context,
  MisCotizacionesRepository repositorio,
  String id, {
  required bool aceptar,
  VoidCallback? alConfirmar,
}) async {
  final confirmado = await CfConfirmDialog.mostrar(
    context,
    titulo: aceptar ? '¿Aceptar la cotización?' : '¿Rechazar la cotización?',
    mensaje: aceptar
        ? TextosCotizacionCliente.mensajeConfirmarAceptar
        : TextosCotizacionCliente.mensajeConfirmarRechazar,
    textoConfirmar: aceptar ? 'Aceptar' : 'Rechazar',
    peligro: !aceptar,
    icono: aceptar ? Icons.check_circle_outline_rounded : null,
  );
  if (!confirmado) {
    return null;
  }
  alConfirmar?.call();
  try {
    await (aceptar ? repositorio.aceptar(id) : repositorio.rechazar(id));
    return (
      severidad: CfMessageSeverity.success,
      titulo: null,
      texto: aceptar
          ? TextosCotizacionCliente.textoAceptada
          : TextosCotizacionCliente.textoRechazada,
      recargar: true,
    );
  } on ApiException catch (error) {
    if (error.estadoHttp == 409) {
      return (
        severidad: CfMessageSeverity.warning,
        titulo: 'La cotización cambió de estado',
        texto: error.mensaje,
        recargar: true,
      );
    }
    if (error.tipo == TipoErrorApi.noEncontrado) {
      return (
        severidad: CfMessageSeverity.error,
        titulo: null,
        texto: TextosCotizacionCliente.textoNoEncontrada,
        recargar: true,
      );
    }
    return (
      severidad: CfMessageSeverity.error,
      titulo: 'No se pudo enviar tu respuesta',
      texto: error.mensaje,
      recargar: false,
    );
  }
}

/// Servicio, estado, valor y nota de RN-01 de una cotización.
class ResumenCotizacionCliente extends StatelessWidget {
  const ResumenCotizacionCliente({
    required this.cotizacion,
    this.titulo,
    super.key,
  });

  final CotizacionCliente cotizacion;

  /// Título (por defecto, el nombre del servicio).
  final String? titulo;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final c = cotizacion;
    final confirmada = c.precioFinal != null && !c.esEstimada;
    return CfCard(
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
                  titulo ?? c.servicioNombre,
                  style: textos.titleLarge,
                ),
              ),
              EtiquetaEstadoCotizacion(estado: c.estado),
            ],
          ),
          SizedBox(height: tokens.espacioMd),
          Text(
            FormatoMisCotizaciones.valor(c),
            style: textos.headlineSmall?.copyWith(
              color: AppColors.complementario,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (c.precioFinal != null)
            Text(
              'Estimado inicial: ${c.valorEstimado.formateado}',
              style: textos.bodySmall,
            ),
          SizedBox(height: tokens.espacioXs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                confirmada
                    ? Icons.verified_outlined
                    : Icons.info_outline_rounded,
                size: 18,
                color: AppColors.complementario,
              ),
              SizedBox(width: tokens.espacioXs),
              Expanded(
                child: Text(
                  confirmada
                      ? TextosCotizacionCliente.notaConfirmada
                      : TextosCotizacionCliente.notaEstimada,
                  style: textos.bodyMedium,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// «Aceptar» (principal) y «Rechazar» (secundario), solo en ENVIADA.
class AccionesResponderCotizacion extends StatelessWidget {
  const AccionesResponderCotizacion({
    required this.movil,
    required this.procesando,
    required this.alAceptar,
    required this.alRechazar,
    super.key,
  });

  final bool movil;
  final bool procesando;
  final VoidCallback alAceptar;
  final VoidCallback alRechazar;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final aceptar = CfButton(
      key: TextosCotizacionCliente.claveAceptar,
      label: 'Aceptar',
      icon: Icons.check_rounded,
      expanded: movil,
      loading: procesando,
      onPressed: alAceptar,
    );
    final rechazar = CfButton(
      key: TextosCotizacionCliente.claveRechazar,
      label: 'Rechazar',
      icon: Icons.close_rounded,
      variant: CfButtonVariant.outlined,
      expanded: movil,
      onPressed: procesando ? null : alRechazar,
    );
    return CfCard(
      title: '¿Qué quieres hacer?',
      subtitle: 'La administradora ya revisó tu cotización.',
      child: movil
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                aceptar,
                SizedBox(height: tokens.espacioSm),
                rechazar,
              ],
            )
          : Wrap(
              alignment: WrapAlignment.end,
              spacing: tokens.espacioMd,
              runSpacing: tokens.espacioSm,
              children: [rechazar, aceptar],
            ),
    );
  }
}
