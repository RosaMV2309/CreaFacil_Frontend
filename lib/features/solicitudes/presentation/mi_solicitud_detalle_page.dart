import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../cotizacion/presentation/mis_cotizaciones_providers.dart';
import '../../cotizacion/presentation/widgets/comunes_mis_cotizaciones.dart';
import '../../cotizacion/presentation/widgets/respuesta_cotizacion.dart';
import '../../pedidos/presentation/widgets/comunes_pedidos.dart';
import '../domain/solicitud.dart';
import 'solicitudes_providers.dart';

/// Detalle de una solicitud de la clienta: datos, imágenes de referencia
/// (enlaces temporales), su cotización con «Aceptar» y «Rechazar» si está
/// enviada y el enlace al pedido [RF-10][RF-12][RF-14][RN-01][RN-05].
class MiSolicitudDetallePage extends ConsumerStatefulWidget {
  const MiSolicitudDetallePage({required this.solicitudId, super.key});

  final String solicitudId;

  static const titulo = 'Detalle de la solicitud';
  static const textoNoEncontrada = 'No encontramos esta solicitud';
  static const textoSinCotizacion =
      'La administradora revisará tu solicitud y te responderá con un precio.';
  static const textoImagenNoDisponible = 'Imagen no disponible';
  static const anchoMaximo = 760.0;

  /// Recargas automáticas por imágenes caducadas en cada visita.
  static const maximoRecargasAutomaticas = 1;

  static const claveMensaje = ValueKey('mi-solicitud-mensaje');
  static const claveVerPedido = ValueKey('mi-solicitud-ver-pedido');
  static const claveRecargarImagenes = ValueKey('mi-solicitud-recargar-img');
  static ValueKey<String> claveImagen(String id) =>
      ValueKey('mi-solicitud-imagen-$id');

  @override
  ConsumerState<MiSolicitudDetallePage> createState() =>
      _MiSolicitudDetallePageState();
}

typedef _Aviso = ({CfMessageSeverity severidad, String? titulo, String texto});

class _MiSolicitudDetallePageState
    extends ConsumerState<MiSolicitudDetallePage> {
  _Aviso? _aviso;
  bool _procesando = false;
  int _recargasAutomaticas = 0;

  String get _id => widget.solicitudId;

  void _recargar() {
    ref.invalidate(miSolicitudProvider(_id));
    ref.invalidate(misSolicitudesProvider);
    ref.invalidate(misCotizacionesProvider);
  }

  /// Los enlaces de las imágenes caducan (unos minutos): si una falla, se
  /// pide de nuevo el detalle una vez para obtener enlaces nuevos.
  void _alFallarImagen() {
    if (_recargasAutomaticas >=
        MiSolicitudDetallePage.maximoRecargasAutomaticas) {
      return;
    }
    _recargasAutomaticas++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.invalidate(miSolicitudProvider(_id));
      }
    });
  }

  void _recargarImagenes() {
    _recargasAutomaticas = 0;
    ref.invalidate(miSolicitudProvider(_id));
  }

  Future<void> _responder(String cotizacionId, {required bool aceptar}) async {
    final aviso = await responderCotizacion(
      context,
      ref.read(misCotizacionesRepositoryProvider),
      cotizacionId,
      aceptar: aceptar,
      alConfirmar: () => setState(() {
        _procesando = true;
        _aviso = null;
      }),
    );
    if (aviso == null || !mounted) {
      return;
    }
    setState(() {
      _procesando = false;
      _aviso = (
        severidad: aviso.severidad,
        titulo: aviso.titulo,
        texto: aviso.texto,
      );
    });
    if (aviso.recargar) {
      _recargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final detalle = ref.watch(miSolicitudProvider(_id));
    return Scaffold(
      appBar: AppBar(
        title: const Text(MiSolicitudDetallePage.titulo),
        actions: const [AccionCuenta(), SizedBox(width: 8)],
      ),
      body: SafeArea(child: _cuerpo(detalle)),
    );
  }

  Widget _cuerpo(AsyncValue<Solicitud> detalle) {
    if (detalle.hasError && !detalle.isLoading) {
      final error = detalle.error;
      final noEncontrada =
          error is ApiException && error.tipo == TipoErrorApi.noEncontrado;
      return Center(
        child: SingleChildScrollView(
          child: noEncontrada
              ? CfEmptyState(
                  icon: Icons.search_off_rounded,
                  title: MiSolicitudDetallePage.textoNoEncontrada,
                  message: 'Puede que no exista o que no sea tuya.',
                  action: CfButton(
                    label: 'Volver a mis solicitudes',
                    icon: Icons.arrow_back_rounded,
                    variant: CfButtonVariant.outlined,
                    onPressed: () => context.go(Rutas.misSolicitudes),
                  ),
                )
              : CfErrorState(
                  title: 'No pudimos cargar la solicitud',
                  message: error is ApiException
                      ? error.mensaje
                      : 'Revisa tu conexión e inténtalo de nuevo.',
                  onRetry: _recargar,
                ),
        ),
      );
    }
    final s = detalle.value;
    if (s == null) {
      return const Center(child: CfSpinner(label: 'Cargando la solicitud…'));
    }
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    final c = s.cotizacion;
    return RefreshIndicator(
      onRefresh: () async => _recargar(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(movil ? tokens.espacioMd : tokens.espacioXl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: MiSolicitudDetallePage.anchoMaximo,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_aviso != null) ...[
                  CfMessage(
                    key: MiSolicitudDetallePage.claveMensaje,
                    severity: _aviso!.severidad,
                    title: _aviso!.titulo,
                    text: _aviso!.texto,
                    onClose: () => setState(() => _aviso = null),
                  ),
                  SizedBox(height: tokens.espacioLg),
                ],
                CfCard(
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
                              s.servicioNombre,
                              style: textos.titleLarge,
                            ),
                          ),
                          EtiquetaEstadoCotizacion(estado: s.estado),
                        ],
                      ),
                      SizedBox(height: tokens.espacioMd),
                      _Dato(
                        'Fecha deseada',
                        ValidacionesSolicitud.fechaVisible(s.fechaDeseada),
                      ),
                      _Dato(
                        'Enviada el',
                        FormatoMisCotizaciones.fecha(s.creadaEn),
                      ),
                      _Dato('Descripción', s.descripcion),
                    ],
                  ),
                ),
                if (s.imagenes.isNotEmpty) ...[
                  SizedBox(height: tokens.espacioLg),
                  _Imagenes(
                    imagenes: s.imagenes,
                    alFallar: _alFallarImagen,
                    alRecargar: _recargarImagenes,
                  ),
                ],
                if (s.pedido != null) ...[
                  SizedBox(height: tokens.espacioLg),
                  CfCard(
                    title: 'Pedido',
                    child: Wrap(
                      spacing: tokens.espacioMd,
                      runSpacing: tokens.espacioSm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        EtiquetaEstadoPedido(estado: s.pedido!.estado),
                        CfButton(
                          key: MiSolicitudDetallePage.claveVerPedido,
                          label: 'Ver pedido',
                          icon: Icons.inventory_2_outlined,
                          onPressed: () =>
                              context.go(Rutas.miPedido(s.pedido!.id)),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: tokens.espacioLg),
                if (c == null)
                  const CfMessage(
                    text: MiSolicitudDetallePage.textoSinCotizacion,
                  )
                else ...[
                  ResumenCotizacionCliente(cotizacion: c, titulo: 'Cotización'),
                  if (c.observacionesAdmin != null) ...[
                    SizedBox(height: tokens.espacioLg),
                    CfCard(
                      title: 'Observaciones de la administradora',
                      child: Text(
                        c.observacionesAdmin!,
                        style: textos.bodyLarge,
                      ),
                    ),
                  ],
                  if (c.sePuedeResponder) ...[
                    SizedBox(height: tokens.espacioLg),
                    AccionesResponderCotizacion(
                      movil: movil,
                      procesando: _procesando,
                      alAceptar: () => _responder(c.id, aceptar: true),
                      alRechazar: () => _responder(c.id, aceptar: false),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Imágenes de referencia con enlaces temporales del servidor (RN-05).
class _Imagenes extends StatelessWidget {
  const _Imagenes({
    required this.imagenes,
    required this.alFallar,
    required this.alRecargar,
  });

  final List<ImagenSolicitud> imagenes;
  final VoidCallback alFallar;
  final VoidCallback alRecargar;

  static const lado = 140.0;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return CfCard(
      title: 'Imágenes de referencia',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: tokens.espacioSm,
            runSpacing: tokens.espacioSm,
            children: [
              for (final imagen in imagenes)
                SizedBox(
                  key: MiSolicitudDetallePage.claveImagen(imagen.id),
                  width: lado,
                  height: lado,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(tokens.radioMd),
                    child: imagen.url == null
                        ? const _SinImagen()
                        : Image.network(
                            imagen.url!,
                            fit: BoxFit.cover,
                            semanticLabel:
                                'Imagen de referencia ${imagen.orden + 1}',
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.fallback,
                            errorBuilder: (context, error, pila) {
                              alFallar();
                              return const _SinImagen();
                            },
                          ),
                  ),
                ),
            ],
          ),
          SizedBox(height: tokens.espacioSm),
          CfButton(
            key: MiSolicitudDetallePage.claveRecargarImagenes,
            label: 'Volver a cargar las imágenes',
            icon: Icons.refresh_rounded,
            variant: CfButtonVariant.text,
            onPressed: alRecargar,
          ),
        ],
      ),
    );
  }
}

class _SinImagen extends StatelessWidget {
  const _SinImagen();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.secundario.withValues(alpha: 0.45),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, color: AppColors.texto),
          Text(
            MiSolicitudDetallePage.textoImagenNoDisponible,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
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
