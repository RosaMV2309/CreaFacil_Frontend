import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/autenticacion_providers.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../autenticacion/presentation/widgets/mensaje_error_api.dart';
import '../../catalogo/domain/catalogo.dart';
import '../../catalogo/presentation/catalogo_providers.dart';
import '../../catalogo/presentation/ficha_servicio_page.dart';
import '../../contacto/presentation/boton_whatsapp.dart';
import '../../solicitudes/domain/solicitud.dart';
import '../../solicitudes/presentation/solicitudes_providers.dart';
import '../../solicitudes/presentation/widgets/campos_solicitud.dart';
import '../../solicitudes/presentation/widgets/exito_solicitud.dart';
import 'cotizacion_providers.dart';

/// «Pedir cotización» de un servicio [RF-06][RF-07][RF-10][RN-01][RN-05]
/// [RNF-05].
///
/// - Calcular el estimado no pide sesión; el valor lo da siempre el servidor
///   (la app no calcula precios).
/// - Enviar exige sesión: sin ella, se guarda lo escrito, se va a iniciar
///   sesión y se vuelve aquí con los mismos datos. Se envía una SOLICITUD
///   (`POST /solicitudes`) con la fecha deseada, las imágenes de referencia
///   y los datos de la cotización estimada.
class PedirCotizacionPage extends ConsumerWidget {
  const PedirCotizacionPage({required this.servicioId, super.key});

  final String servicioId;

  static const titulo = 'Pedir cotización';
  static const textoWhatsApp = 'Este servicio se cotiza por WhatsApp';
  static const textoCalcular = 'Calcular estimado';
  static const textoEnviar = 'Enviar solicitud de cotización';
  static const notaEstimado =
      'Es un valor aproximado. El precio final lo confirma la administradora.';
  static const notaMedidas =
      'Las medidas se guardan para la administradora, pero no cambian el '
      'estimado.';
  static const textoSinSesion =
      'Para enviar la solicitud debes iniciar sesión o crear una cuenta. '
      'Conservaremos lo que escribiste.';
  static const textoExito = ExitoSolicitud.texto;
  static const textoEnviarSolicitud = 'Enviar solicitud';
  static const claveEnviarSolicitud = ValueKey('cotizar-enviar-solicitud');
  static const textoLimite =
      'Hiciste muchos cálculos seguidos. Espera un minuto y vuelve a '
      'intentarlo.';
  static const anchoMaximo = 760.0;

  static const claveCantidad = ValueKey('cotizar-cantidad');
  static const claveAncho = ValueKey('cotizar-ancho');
  static const claveAlto = ValueKey('cotizar-alto');
  static const claveDetalles = ValueKey('cotizar-detalles');
  static const claveCalcular = ValueKey('cotizar-calcular');
  static const claveEnviar = ValueKey('cotizar-enviar');
  static const claveEstimado = ValueKey('cotizar-estimado');
  static const claveExito = ValueKey('cotizar-exito');
  static const claveVerMisCotizaciones = ValueKey('cotizar-ver-mis');

  /// «Estimado: $ 10,30».
  static String textoEstimado(Precio valor) => 'Estimado: ${valor.formateado}';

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
      if (servicioNoDisponible(error)) {
        return _centrado(
          CfEmptyState(
            icon: Icons.search_off_rounded,
            title: FichaServicioPage.textoNoDisponible,
            action: CfButton(
              label: 'Volver al catálogo',
              icon: Icons.arrow_back_rounded,
              variant: CfButtonVariant.outlined,
              onPressed: () => context.go(Rutas.catalogo),
            ),
          ),
        );
      }
      return _centrado(
        CfErrorState(
          title: 'No pudimos cargar el servicio',
          message: error is ApiException
              ? error.mensaje
              : 'Revisa tu conexión e inténtalo de nuevo.',
          onRetry: () => ref.invalidate(fichaServicioProvider(servicioId)),
        ),
      );
    }
    final datos = ficha.value;
    if (datos == null) {
      return const Center(child: CfSpinner(label: 'Cargando el servicio…'));
    }
    if (!datos.sePuedeCotizar) {
      return _centrado(
        CfEmptyState(
          icon: Icons.chat_outlined,
          title: textoWhatsApp,
          message:
              'Escríbenos o envía una solicitud y la administradora te '
              'responderá con un precio.',
          action: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              CfButton(
                key: claveEnviarSolicitud,
                label: textoEnviarSolicitud,
                icon: Icons.send_rounded,
                onPressed: () => context.go(Rutas.solicitarServicio(datos.id)),
              ),
              BotonWhatsApp(
                mensaje: FichaServicioPage.mensajeWhatsApp(datos.nombre),
              ),
            ],
          ),
        ),
      );
    }
    return FormularioCotizacion(ficha: datos);
  }

  Widget _centrado(Widget hijo) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: hijo,
    ),
  );
}

/// Formulario de la cotización de un servicio cotizable.
class FormularioCotizacion extends ConsumerStatefulWidget {
  const FormularioCotizacion({required this.ficha, super.key});

  final FichaServicio ficha;

  @override
  ConsumerState<FormularioCotizacion> createState() =>
      _FormularioCotizacionState();
}

class _FormularioCotizacionState extends ConsumerState<FormularioCotizacion> {
  final _formulario = GlobalKey<FormState>();
  late final TextEditingController _cantidad;
  late final TextEditingController _ancho;
  late final TextEditingController _alto;
  late final TextEditingController _detalles;
  late Complejidad _complejidad;

  /// Ids elegidos; `null` = todos (por defecto).
  Set<String>? _elegidos;

  bool _detallesObligatorios = false;
  String? _errorMateriales;
  Map<String, String> _erroresServidor = const {};
  Precio? _estimado;
  ApiException? _error;
  bool _calculando = false;
  bool _enviando = false;
  Solicitud? _enviada;
  DateTime? _fecha;
  List<ImagenReferencia> _imagenes = const [];

  FichaServicio get _ficha => widget.ficha;

  List<MaterialCotizable> get _materiales =>
      _ficha.materialesCotizables ?? const [];

  Set<String> get _seleccion =>
      _elegidos ?? {for (final m in _materiales) m.id};

  @override
  void initState() {
    super.initState();
    final borrador =
        ref.read(borradoresCotizacionProvider)[_ficha.id] ??
        const BorradorCotizacion();
    _complejidad = borrador.complejidad;
    _cantidad = TextEditingController(text: borrador.cantidad);
    _ancho = TextEditingController(text: borrador.ancho);
    _alto = TextEditingController(text: borrador.alto);
    _detalles = TextEditingController(text: borrador.detalles);
    _fecha = borrador.fechaDeseada;
    _imagenes = borrador.imagenes;
    // Solo se conservan ids que siguen siendo de la receta.
    _elegidos = borrador.materiales?.intersection({
      for (final m in _materiales) m.id,
    });
  }

  @override
  void dispose() {
    _cantidad.dispose();
    _ancho.dispose();
    _alto.dispose();
    _detalles.dispose();
    super.dispose();
  }

  void _guardarBorrador() => ref
      .read(borradoresCotizacionProvider.notifier)
      .guardar(
        _ficha.id,
        BorradorCotizacion(
          complejidad: _complejidad,
          cantidad: _cantidad.text,
          ancho: _ancho.text,
          alto: _alto.text,
          detalles: _detalles.text,
          materiales: _elegidos,
          fechaDeseada: _fecha,
          imagenes: _imagenes,
        ),
      );

  /// Un estimado anterior deja de valer en cuanto cambia un dato.
  void _alCambiar() {
    if (_estimado != null || _error != null || _erroresServidor.isNotEmpty) {
      setState(() {
        _estimado = null;
        _error = null;
        _erroresServidor = const {};
      });
    }
  }

  String? _opcional(TextEditingController c) {
    final texto = c.text.trim();
    return texto.isEmpty ? null : texto;
  }

  DatosCotizacion _datos() => DatosCotizacion(
    servicioId: _ficha.id,
    complejidad: _complejidad,
    cantidad: int.parse(_cantidad.text.trim()),
    anchoCm: _opcional(_ancho),
    altoCm: _opcional(_alto),
    // Con la API anterior (sin la lista) no se envían: usa toda la receta.
    materialIds: _ficha.materialesCotizables == null
        ? null
        : [
            for (final m in _materiales)
              if (_seleccion.contains(m.id)) m.id,
          ],
    detallesDiseno: _opcional(_detalles),
  );

  bool _validar({required bool envio}) {
    setState(() {
      _detallesObligatorios = envio;
      _errorMateriales =
          _ficha.materialesCotizables != null && _seleccion.isEmpty
          ? ValidacionesCotizacion.mensajeMateriales
          : null;
      _erroresServidor = const {};
      _error = null;
    });
    final valido = _formulario.currentState!.validate();
    return valido && _errorMateriales == null;
  }

  void _mostrarError(ApiException error) {
    final porCampo = error.erroresPorCampo;
    setState(() {
      _error = error;
      _erroresServidor = porCampo;
      final material = porCampo.entries
          .where((e) => e.key.startsWith('materialIds'))
          .map((e) => e.value)
          .firstOrNull;
      if (material != null) {
        _errorMateriales = material;
      }
    });
  }

  Future<void> _calcular() async {
    if (_calculando || _enviando || !_validar(envio: false)) {
      return;
    }
    setState(() {
      _calculando = true;
      _estimado = null;
    });
    try {
      final valor = await ref
          .read(cotizacionRepositoryProvider)
          .calcular(_datos());
      if (mounted) {
        setState(() => _estimado = valor);
      }
    } on ApiException catch (e) {
      if (mounted) {
        _mostrarError(e);
      }
    } finally {
      if (mounted) {
        setState(() => _calculando = false);
      }
    }
  }

  Future<void> _enviar() async {
    if (_calculando || _enviando) {
      return;
    }
    if (ref.read(usuarioActualProvider) == null) {
      _guardarBorrador();
      context.go(Rutas.accesoDesde(Rutas.cotizarServicio(_ficha.id)));
      return;
    }
    if (!_validar(envio: true)) {
      return;
    }
    // Por si la sesión caduca durante el envío y hay que volver a entrar.
    _guardarBorrador();
    setState(() => _enviando = true);
    try {
      final datos = _datos();
      final enviada = await ref
          .read(solicitudesRepositoryProvider)
          .crear(
            DatosSolicitud(
              servicioId: _ficha.id,
              descripcion: _detalles.text.trim(),
              fechaDeseada: _fecha!,
              imagenes: _imagenes,
              cotizacion: datos,
            ),
          );
      ref.read(borradoresCotizacionProvider.notifier).descartar(_ficha.id);
      if (mounted) {
        setState(() => _enviada = enviada);
      }
    } on ApiException catch (e) {
      if (mounted) {
        _mostrarError(e);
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
    return LayoutBuilder(
      builder: (context, restricciones) {
        final tamano = PuntosCorte.de(restricciones.maxWidth);
        final margen = tamano == TamanoPantalla.movil
            ? tokens.espacioLg
            : tokens.espacioXl;
        return SingleChildScrollView(
          padding: EdgeInsets.all(margen),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: PedirCotizacionPage.anchoMaximo,
              ),
              child: _enviada == null
                  ? _formularioCompleto(context, tamano)
                  : ExitoSolicitud(
                      solicitud: _enviada!,
                      servicioId: _ficha.id,
                      extra: _enviada!.cotizacion == null
                          ? null
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _ResultadoEstimado(
                                  valor: _enviada!.cotizacion!.valorEstimado,
                                ),
                                SizedBox(height: tokens.espacioSm),
                                CfButton(
                                  key: PedirCotizacionPage
                                      .claveVerMisCotizaciones,
                                  label: 'Ver mis cotizaciones',
                                  icon: Icons.request_quote_outlined,
                                  variant: CfButtonVariant.outlined,
                                  expanded: true,
                                  onPressed: () =>
                                      context.go(Rutas.misCotizaciones),
                                ),
                              ],
                            ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _formularioCompleto(BuildContext context, TamanoPantalla tamano) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final ancho = tamano != TamanoPantalla.movil;
    final sinSesion = ref.watch(usuarioActualProvider) == null;
    final ocupado = _calculando || _enviando;

    final campoAncho = CfInputText(
      key: PedirCotizacionPage.claveAncho,
      controller: _ancho,
      label: 'Ancho (cm, opcional)',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
      maxLength: 8,
      validator: ValidacionesCotizacion.medida,
      errorText: _erroresServidor['anchoCm'],
      onChanged: (_) => _alCambiar(),
    );
    final campoAlto = CfInputText(
      key: PedirCotizacionPage.claveAlto,
      controller: _alto,
      label: 'Alto (cm, opcional)',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
      maxLength: 8,
      validator: ValidacionesCotizacion.medida,
      errorText: _erroresServidor['altoCm'],
      onChanged: (_) => _alCambiar(),
    );

    final botones = [
      CfButton(
        key: PedirCotizacionPage.claveCalcular,
        label: PedirCotizacionPage.textoCalcular,
        icon: Icons.calculate_outlined,
        variant: CfButtonVariant.secondary,
        expanded: true,
        loading: _calculando,
        onPressed: ocupado ? null : _calcular,
      ),
      CfButton(
        key: PedirCotizacionPage.claveEnviar,
        label: PedirCotizacionPage.textoEnviar,
        icon: Icons.send_rounded,
        expanded: true,
        loading: _enviando,
        onPressed: ocupado ? null : _enviar,
      ),
    ];

    return Form(
      key: _formulario,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(_ficha.nombre, style: textos.headlineSmall),
          ),
          SizedBox(height: tokens.espacioXs),
          Text(
            'Cuéntanos cómo lo quieres y te damos un valor aproximado.',
            style: textos.bodyMedium,
          ),
          SizedBox(height: tokens.espacioLg),
          CfCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CfSelectButton<Complejidad>(
                  label: 'Complejidad del diseño',
                  value: _complejidad,
                  onChanged: ocupado
                      ? null
                      : (c) {
                          setState(() => _complejidad = c);
                          _alCambiar();
                        },
                  options: [
                    for (final c in Complejidad.values)
                      CfSelectOption(
                        value: c,
                        label: c.etiqueta,
                        description: c.explicacion,
                      ),
                  ],
                ),
                SizedBox(height: tokens.espacioXl),
                CfInputText(
                  key: PedirCotizacionPage.claveCantidad,
                  controller: _cantidad,
                  label: 'Cantidad',
                  helper: 'De 1 a 100 unidades.',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 3,
                  validator: ValidacionesCotizacion.cantidad,
                  errorText: _erroresServidor['cantidad'],
                  onChanged: (_) => _alCambiar(),
                ),
                SizedBox(height: tokens.espacioLg),
                if (ancho)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: campoAncho),
                      SizedBox(width: tokens.espacioMd),
                      Expanded(child: campoAlto),
                    ],
                  )
                else ...[
                  campoAncho,
                  SizedBox(height: tokens.espacioLg),
                  campoAlto,
                ],
                SizedBox(height: tokens.espacioXs),
                Text(PedirCotizacionPage.notaMedidas, style: textos.bodySmall),
                SizedBox(height: tokens.espacioXl),
                _materialesElegibles(context),
                SizedBox(height: tokens.espacioXl),
                CfTextarea(
                  key: PedirCotizacionPage.claveDetalles,
                  controller: _detalles,
                  label: 'Detalles del diseño',
                  helper:
                      'Colores, temática, personajes o textos. Opcional para '
                      'calcular; obligatorio para enviar (de 10 a 2000 '
                      'caracteres).',
                  maxLength: ValidacionesCotizacion.detallesMaximo,
                  validator: (texto) => ValidacionesCotizacion.detalles(
                    texto,
                    obligatorios: _detallesObligatorios,
                  ),
                  errorText:
                      _erroresServidor['detallesDiseno'] ??
                      _erroresServidor['descripcion'],
                  onChanged: (_) => _alCambiar(),
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.espacioLg),
          CfCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CampoFechaDeseada(
                  ahora: ref.watch(relojProvider)(),
                  initialValue: _fecha,
                  obligatoria: () => _detallesObligatorios,
                  errorServidor: _erroresServidor['fechaDeseada'],
                  habilitado: !ocupado,
                  alCambiar: (fecha) {
                    setState(() => _fecha = fecha);
                    _alCambiar();
                  },
                ),
                SizedBox(height: tokens.espacioXl),
                CampoImagenesReferencia(
                  imagenes: _imagenes,
                  habilitado: !ocupado,
                  errorServidor: _error == null
                      ? null
                      : errorImagenesServidor(_error!),
                  alCambiar: (imagenes) {
                    setState(() => _imagenes = imagenes);
                    _alCambiar();
                  },
                ),
              ],
            ),
          ),
          if (_estimado != null) ...[
            SizedBox(height: tokens.espacioLg),
            _ResultadoEstimado(
              key: PedirCotizacionPage.claveEstimado,
              valor: _estimado!,
            ),
          ],
          if (_error != null) ...[
            SizedBox(height: tokens.espacioLg),
            ..._mensajeError(context, _error!),
          ],
          SizedBox(height: tokens.espacioLg),
          if (sinSesion) ...[
            const CfMessage(text: PedirCotizacionPage.textoSinSesion),
            SizedBox(height: tokens.espacioMd),
          ],
          if (ancho)
            Row(
              children: [
                Expanded(child: botones[0]),
                SizedBox(width: tokens.espacioMd),
                Expanded(child: botones[1]),
              ],
            )
          else ...[
            botones[0],
            SizedBox(height: tokens.espacioSm),
            botones[1],
          ],
        ],
      ),
    );
  }

  Widget _materialesElegibles(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final titulo = Semantics(
      header: true,
      child: Text('Materiales', style: textos.titleSmall),
    );
    if (_ficha.materialesCotizables == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titulo,
          SizedBox(height: tokens.espacioXs),
          Text(
            'Se usarán los materiales habituales del servicio.',
            style: textos.bodyMedium,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titulo,
        SizedBox(height: tokens.espacioXs),
        Text(
          'Desmarca los que no quieras. Elige al menos uno.',
          style: textos.bodySmall,
        ),
        SizedBox(height: tokens.espacioXs),
        Wrap(
          spacing: tokens.espacioSm,
          children: [
            for (final m in _materiales)
              CfCheckbox(
                label: m.nombre,
                value: _seleccion.contains(m.id),
                onChanged: _calculando || _enviando
                    ? null
                    : (marcado) {
                        final nueva = {..._seleccion};
                        marcado ? nueva.add(m.id) : nueva.remove(m.id);
                        setState(() {
                          _elegidos = nueva;
                          _errorMateriales = null;
                        });
                        _alCambiar();
                      },
              ),
          ],
        ),
        if (_errorMateriales != null)
          Padding(
            padding: EdgeInsets.only(top: tokens.espacioXs),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: AppColors.primario,
                ),
                SizedBox(width: tokens.espacioXs),
                Expanded(
                  child: Text(
                    _errorMateriales!,
                    style: textos.bodySmall?.copyWith(
                      color: AppColors.texto,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _mensajeError(BuildContext context, ApiException error) {
    final tokens = CfTokens.of(context);
    if (error.codigo == 'NO_COTIZABLE') {
      return [
        CfMessage(
          severity: CfMessageSeverity.warning,
          title: PedirCotizacionPage.textoWhatsApp,
          text: error.mensaje,
        ),
        SizedBox(height: tokens.espacioSm),
        BotonWhatsApp(
          expanded: true,
          mensaje: FichaServicioPage.mensajeWhatsApp(_ficha.nombre),
        ),
      ];
    }
    if (error.codigo == 'DEMASIADOS_INTENTOS' || error.estadoHttp == 429) {
      return const [
        CfMessage(
          severity: CfMessageSeverity.error,
          title: 'Demasiados cálculos',
          text: PedirCotizacionPage.textoLimite,
        ),
      ];
    }
    final mensaje = MensajeErrorApi.desde(error);
    return [
      CfMessage(
        severity: CfMessageSeverity.error,
        title: mensaje.titulo ?? 'No se pudo completar',
        text: mensaje.texto,
      ),
    ];
  }
}

/// Estimado del servidor con la nota de RN-01 (sin desglose).
class _ResultadoEstimado extends StatelessWidget {
  const _ResultadoEstimado({required this.valor, super.key});

  final Precio valor;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: CfCard(
        variant: CfCardVariant.pastel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CfTag(
              label: 'Estimada',
              severity: CfTagSeverity.warning,
              icon: Icons.schedule_rounded,
              rounded: true,
            ),
            SizedBox(height: tokens.espacioSm),
            Text(
              PedirCotizacionPage.textoEstimado(valor),
              style: textos.headlineSmall?.copyWith(
                color: AppColors.complementario,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: tokens.espacioXs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.complementario,
                ),
                SizedBox(width: tokens.espacioXs),
                Expanded(
                  child: Text(
                    PedirCotizacionPage.notaEstimado,
                    style: textos.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
