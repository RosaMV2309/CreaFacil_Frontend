import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../contacto/presentation/boton_whatsapp.dart';
import '../domain/pago.dart';
import 'pagos_providers.dart';
import 'widgets/comunes_pagos.dart';
import 'widgets/formulario_comprobante.dart';
import 'widgets/historial_pagos.dart';

/// «Pago del pedido»: anticipo y saldo (calculados por el servidor), datos
/// de la cuenta del negocio, plazo, política de devolución, formulario para
/// subir el comprobante e historial de pagos [RN-01][RN-02][RN-05][RNF-05].
///
/// La app no cobra ni mueve dinero: la clienta transfiere desde su banco (o
/// paga en efectivo coordinando con el negocio) y la administradora revisa.
class PagoPedidoPage extends ConsumerStatefulWidget {
  const PagoPedidoPage({required this.pedidoId, super.key});

  final String pedidoId;

  static const titulo = 'Pago del pedido';
  static const textoNoEncontrado = 'No encontramos este pedido';
  static const textoInstrucciones =
      'Haz la transferencia desde tu banco y sube aquí el comprobante. La '
      'administradora lo revisará.';
  static const textoEfectivo =
      'También puedes pagar en efectivo coordinando con el negocio.';
  static const textoEnviado =
      'Comprobante enviado. La administradora lo revisará y verás aquí el '
      'resultado.';
  static const textoEnRevision =
      'Tienes abonos en revisión. Te avisaremos cuando la administradora los '
      'verifique.';
  static const textoConfirmado =
      'El mínimo está confirmado y tu fecha queda reservada. ¡Gracias!';
  static const textoCopiado = 'Número de cuenta copiado.';
  static const anchoMaximo = 760.0;

  static const claveCopiar = ValueKey('pago-copiar-cuenta');
  static const claveCuenta = ValueKey('pago-cuenta');
  static const claveSinCuenta = ValueKey('pago-sin-cuenta');
  static const claveAviso = ValueKey('pago-aviso');
  static const clavePlazo = ValueKey('pago-plazo');
  static const clavePolitica = ValueKey('pago-politica');
  static const claveEstadoMinimo = ValueKey('pago-estado-minimo');
  static const claveFalta = ValueKey('pago-falta-minimo');
  static const claveMaximo = ValueKey('pago-maximo');
  static const claveAsegurado = ValueKey('pago-asegurado');

  @override
  ConsumerState<PagoPedidoPage> createState() => _PagoPedidoPageState();
}

typedef _Aviso = ({CfMessageSeverity severidad, String? titulo, String texto});

class _PagoPedidoPageState extends ConsumerState<PagoPedidoPage> {
  _Aviso? _aviso;

  String get _id => widget.pedidoId;

  void _alEnviar(PagoPedido _) {
    setState(
      () => _aviso = (
        severidad: CfMessageSeverity.success,
        titulo: null,
        texto: PagoPedidoPage.textoEnviado,
      ),
    );
    recargarPagos(ref, _id);
  }

  void _alConflicto(ApiException error) {
    setState(
      () => _aviso = (
        severidad: CfMessageSeverity.warning,
        titulo: 'No se pudo enviar el comprobante',
        texto: error.mensaje,
      ),
    );
    recargarPagos(ref, _id);
  }

  Future<void> _copiar(String numero) async {
    await Clipboard.setData(ClipboardData(text: numero));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text(PagoPedidoPage.textoCopiado)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(pagoPedidoProvider(_id));
    return Scaffold(
      appBar: AppBar(
        title: const Text(PagoPedidoPage.titulo),
        actions: const [AccionCuenta(), SizedBox(width: 8)],
      ),
      body: SafeArea(child: _cuerpo(datos)),
    );
  }

  Widget _cuerpo(AsyncValue<PagoPedido> datos) {
    if (datos.hasError && !datos.isLoading) {
      final error = datos.error;
      final noEncontrado =
          error is ApiException && error.tipo == TipoErrorApi.noEncontrado;
      return Center(
        child: SingleChildScrollView(
          child: noEncontrado
              ? CfEmptyState(
                  icon: Icons.search_off_rounded,
                  title: PagoPedidoPage.textoNoEncontrado,
                  message: 'Puede que no exista o que no sea tuyo.',
                  action: CfButton(
                    label: 'Volver a mis pedidos',
                    icon: Icons.arrow_back_rounded,
                    variant: CfButtonVariant.outlined,
                    onPressed: () => context.go(Rutas.misPedidos),
                  ),
                )
              : CfErrorState(
                  title: 'No pudimos cargar los datos de pago',
                  message: error is ApiException
                      ? error.mensaje
                      : 'Revisa tu conexión e inténtalo de nuevo.',
                  onRetry: () => ref.invalidate(pagoPedidoProvider(_id)),
                ),
        ),
      );
    }
    final p = datos.value;
    if (p == null) {
      return const Center(
        child: CfSpinner(label: 'Cargando los datos de pago.'),
      );
    }
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    final r = p.resumen;
    final anticipoPendiente = !r.anticipoConfirmado;
    final enRevision =
        (r.totalEnRevision?.centavos ?? 0) > 0 ||
        r.estadoAnticipo == EstadoAnticipo.enRevision;
    final maximo = r.maximoPermitido;
    final falta = r.faltaParaMinimo;
    final aviso = _aviso;
    final espacio = SizedBox(height: tokens.espacioLg);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(pagoPedidoProvider(_id).future),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(movil ? tokens.espacioMd : tokens.espacioXl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PagoPedidoPage.anchoMaximo,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (aviso != null) ...[
                  CfMessage(
                    key: PagoPedidoPage.claveAviso,
                    severity: aviso.severidad,
                    title: aviso.titulo,
                    text: aviso.texto,
                    onClose: () => setState(() => _aviso = null),
                  ),
                  espacio,
                ],
                CfCard(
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
                              FormatoPagos.minimo(r),
                              style: textos.headlineSmall?.copyWith(
                                color: AppColors.complementario,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          CfTag(
                            key: PagoPedidoPage.claveEstadoMinimo,
                            label: FormatoPagos.etiquetaMinimo(r),
                            rounded: true,
                            severity: FormatoPagos.severidadAnticipo(
                              r.estadoAnticipo,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: tokens.espacioSm),
                      Text(
                        'Precio acordado: ${p.precioAcordado.formateado}',
                        style: textos.bodyMedium,
                      ),
                      SizedBox(height: tokens.espacioSm),
                      FilaMonto(
                        etiqueta: 'Total confirmado',
                        monto: r.totalPagado.formateado,
                      ),
                      if (r.totalEnRevision case final revision?)
                        FilaMonto(
                          etiqueta: 'En revisión',
                          monto: revision.formateado,
                        ),
                      FilaMonto(
                        etiqueta: 'Saldo pendiente',
                        monto: FormatoPagos.pendiente(r).formateado,
                      ),
                      if (anticipoPendiente &&
                          falta != null &&
                          falta.centavos > 0)
                        Text(
                          FormatoPagos.faltaMinimo(falta),
                          key: PagoPedidoPage.claveFalta,
                          style: textos.bodyMedium,
                        ),
                      if (p.puedeSubirComprobante &&
                          maximo != null &&
                          maximo.centavos > 0) ...[
                        SizedBox(height: tokens.espacioXs),
                        Text(
                          FormatoPagos.puedesAbonar(maximo),
                          key: PagoPedidoPage.claveMaximo,
                          style: textos.titleMedium?.copyWith(
                            color: AppColors.complementario,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (anticipoPendiente && p.anticipoVencido) ...[
                  espacio,
                  CfMessage(
                    key: PagoPedidoPage.clavePlazo,
                    severity: CfMessageSeverity.warning,
                    title: 'Plazo vencido',
                    text: FormatoPagos.vencido(p.anticipoVenceEn),
                  ),
                ] else if (anticipoPendiente && p.anticipoVenceEn != null) ...[
                  espacio,
                  CfMessage(
                    key: PagoPedidoPage.clavePlazo,
                    title: 'Plazo del anticipo',
                    text: FormatoPagos.venceEn(p.anticipoVenceEn!),
                  ),
                ],
                if (r.estadoAnticipo == EstadoAnticipo.confirmado) ...[
                  espacio,
                  const CfMessage(
                    key: PagoPedidoPage.claveAsegurado,
                    severity: CfMessageSeverity.success,
                    title: FormatoPagos.textoAsegurado,
                    text: PagoPedidoPage.textoConfirmado,
                  ),
                ],
                if (enRevision) ...[
                  espacio,
                  const CfMessage(text: PagoPedidoPage.textoEnRevision),
                ],
                if (p.cuenta != null) ...[
                  espacio,
                  _Cuenta(cuenta: p.cuenta!, alCopiar: _copiar),
                ] else if (p.mensajeCuenta != null) ...[
                  espacio,
                  CfCard(
                    key: PagoPedidoPage.claveSinCuenta,
                    title: 'Datos para transferir',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CfMessage(
                          severity: CfMessageSeverity.warning,
                          text: p.mensajeCuenta!,
                        ),
                        SizedBox(height: tokens.espacioMd),
                        BotonWhatsApp(
                          expanded: movil,
                          mensaje:
                              'Hola, quiero pagar el anticipo de mi '
                              'pedido.',
                        ),
                      ],
                    ),
                  ),
                ],
                if (p.puedeSubirComprobante) ...[
                  espacio,
                  const CfMessage(
                    title: '¿Cómo pagar?',
                    text:
                        '${PagoPedidoPage.textoInstrucciones} '
                        '${PagoPedidoPage.textoEfectivo}',
                  ),
                  espacio,
                  FormularioComprobante(
                    // Formulario limpio tras cada abono registrado.
                    key: ValueKey('form-abono-${p.pagos.length}'),
                    pedidoId: _id,
                    resumen: r,
                    alEnviar: _alEnviar,
                    alConflicto: _alConflicto,
                  ),
                ],
                if (p.politicaDevolucion != null) ...[
                  espacio,
                  CfCard(
                    key: PagoPedidoPage.clavePolitica,
                    title: 'Política de devolución',
                    child: Text(
                      p.politicaDevolucion!,
                      style: textos.bodyMedium,
                    ),
                  ),
                ],
                espacio,
                HistorialPagos(pedidoId: _id, pagos: p.pagos),
                espacio,
                Align(
                  alignment: Alignment.centerLeft,
                  child: CfButton(
                    label: 'Volver al pedido',
                    icon: Icons.arrow_back_rounded,
                    variant: CfButtonVariant.outlined,
                    expanded: movil,
                    onPressed: () => context.go(Rutas.miPedido(_id)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cuenta del negocio con «Copiar» para el número (solo se muestra a la
/// clienta dueña que debe algo, RN-05).
class _Cuenta extends StatelessWidget {
  const _Cuenta({required this.cuenta, required this.alCopiar});

  final CuentaBancaria cuenta;
  final ValueChanged<String> alCopiar;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    Widget dato(String etiqueta, String valor, {Widget? accion}) => Padding(
      padding: EdgeInsets.only(bottom: tokens.espacioSm),
      child: Wrap(
        spacing: tokens.espacioSm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(etiqueta, style: textos.labelMedium),
              SelectableText(valor, style: textos.bodyLarge),
            ],
          ),
          ?accion,
        ],
      ),
    );

    return CfCard(
      key: PagoPedidoPage.claveCuenta,
      title: 'Datos para transferir',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          dato('Banco', cuenta.banco),
          dato('Tipo de cuenta', cuenta.tipoCuenta.etiqueta),
          dato(
            'Número de cuenta',
            cuenta.numeroCuenta,
            accion: CfButton(
              key: PagoPedidoPage.claveCopiar,
              label: 'Copiar',
              icon: Icons.copy_rounded,
              variant: CfButtonVariant.text,
              tooltip: 'Copiar el número de cuenta',
              onPressed: () => alCopiar(cuenta.numeroCuenta),
            ),
          ),
          dato('Titular', cuenta.titular),
          dato('Cédula del titular', cuenta.cedulaTitular),
        ],
      ),
    );
  }
}
