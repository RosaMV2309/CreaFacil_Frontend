import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../domain/mis_cotizaciones.dart';
import 'mis_cotizaciones_providers.dart';
import 'widgets/comunes_mis_cotizaciones.dart';
import 'widgets/respuesta_cotizacion.dart';

/// Detalle de una cotización de la clienta, SIN desglose, con «Aceptar» y
/// «Rechazar» cuando está enviada [RF-09][RF-12][RN-01][RN-05][RNF-05].
class MiCotizacionDetallePage extends ConsumerStatefulWidget {
  const MiCotizacionDetallePage({required this.cotizacionId, super.key});

  final String cotizacionId;

  static const titulo = 'Detalle de la cotización';
  static const textoNoEncontrada = TextosCotizacionCliente.textoNoEncontrada;
  static const notaEstimada = TextosCotizacionCliente.notaEstimada;
  static const notaConfirmada = TextosCotizacionCliente.notaConfirmada;
  static const mensajeConfirmarAceptar =
      TextosCotizacionCliente.mensajeConfirmarAceptar;
  static const mensajeConfirmarRechazar =
      TextosCotizacionCliente.mensajeConfirmarRechazar;
  static const textoAceptada = TextosCotizacionCliente.textoAceptada;
  static const textoRechazada = TextosCotizacionCliente.textoRechazada;
  static const anchoMaximo = 760.0;

  static const claveAceptar = TextosCotizacionCliente.claveAceptar;
  static const claveRechazar = TextosCotizacionCliente.claveRechazar;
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
    final repositorio = ref.read(misCotizacionesRepositoryProvider);
    final aviso = await responderCotizacion(
      context,
      repositorio,
      _id,
      aceptar: aceptar,
      // «Procesando» solo después de confirmar en el diálogo.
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
                ResumenCotizacionCliente(cotizacion: c),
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
                  AccionesResponderCotizacion(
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
