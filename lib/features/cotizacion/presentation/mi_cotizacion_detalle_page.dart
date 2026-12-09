import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../domain/mis_cotizaciones.dart';
import 'mis_cotizaciones_providers.dart';
import 'widgets/comunes_mis_cotizaciones.dart';

/// Detalle de una cotización de la clienta, SIN desglose, con «Aceptar» y
/// «Rechazar» cuando está enviada [RF-09][RF-12][RN-01][RN-05][RNF-05].
class MiCotizacionDetallePage extends ConsumerStatefulWidget {
  const MiCotizacionDetallePage({required this.cotizacionId, super.key});

  final String cotizacionId;

  static const titulo = 'Detalle de la cotización';
  static const textoNoEncontrada = 'No encontramos esta cotización';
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
  static const anchoMaximo = 760.0;

  static const claveAceptar = ValueKey('mi-cotizacion-aceptar');
  static const claveRechazar = ValueKey('mi-cotizacion-rechazar');
  static const claveMensaje = ValueKey('mi-cotizacion-mensaje');
  static const claveObservaciones = ValueKey('mi-cotizacion-observaciones');

  @override
  ConsumerState<MiCotizacionDetallePage> createState() =>
      _MiCotizacionDetallePageState();
}

typedef _Aviso = ({CfMessageSeverity severidad, String? titulo, String texto});

class _MiCotizacionDetallePageState
    extends ConsumerState<MiCotizacionDetallePage> {
  _Aviso? _aviso;
  bool _procesando = false;

  String get _id => widget.cotizacionId;

  void _recargar() {
    ref.invalidate(miCotizacionProvider(_id));
    ref.invalidate(misCotizacionesProvider);
  }

  Future<void> _responder({required bool aceptar}) async {
    final confirmado = await CfConfirmDialog.mostrar(
      context,
      titulo: aceptar ? '¿Aceptar la cotización?' : '¿Rechazar la cotización?',
      mensaje: aceptar
          ? MiCotizacionDetallePage.mensajeConfirmarAceptar
          : MiCotizacionDetallePage.mensajeConfirmarRechazar,
      textoConfirmar: aceptar ? 'Aceptar' : 'Rechazar',
      peligro: !aceptar,
      icono: aceptar ? Icons.check_circle_outline_rounded : null,
    );
    if (!confirmado || !mounted) {
      return;
    }
    setState(() {
      _procesando = true;
      _aviso = null;
    });
    final repositorio = ref.read(misCotizacionesRepositoryProvider);
    _Aviso aviso;
    var recargar = true;
    try {
      await (aceptar ? repositorio.aceptar(_id) : repositorio.rechazar(_id));
      aviso = (
        severidad: CfMessageSeverity.success,
        titulo: null,
        texto: aceptar
            ? MiCotizacionDetallePage.textoAceptada
            : MiCotizacionDetallePage.textoRechazada,
      );
    } on ApiException catch (error) {
      if (error.estadoHttp == 409) {
        aviso = (
          severidad: CfMessageSeverity.warning,
          titulo: 'La cotización cambió de estado',
          texto: error.mensaje,
        );
      } else if (error.tipo == TipoErrorApi.noEncontrado) {
        aviso = (
          severidad: CfMessageSeverity.error,
          titulo: null,
          texto: MiCotizacionDetallePage.textoNoEncontrada,
        );
      } else {
        recargar = false;
        aviso = (
          severidad: CfMessageSeverity.error,
          titulo: 'No se pudo enviar tu respuesta',
          texto: error.mensaje,
        );
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _procesando = false;
      _aviso = aviso;
    });
    if (recargar) {
      _recargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final detalle = ref.watch(miCotizacionProvider(_id));
    return Scaffold(
      appBar: AppBar(
        title: const Text(MiCotizacionDetallePage.titulo),
        actions: const [AccionCuenta(), SizedBox(width: 8)],
      ),
      body: SafeArea(child: _cuerpo(detalle)),
    );
  }

  Widget _cuerpo(AsyncValue<CotizacionCliente> detalle) {
    if (detalle.hasError && !detalle.isLoading) {
      final error = detalle.error;
      final noEncontrada =
          error is ApiException && error.tipo == TipoErrorApi.noEncontrado;
      return Center(
        child: SingleChildScrollView(
          child: noEncontrada
              ? CfEmptyState(
                  icon: Icons.search_off_rounded,
                  title: MiCotizacionDetallePage.textoNoEncontrada,
                  message: 'Puede que no exista o que no sea tuya.',
                  action: CfButton(
                    label: 'Volver a mis cotizaciones',
                    icon: Icons.arrow_back_rounded,
                    variant: CfButtonVariant.outlined,
                    onPressed: () => context.go(Rutas.misCotizaciones),
                  ),
                )
              : CfErrorState(
                  title: 'No pudimos cargar la cotización',
                  message: error is ApiException
                      ? error.mensaje
                      : 'Revisa tu conexión e inténtalo de nuevo.',
                  onRetry: _recargar,
                ),
        ),
      );
    }
    final c = detalle.value;
    if (c == null) {
      return const Center(child: CfSpinner(label: 'Cargando la cotización…'));
    }
    final tokens = CfTokens.of(context);
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    return RefreshIndicator(
      onRefresh: () async => _recargar(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(movil ? tokens.espacioMd : tokens.espacioXl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: MiCotizacionDetallePage.anchoMaximo,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_aviso != null) ...[
                  CfMessage(
                    key: MiCotizacionDetallePage.claveMensaje,
                    severity: _aviso!.severidad,
                    title: _aviso!.titulo,
                    text: _aviso!.texto,
                    onClose: () => setState(() => _aviso = null),
                  ),
                  SizedBox(height: tokens.espacioLg),
                ],
                _Resumen(cotizacion: c),
                SizedBox(height: tokens.espacioLg),
                _DatosPedido(cotizacion: c),
                if (c.observacionesAdmin != null) ...[
                  SizedBox(height: tokens.espacioLg),
                  CfCard(
                    key: MiCotizacionDetallePage.claveObservaciones,
                    title: 'Observaciones de la administradora',
                    child: Text(
                      c.observacionesAdmin!,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ],
                if (c.sePuedeResponder) ...[
                  SizedBox(height: tokens.espacioLg),
                  _Acciones(
                    movil: movil,
                    procesando: _procesando,
                    alAceptar: () => _responder(aceptar: true),
                    alRechazar: () => _responder(aceptar: false),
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

/// Servicio, estado, valor y nota de RN-01.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.cotizacion});

  final CotizacionCliente cotizacion;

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
                child: Text(c.servicioNombre, style: textos.titleLarge),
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
                      ? MiCotizacionDetallePage.notaConfirmada
                      : MiCotizacionDetallePage.notaEstimada,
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

/// Lo que pidió la clienta y las fechas.
class _DatosPedido extends StatelessWidget {
  const _DatosPedido({required this.cotizacion});

  final CotizacionCliente cotizacion;

  @override
  Widget build(BuildContext context) {
    final c = cotizacion;
    final medidas = FormatoMisCotizaciones.medidas(c);
    return CfCard(
      title: 'Tu solicitud',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.complejidad != null)
            _Dato('Complejidad', c.complejidad!.etiqueta),
          _Dato('Cantidad', '${c.cantidad}'),
          if (medidas != null) _Dato('Medidas', medidas),
          _Dato('Detalles del diseño', c.detallesDiseno),
          _Dato('Solicitada el', FormatoMisCotizaciones.fecha(c.creadaEn)),
          if (c.enviadaEn != null)
            _Dato('Enviada el', FormatoMisCotizaciones.fecha(c.enviadaEn!)),
          if (c.respondidaEn != null)
            _Dato(
              'Respondida el',
              FormatoMisCotizaciones.fecha(c.respondidaEn!),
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

/// «Aceptar» (principal) y «Rechazar» (secundario), solo en ENVIADA.
class _Acciones extends StatelessWidget {
  const _Acciones({
    required this.movil,
    required this.procesando,
    required this.alAceptar,
    required this.alRechazar,
  });

  final bool movil;
  final bool procesando;
  final VoidCallback alAceptar;
  final VoidCallback alRechazar;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final aceptar = CfButton(
      key: MiCotizacionDetallePage.claveAceptar,
      label: 'Aceptar',
      icon: Icons.check_rounded,
      expanded: movil,
      loading: procesando,
      onPressed: alAceptar,
    );
    final rechazar = CfButton(
      key: MiCotizacionDetallePage.claveRechazar,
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
