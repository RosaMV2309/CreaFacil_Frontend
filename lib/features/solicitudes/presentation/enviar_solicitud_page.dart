import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/autenticacion_providers.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../autenticacion/presentation/widgets/mensaje_error_api.dart';
import '../../catalogo/domain/catalogo.dart';
import '../../catalogo/presentation/catalogo_providers.dart';
import '../../catalogo/presentation/ficha_servicio_page.dart';
import '../domain/solicitud.dart';
import 'solicitudes_providers.dart';
import 'widgets/campos_solicitud.dart';
import 'widgets/exito_solicitud.dart';

/// «Enviar solicitud» de un servicio que no se cotiza en la app: solo
/// descripción, fecha deseada e imágenes. La administradora responde con
/// un precio (RF-11) [RF-10][RN-05][RNF-05]. Ruta protegida.
class EnviarSolicitudPage extends ConsumerWidget {
  const EnviarSolicitudPage({required this.servicioId, super.key});

  final String servicioId;

  static const titulo = 'Enviar solicitud';
  static const avisoPrecio =
      'Este servicio no tiene un estimado en la app. La administradora '
      'revisará tu solicitud y te responderá con un precio.';
  static const anchoMaximo = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ficha = ref.watch(fichaServicioProvider(servicioId));
    return Scaffold(
      appBar: AppBar(
        title: const Text(titulo),
        actions: const [AccionCuenta(), SizedBox(width: 8)],
      ),
      body: SafeArea(child: _cuerpo(context, ref, ficha)),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<FichaServicio> ficha,
  ) {
    if (ficha.hasError && !ficha.isLoading) {
      final error = ficha.error;
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: servicioNoDisponible(error)
              ? CfEmptyState(
                  icon: Icons.search_off_rounded,
                  title: FichaServicioPage.textoNoDisponible,
                  action: CfButton(
                    label: 'Volver al catálogo',
                    icon: Icons.arrow_back_rounded,
                    variant: CfButtonVariant.outlined,
                    onPressed: () => context.go(Rutas.catalogo),
                  ),
                )
              : CfErrorState(
                  title: 'No pudimos cargar el servicio',
                  message: error is ApiException
                      ? error.mensaje
                      : 'Revisa tu conexión e inténtalo de nuevo.',
                  onRetry: () =>
                      ref.invalidate(fichaServicioProvider(servicioId)),
                ),
        ),
      );
    }
    final datos = ficha.value;
    if (datos == null) {
      return const Center(child: CfSpinner(label: 'Cargando el servicio…'));
    }
    return FormularioSolicitud(ficha: datos);
  }
}

/// Formulario de la solicitud sin cotización.
class FormularioSolicitud extends ConsumerStatefulWidget {
  const FormularioSolicitud({required this.ficha, super.key});

  final FichaServicio ficha;

  static const claveDescripcion = ValueKey('solicitud-descripcion');
  static const claveEnviar = ValueKey('solicitud-enviar');

  @override
  ConsumerState<FormularioSolicitud> createState() =>
      _FormularioSolicitudState();
}

class _FormularioSolicitudState extends ConsumerState<FormularioSolicitud> {
  final _formulario = GlobalKey<FormState>();
  final _descripcion = TextEditingController();
  DateTime? _fecha;
  List<ImagenReferencia> _imagenes = const [];
  bool _enviando = false;
  ApiException? _error;
  Solicitud? _enviada;

  @override
  void dispose() {
    _descripcion.dispose();
    super.dispose();
  }

  void _limpiarError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  Future<void> _enviar() async {
    if (_enviando) {
      return;
    }
    setState(() => _error = null);
    if (!_formulario.currentState!.validate()) {
      return;
    }
    setState(() => _enviando = true);
    try {
      final enviada = await ref
          .read(solicitudesRepositoryProvider)
          .crear(
            DatosSolicitud(
              servicioId: widget.ficha.id,
              descripcion: _descripcion.text.trim(),
              fechaDeseada: _fecha!,
              imagenes: _imagenes,
            ),
          );
      if (mounted) {
        setState(() => _enviada = enviada);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) {
        setState(() => _enviando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    return SingleChildScrollView(
      padding: EdgeInsets.all(movil ? tokens.espacioLg : tokens.espacioXl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: EnviarSolicitudPage.anchoMaximo,
          ),
          child: _enviada == null
              ? _formularioCompleto(context)
              : ExitoSolicitud(
                  solicitud: _enviada!,
                  servicioId: widget.ficha.id,
                ),
        ),
      ),
    );
  }

  Widget _formularioCompleto(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final porCampo = _error?.erroresPorCampo ?? const <String, String>{};
    final mensaje = _error == null ? null : MensajeErrorApi.desde(_error!);
    return Form(
      key: _formulario,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(widget.ficha.nombre, style: textos.headlineSmall),
          ),
          SizedBox(height: tokens.espacioSm),
          const CfMessage(text: EnviarSolicitudPage.avisoPrecio),
          SizedBox(height: tokens.espacioLg),
          CfCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CfTextarea(
                  key: FormularioSolicitud.claveDescripcion,
                  controller: _descripcion,
                  label: 'Descripción del trabajo',
                  helper:
                      'Medidas, colores, temática o textos (de 10 a 2000 '
                      'caracteres).',
                  maxLength: ValidacionesSolicitud.descripcionMaximo,
                  validator: ValidacionesSolicitud.descripcion,
                  errorText: porCampo['descripcion'],
                  onChanged: (_) => _limpiarError(),
                ),
                SizedBox(height: tokens.espacioXl),
                CampoFechaDeseada(
                  ahora: ref.watch(relojProvider)(),
                  initialValue: _fecha,
                  errorServidor: porCampo['fechaDeseada'],
                  habilitado: !_enviando,
                  alCambiar: (fecha) {
                    setState(() => _fecha = fecha);
                    _limpiarError();
                  },
                ),
                SizedBox(height: tokens.espacioXl),
                CampoImagenesReferencia(
                  imagenes: _imagenes,
                  habilitado: !_enviando,
                  errorServidor: _error == null
                      ? null
                      : errorImagenesServidor(_error!),
                  alCambiar: (imagenes) {
                    setState(() => _imagenes = imagenes);
                    _limpiarError();
                  },
                ),
              ],
            ),
          ),
          if (mensaje != null) ...[
            SizedBox(height: tokens.espacioLg),
            CfMessage(
              severity: CfMessageSeverity.error,
              title: mensaje.titulo ?? 'No se pudo enviar la solicitud',
              text: mensaje.texto,
            ),
          ],
          SizedBox(height: tokens.espacioLg),
          CfButton(
            key: FormularioSolicitud.claveEnviar,
            label: 'Enviar solicitud',
            icon: Icons.send_rounded,
            expanded: true,
            loading: _enviando,
            onPressed: _enviando ? null : _enviar,
          ),
        ],
      ),
    );
  }
}
