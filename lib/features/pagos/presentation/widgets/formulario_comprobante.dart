import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/network/red.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../autenticacion/presentation/autenticacion_providers.dart';
import '../../../solicitudes/data/selector_imagenes.dart';
import '../../../solicitudes/presentation/solicitudes_providers.dart';
import '../../../solicitudes/presentation/widgets/campos_solicitud.dart'
    show TextoErrorCampo;
import '../../domain/pago.dart';
import '../pagos_providers.dart' show pagosRepositoryProvider;
import 'comunes_pagos.dart';

/// Formulario «Subir comprobante» de un abono: monto a transferir (entre lo
/// que quiera la clienta y el tope del servidor), imagen (galería o cámara),
/// número de referencia y fecha del pago. El servidor vuelve a validar todo
/// y decide el tope [RN-02][RN-06].
class FormularioComprobante extends ConsumerStatefulWidget {
  const FormularioComprobante({
    required this.pedidoId,
    required this.resumen,
    required this.alEnviar,
    required this.alConflicto,
    super.key,
  });

  final String pedidoId;

  /// Resumen del servidor: mínimo, en revisión y máximo permitido.
  final ResumenPagos resumen;

  /// 409 que no es un duplicado (anticipo ya en revisión o confirmado,
  /// pedido cancelado).
  final ValueChanged<ApiException> alConflicto;

  /// Se llama con la vista actualizada que devuelve el servidor.
  final ValueChanged<PagoPedido> alEnviar;

  static const clave = ValueKey('form-comprobante');
  static const claveGaleria = ValueKey('comprobante-galeria');
  static const claveCamara = ValueKey('comprobante-camara');
  static const claveQuitar = ValueKey('comprobante-quitar');
  static const clavePrevia = ValueKey('comprobante-previa');
  static const claveReferencia = ValueKey('comprobante-referencia');
  static const claveFecha = ValueKey('comprobante-fecha');
  static const claveFechaTexto = ValueKey('comprobante-fecha-texto');
  static const claveEnviar = ValueKey('comprobante-enviar');
  static const claveError = ValueKey('comprobante-error');
  static const claveMonto = ValueKey('comprobante-monto');
  static const claveMinimo = ValueKey('comprobante-monto-minimo');
  static const claveTotal = ValueKey('comprobante-monto-total');
  static const claveParcial = ValueKey('comprobante-parcial');

  static const textoDuplicado =
      'Este comprobante o esta referencia ya se registraron.';

  @override
  ConsumerState<FormularioComprobante> createState() =>
      _FormularioComprobanteState();
}

class _FormularioComprobanteState extends ConsumerState<FormularioComprobante> {
  final _form = GlobalKey<FormState>();
  final _referencia = TextEditingController();
  final _monto = TextEditingController();
  ImagenReferencia? _imagen;
  DateTime? _fecha;
  bool _eligiendo = false;
  bool _enviando = false;
  bool _intentado = false;
  String? _avisoImagen;
  ApiException? _error;

  @override
  void dispose() {
    _referencia.dispose();
    _monto.dispose();
    super.dispose();
  }

  /// Rellena el monto con un valor del servidor.
  void _rellenar(Precio monto) {
    _monto.text = monto.textoApi;
    setState(() => _limpiarErrorCampo('monto'));
  }

  DateTime get _ahora => ref.read(relojProvider)();

  Future<void> _elegir(OrigenImagen origen) async {
    setState(() {
      _eligiendo = true;
      _avisoImagen = null;
    });
    String? aviso;
    ImagenReferencia? elegida;
    try {
      final lista = await ref
          .read(selectorImagenesProvider)
          .elegir(origen, maximo: 1);
      if (lista.isNotEmpty) {
        final imagen = lista.first;
        if (imagen.tamano > ValidacionesPago.maximoBytes) {
          aviso = ValidacionesPago.mensajeTamano(imagen.nombre);
        } else {
          elegida = imagen;
        }
      }
    } on Object {
      aviso = 'No se pudo abrir la galería o la cámara.';
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _eligiendo = false;
      _avisoImagen = aviso;
      if (elegida != null) {
        _imagen = elegida;
        _limpiarErrorCampo('comprobante');
      }
    });
  }

  void _limpiarErrorCampo(String campo) {
    final e = _error;
    if (e != null &&
        (e.erroresPorCampo.containsKey(campo) ||
            (campo == 'comprobante' && e.estadoHttp == 413))) {
      _error = null;
    }
  }

  Future<void> _elegirFecha() async {
    final ahora = _ahora;
    final hoy = ValidacionesPago.hoy(ahora);
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha ?? hoy,
      firstDate: ValidacionesPago.fechaMinima(ahora),
      lastDate: hoy,
      helpText: 'Fecha del pago',
    );
    if (elegida != null && mounted) {
      setState(() {
        _fecha = elegida;
        _limpiarErrorCampo('fechaPago');
      });
    }
  }

  Future<void> _enviar() async {
    setState(() => _intentado = true);
    final formularioValido = _form.currentState!.validate();
    if (!formularioValido || _imagen == null || _errorFechaLocal != null) {
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final vista = await ref
          .read(pagosRepositoryProvider)
          .subirComprobante(
            widget.pedidoId,
            DatosComprobante(
              referencia: _referencia.text,
              fechaPago: _fecha!,
              comprobante: _imagen!,
              monto: widget.resumen.maximoPermitido == null
                  ? null
                  : Precio.intentar(_monto.text),
            ),
          );
      if (mounted) {
        setState(() => _enviando = false);
        widget.alEnviar(vista);
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      // 409 por estado (p. ej. ya en revisión): lo muestra la pantalla, que
      // vuelve a leer los datos del servidor.
      final porEstado = error.estadoHttp == 409 && !esDuplicado(error);
      setState(() {
        _enviando = false;
        _error = porEstado ? null : error;
      });
      if (porEstado) {
        widget.alConflicto(error);
      }
    }
  }

  String? get _errorFechaLocal =>
      ValidacionesPago.fecha(_fecha, ref.read(relojProvider)());

  /// 409 por referencia o comprobante repetidos (mensajes del servidor).
  static bool esDuplicado(ApiException e) {
    final m = e.mensaje.toLowerCase();
    return e.estadoHttp == 409 &&
        (m.contains('referencia de transferencia ya está registrada') ||
            m.contains('comprobante ya se subió'));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final error = _error;
    final porCampo = error?.erroresPorCampo ?? const <String, String>{};
    final errorImagen =
        _avisoImagen ??
        (error?.estadoHttp == 413 ? error!.mensaje : null) ??
        porCampo['comprobante'] ??
        (_intentado && _imagen == null
            ? ValidacionesPago.mensajeSinComprobante
            : null);
    final errorFecha =
        (_intentado ? _errorFechaLocal : null) ?? porCampo['fechaPago'];
    final errorGeneral =
        error != null && porCampo.isEmpty && error.estadoHttp != 413
        ? error
        : null;
    final ocupado = _enviando || _eligiendo;
    final r = widget.resumen;
    final maximo = r.maximoPermitido;
    final paraMinimo = r.montoParaMinimo;
    final montoEscrito = Precio.intentar(_monto.text);
    final parcial =
        maximo != null &&
        montoEscrito != null &&
        montoEscrito.centavos > 0 &&
        montoEscrito.centavos <= maximo.centavos &&
        r.esParcial(montoEscrito);
    return CfCard(
      key: FormularioComprobante.clave,
      title: 'Subir comprobante',
      subtitle:
          'De cada transferencia que hagas: puedes pagar en varios abonos.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (maximo != null) ...[
              CfInputText(
                key: FormularioComprobante.claveMonto,
                label: 'Monto a transferir',
                hint: 'Por ejemplo, ${maximo.textoApi}',
                helper:
                    'Mínimo para asegurar el pedido: ${r.minimo.formateado}. '
                    'Puedes abonar hasta ${maximo.formateado}.',
                controller: _monto,
                enabled: !_enviando,
                prefixIcon: Icons.attach_money_rounded,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                validator: (v) => ValidacionesPago.monto(v, maximo),
                errorText: porCampo['monto'],
                onChanged: (_) => setState(() => _limpiarErrorCampo('monto')),
              ),
              SizedBox(height: tokens.espacioSm),
              Wrap(
                spacing: tokens.espacioSm,
                runSpacing: tokens.espacioSm,
                children: [
                  if (paraMinimo != null)
                    CfButton(
                      key: FormularioComprobante.claveMinimo,
                      label: 'Pagar el mínimo (${paraMinimo.formateado})',
                      icon: Icons.flag_outlined,
                      variant: CfButtonVariant.outlined,
                      onPressed: _enviando ? null : () => _rellenar(paraMinimo),
                    ),
                  CfButton(
                    key: FormularioComprobante.claveTotal,
                    label: 'Pagar el total (${maximo.formateado})',
                    icon: Icons.done_all_rounded,
                    variant: CfButtonVariant.outlined,
                    onPressed: _enviando ? null : () => _rellenar(maximo),
                  ),
                ],
              ),
              if (parcial) ...[
                SizedBox(height: tokens.espacioSm),
                CfMessage(
                  key: FormularioComprobante.claveParcial,
                  severity: CfMessageSeverity.warning,
                  text: ValidacionesPago.textoParcial(r.minimo),
                ),
              ],
              SizedBox(height: tokens.espacioLg),
            ],
            Semantics(
              header: true,
              child: Text('Imagen del comprobante', style: textos.titleSmall),
            ),
            SizedBox(height: tokens.espacioXs),
            Text(ValidacionesPago.avisoComprobante, style: textos.bodySmall),
            SizedBox(height: tokens.espacioSm),
            Wrap(
              spacing: tokens.espacioSm,
              runSpacing: tokens.espacioSm,
              children: [
                CfButton(
                  key: FormularioComprobante.claveGaleria,
                  label: _imagen == null ? 'Galería' : 'Cambiar (galería)',
                  icon: Icons.photo_library_outlined,
                  variant: CfButtonVariant.outlined,
                  loading: _eligiendo,
                  onPressed: ocupado
                      ? null
                      : () => _elegir(OrigenImagen.galeria),
                ),
                CfButton(
                  key: FormularioComprobante.claveCamara,
                  label: 'Cámara',
                  icon: Icons.photo_camera_outlined,
                  variant: CfButtonVariant.outlined,
                  onPressed: ocupado
                      ? null
                      : () => _elegir(OrigenImagen.camara),
                ),
              ],
            ),
            if (_imagen != null) ...[
              SizedBox(height: tokens.espacioMd),
              _VistaPrevia(
                imagen: _imagen!,
                alQuitar: ocupado ? null : () => setState(() => _imagen = null),
              ),
            ],
            if (errorImagen != null) TextoErrorCampo(errorImagen),
            SizedBox(height: tokens.espacioLg),
            CfInputText(
              key: FormularioComprobante.claveReferencia,
              label: 'Número de referencia',
              hint: 'Por ejemplo, 123456789',
              helper: 'Aparece en el comprobante de tu banco.',
              controller: _referencia,
              enabled: !_enviando,
              maxLength: 40,
              prefixIcon: Icons.tag_rounded,
              textInputAction: TextInputAction.done,
              validator: ValidacionesPago.referencia,
              errorText: porCampo['referencia'],
              onChanged: (_) {
                if (error != null &&
                    (porCampo.containsKey('referencia') ||
                        esDuplicado(error))) {
                  setState(() => _error = null);
                }
              },
            ),
            SizedBox(height: tokens.espacioMd),
            Semantics(
              header: true,
              child: Text('Fecha del pago', style: textos.titleSmall),
            ),
            SizedBox(height: tokens.espacioXs),
            Text(
              'El día en que hiciste la transferencia (no puede ser futura).',
              style: textos.bodySmall,
            ),
            SizedBox(height: tokens.espacioSm),
            Wrap(
              spacing: tokens.espacioMd,
              runSpacing: tokens.espacioSm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _fecha == null ? 'Sin elegir' : FormatoPagos.fecha(_fecha!),
                  key: FormularioComprobante.claveFechaTexto,
                  style: textos.titleMedium,
                ),
                CfButton(
                  key: FormularioComprobante.claveFecha,
                  label: _fecha == null ? 'Elegir fecha' : 'Cambiar fecha',
                  icon: Icons.event_outlined,
                  variant: CfButtonVariant.outlined,
                  onPressed: _enviando ? null : _elegirFecha,
                ),
              ],
            ),
            if (errorFecha != null) TextoErrorCampo(errorFecha),
            if (errorGeneral != null) ...[
              SizedBox(height: tokens.espacioLg),
              CfMessage(
                key: FormularioComprobante.claveError,
                severity: CfMessageSeverity.error,
                title: esDuplicado(errorGeneral)
                    ? FormularioComprobante.textoDuplicado
                    : 'No se pudo enviar el comprobante',
                text: errorGeneral.mensaje,
              ),
            ],
            SizedBox(height: tokens.espacioLg),
            Align(
              alignment: Alignment.centerLeft,
              child: CfButton(
                key: FormularioComprobante.claveEnviar,
                label: 'Enviar comprobante',
                icon: Icons.upload_rounded,
                loading: _enviando,
                onPressed: _eligiendo ? null : _enviar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VistaPrevia extends StatelessWidget {
  const _VistaPrevia({required this.imagen, required this.alQuitar});

  final ImagenReferencia imagen;
  final VoidCallback? alQuitar;

  static const alto = 200.0;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return Column(
      key: FormularioComprobante.clavePrevia,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: alto,
          constraints: const BoxConstraints(maxWidth: 320),
          decoration: BoxDecoration(
            color: AppColors.fondo,
            border: Border.all(color: AppColors.borde),
            borderRadius: BorderRadius.circular(tokens.radioMd),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.memory(
            imagen.bytes,
            fit: BoxFit.contain,
            semanticLabel: 'Vista previa del comprobante',
            errorBuilder: (_, _, _) => const Center(
              child: Icon(
                Icons.image_outlined,
                size: 40,
                color: AppColors.complementario,
              ),
            ),
          ),
        ),
        SizedBox(height: tokens.espacioXs),
        Wrap(
          spacing: tokens.espacioSm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(imagen.nombre, style: textos.bodySmall),
            CfButton(
              key: FormularioComprobante.claveQuitar,
              label: 'Quitar',
              icon: Icons.close_rounded,
              variant: CfButtonVariant.text,
              onPressed: alQuitar,
            ),
          ],
        ),
      ],
    );
  }
}
