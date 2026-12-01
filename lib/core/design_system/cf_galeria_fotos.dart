import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/cf_tokens.dart';
import '../widgets/cf_logo.dart';
import 'cf_spinner.dart';

/// Galería de fotos de SOLO LECTURA al estilo de Galleria de PrimeNG
/// [RF-04][RNF-05].
///
/// Imagen principal con desplazamiento lateral e indicador «1 de N»,
/// miniaturas para saltar a cada foto y, al tocar la foto, un visor a
/// pantalla completa con zoom. En web (o con [mostrarFlechas]) añade flechas
/// en pantalla; las teclas ← y → pasan de foto cuando la galería tiene el
/// foco. Sin fotos, muestra un marcador con la ilustración del logotipo.
///
/// No es la `CfGalleria` del panel: aquella es una cuadrícula para
/// administrar (mover, usar como portada y borrar) que depende de
/// `CfDataTable`. Esta solo muestra fotos a la clienta.
class CfGaleriaFotos extends StatefulWidget {
  const CfGaleriaFotos({
    required this.fotos,
    required this.titulo,
    this.mostrarFlechas,
    this.relacionAspecto = 4 / 3,
    super.key,
  });

  /// URL absolutas de las fotos en su orden.
  final List<String> fotos;

  /// Nombre de lo que se muestra (por ejemplo, el servicio), para el texto
  /// alternativo: «Foto 1 de 3 de `titulo`».
  final String titulo;

  /// Flechas en pantalla; por defecto, solo en web.
  final bool? mostrarFlechas;

  final double relacionAspecto;

  static const claveFotoPrincipal = ValueKey('galeria-principal');
  static const claveIndicador = ValueKey('galeria-indicador');
  static const claveAnterior = ValueKey('galeria-anterior');
  static const claveSiguiente = ValueKey('galeria-siguiente');
  static const claveSinFotos = ValueKey('galeria-sin-fotos');
  static const claveFotoRota = ValueKey('galeria-foto-rota');
  static const claveCargando = ValueKey('galeria-cargando');
  static ValueKey<String> claveMiniatura(int indice) =>
      ValueKey('galeria-miniatura-$indice');

  /// Texto alternativo de la foto [indice] (desde 0).
  static String descripcion(int indice, int total, String titulo) =>
      'Foto ${indice + 1} de $total de $titulo';

  /// Texto del indicador de posición.
  static String posicion(int indice, int total) => '${indice + 1} de $total';

  @override
  State<CfGaleriaFotos> createState() => _CfGaleriaFotosState();
}

class _CfGaleriaFotosState extends State<CfGaleriaFotos> {
  final _paginas = PageController();
  final _foco = FocusNode(debugLabel: 'Galería de fotos');
  final _miniaturas = <int, GlobalKey>{};
  int _actual = 0;

  int get _total => widget.fotos.length;
  bool get _flechas => (widget.mostrarFlechas ?? kIsWeb) && _total > 1;

  @override
  void didUpdateWidget(covariant CfGaleriaFotos anterior) {
    super.didUpdateWidget(anterior);
    if (_actual >= _total) {
      _actual = 0;
      if (_paginas.hasClients) {
        _paginas.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _paginas.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _ir(int indice) {
    if (indice < 0 || indice >= _total || indice == _actual) {
      return;
    }
    _paginas.animateToPage(
      indice,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _alCambiar(int indice) {
    setState(() => _actual = indice);
    // Lleva la miniatura elegida a la vista si la tira se desplaza.
    final contexto = _miniaturas[indice]?.currentContext;
    if (contexto != null) {
      Scrollable.ensureVisible(
        contexto,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
      );
    }
  }

  KeyEventResult _tecla(FocusNode nodo, KeyEvent evento) {
    if (evento is! KeyDownEvent && evento is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (evento.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _ir(_actual - 1);
      return KeyEventResult.handled;
    }
    if (evento.logicalKey == LogicalKeyboardKey.arrowRight) {
      _ir(_actual + 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _abrirVisor() async {
    _foco.requestFocus();
    final indice = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => VisorFotos(
          fotos: widget.fotos,
          titulo: widget.titulo,
          inicial: _actual,
          mostrarFlechas: widget.mostrarFlechas,
        ),
      ),
    );
    if (mounted && indice != null && indice != _actual) {
      _paginas.jumpToPage(indice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final radio = BorderRadius.circular(tokens.radioLg);

    if (_total == 0) {
      return AspectRatio(
        aspectRatio: widget.relacionAspecto,
        child: ClipRRect(
          borderRadius: radio,
          child: Semantics(
            label: 'Sin fotos de ${widget.titulo}',
            image: true,
            child: const MarcadorFoto(key: CfGaleriaFotos.claveSinFotos),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          focusNode: _foco,
          onKeyEvent: _tecla,
          child: AspectRatio(
            aspectRatio: widget.relacionAspecto,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radio,
                boxShadow: tokens.sombra,
              ),
              child: ClipRRect(
                borderRadius: radio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      key: CfGaleriaFotos.claveFotoPrincipal,
                      controller: _paginas,
                      itemCount: _total,
                      onPageChanged: _alCambiar,
                      itemBuilder: (context, i) => Semantics(
                        container: true,
                        button: true,
                        image: true,
                        label: CfGaleriaFotos.descripcion(
                          i,
                          _total,
                          widget.titulo,
                        ),
                        hint: 'Toca para verla a pantalla completa',
                        child: GestureDetector(
                          onTap: _abrirVisor,
                          child: ExcludeSemantics(
                            child: FotoRemota(url: widget.fotos[i]),
                          ),
                        ),
                      ),
                    ),
                    if (_total > 1)
                      Positioned(
                        right: tokens.espacioMd,
                        bottom: tokens.espacioMd,
                        child: _Indicador(
                          key: CfGaleriaFotos.claveIndicador,
                          texto: CfGaleriaFotos.posicion(_actual, _total),
                        ),
                      ),
                    if (_flechas) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.all(tokens.espacioSm),
                          child: BotonFlechaFoto(
                            key: CfGaleriaFotos.claveAnterior,
                            siguiente: false,
                            onPressed: _actual > 0
                                ? () => _ir(_actual - 1)
                                : null,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: EdgeInsets.all(tokens.espacioSm),
                          child: BotonFlechaFoto(
                            key: CfGaleriaFotos.claveSiguiente,
                            siguiente: true,
                            onPressed: _actual < _total - 1
                                ? () => _ir(_actual + 1)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_total > 1) ...[
          SizedBox(height: tokens.espacioMd),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _total,
              separatorBuilder: (context, i) =>
                  SizedBox(width: tokens.espacioSm),
              itemBuilder: (context, i) => KeyedSubtree(
                key: _miniaturas.putIfAbsent(i, GlobalKey.new),
                child: _Miniatura(
                  key: CfGaleriaFotos.claveMiniatura(i),
                  url: widget.fotos[i],
                  etiqueta: 'Ver la foto ${i + 1} de $_total',
                  seleccionada: i == _actual,
                  onTap: () {
                    _foco.requestFocus();
                    _ir(i);
                  },
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    // El lector de pantalla ya anuncia «Foto N de M» en cada foto.
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.texto.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          texto,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: AppColors.blanco, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({
    required this.url,
    required this.etiqueta,
    required this.seleccionada,
    required this.onTap,
    super.key,
  });

  final String url;
  final String etiqueta;
  final bool seleccionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(CfTokens.of(context).radioSm);
    return Semantics(
      button: true,
      selected: seleccionada,
      label: etiqueta,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radio,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: radio,
              border: Border.all(
                color: seleccionada ? AppColors.primario : AppColors.borde,
                width: seleccionada ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.all(2),
            child: ClipRRect(
              borderRadius: radio,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: seleccionada ? 1 : 0.75,
                  child: FotoRemota(url: url, logo: 28),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Flecha circular blanca para pasar de foto (web y visor).
class BotonFlechaFoto extends StatelessWidget {
  const BotonFlechaFoto({
    required this.siguiente,
    required this.onPressed,
    super.key,
  });

  final bool siguiente;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.blanco.withValues(alpha: onPressed == null ? 0.5 : 0.9),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: siguiente ? 'Foto siguiente' : 'Foto anterior',
        color: AppColors.complementario,
        onPressed: onPressed,
        icon: Icon(
          siguiente ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
        ),
      ),
    );
  }
}

/// Foto remota con un indicador mientras carga y el marcador del logotipo
/// si no se puede cargar.
class FotoRemota extends StatelessWidget {
  const FotoRemota({
    required this.url,
    this.ajuste = BoxFit.cover,
    this.logo,
    super.key,
  });

  final String url;
  final BoxFit ajuste;

  /// Tamaño de la ilustración del marcador (por defecto, según el espacio).
  final double? logo;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: ajuste,
      // Si el navegador no permite leer la imagen por CORS, se usa un <img>.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      loadingBuilder: (context, hijo, progreso) => progreso == null
          ? hijo
          : Stack(
              fit: StackFit.expand,
              children: [
                MarcadorFoto(logo: logo),
                const Center(
                  child: CfSpinner(key: CfGaleriaFotos.claveCargando, size: 24),
                ),
              ],
            ),
      errorBuilder: (context, error, pila) => MarcadorFoto(
        key: CfGaleriaFotos.claveFotoRota,
        rota: true,
        logo: logo,
      ),
    );
  }
}

/// Fondo pastel con la ilustración del logotipo: sin foto o foto rota.
class MarcadorFoto extends StatelessWidget {
  const MarcadorFoto({this.rota = false, this.logo, super.key});

  /// La foto existía pero no se pudo cargar.
  final bool rota;
  final double? logo;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.secundario.withValues(alpha: 0.45),
      child: LayoutBuilder(
        builder: (context, restricciones) {
          final lado = restricciones.biggest.shortestSide;
          final tamano =
              logo ?? (lado.isFinite ? (lado * 0.45).clamp(24.0, 120.0) : 64.0);
          return Center(
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: 0.85,
                    child: CfLogo(variant: CfLogoVariant.icono, size: tamano),
                  ),
                  if (rota && logo == null)
                    Icon(
                      Icons.broken_image_outlined,
                      size: 20,
                      color: AppColors.texto.withValues(alpha: 0.6),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Visor a pantalla completa con zoom (pellizcar o rueda) y botón de
/// cerrar. Devuelve al cerrar el índice de la foto que se estaba viendo.
class VisorFotos extends StatefulWidget {
  const VisorFotos({
    required this.fotos,
    required this.titulo,
    this.inicial = 0,
    this.mostrarFlechas,
    super.key,
  });

  final List<String> fotos;
  final String titulo;
  final int inicial;
  final bool? mostrarFlechas;

  static const claveCerrar = ValueKey('visor-cerrar');
  static const claveVisor = ValueKey('visor-fotos');
  static const claveAnterior = ValueKey('visor-anterior');
  static const claveSiguiente = ValueKey('visor-siguiente');
  static const claveIndicador = ValueKey('visor-indicador');

  @override
  State<VisorFotos> createState() => _VisorFotosState();
}

class _VisorFotosState extends State<VisorFotos> {
  late final PageController _paginas = PageController(
    initialPage: widget.inicial,
  );
  final _zoom = <int, TransformationController>{};
  late int _actual = widget.inicial;
  bool _ampliada = false;

  /// Dedos en la pantalla: con dos o más (pellizco), la página no se mueve
  /// para que el gesto llegue al zoom.
  int _dedos = 0;

  void _contarDedos(int cambio) {
    final antes = _dedos >= 2;
    _dedos = (_dedos + cambio).clamp(0, 10);
    if (antes != _dedos >= 2) {
      setState(() {});
    }
  }

  int get _total => widget.fotos.length;
  bool get _flechas => (widget.mostrarFlechas ?? kIsWeb) && _total > 1;

  @override
  void dispose() {
    _paginas.dispose();
    for (final c in _zoom.values) {
      c.dispose();
    }
    super.dispose();
  }

  TransformationController _controlador(int i) =>
      _zoom.putIfAbsent(i, TransformationController.new);

  void _cerrar() => Navigator.of(context).pop(_actual);

  void _ir(int indice) {
    if (indice < 0 || indice >= _total) {
      return;
    }
    _paginas.animateToPage(
      indice,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _alCambiar(int indice) {
    // La foto anterior vuelve a su tamaño original.
    _zoom[_actual]?.value = Matrix4.identity();
    setState(() {
      _actual = indice;
      _ampliada = false;
    });
  }

  KeyEventResult _tecla(FocusNode nodo, KeyEvent evento) {
    if (evento is! KeyDownEvent && evento is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final tecla = evento.logicalKey;
    if (tecla == LogicalKeyboardKey.arrowLeft) {
      _ir(_actual - 1);
    } else if (tecla == LogicalKeyboardKey.arrowRight) {
      _ir(_actual + 1);
    } else if (tecla == LogicalKeyboardKey.escape) {
      _cerrar();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return PopScope<int>(
      // «Atrás» de Android también devuelve la foto que se estaba viendo.
      canPop: false,
      onPopInvokedWithResult: (hecho, resultado) {
        if (!hecho) {
          _cerrar();
        }
      },
      child: Scaffold(
        key: VisorFotos.claveVisor,
        backgroundColor: AppColors.texto,
        body: Focus(
          autofocus: true,
          onKeyEvent: _tecla,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                onPointerDown: (_) => _contarDedos(1),
                onPointerUp: (_) => _contarDedos(-1),
                onPointerCancel: (_) => _contarDedos(-1),
                child: PageView.builder(
                  controller: _paginas,
                  itemCount: _total,
                  onPageChanged: _alCambiar,
                  // Con la foto ampliada (o pellizcando), arrastrar mueve la
                  // foto, no la página.
                  physics: _ampliada || _dedos >= 2
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  itemBuilder: (context, i) {
                    final zoom = _controlador(i);
                    return Semantics(
                      image: true,
                      label: CfGaleriaFotos.descripcion(
                        i,
                        _total,
                        widget.titulo,
                      ),
                      child: ExcludeSemantics(
                        child: InteractiveViewer(
                          transformationController: zoom,
                          maxScale: 4,
                          onInteractionEnd: (_) => setState(
                            () => _ampliada =
                                zoom.value.getMaxScaleOnAxis() > 1.01,
                          ),
                          child: Center(
                            child: FotoRemota(
                              url: widget.fotos[i],
                              ajuste: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.all(tokens.espacioSm),
                    child: Row(
                      children: [
                        SizedBox(width: tokens.espacioSm),
                        if (_total > 1)
                          _Indicador(
                            key: VisorFotos.claveIndicador,
                            texto: CfGaleriaFotos.posicion(_actual, _total),
                          ),
                        const Spacer(),
                        Material(
                          color: AppColors.blanco.withValues(alpha: 0.9),
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: IconButton(
                            key: VisorFotos.claveCerrar,
                            tooltip: 'Cerrar',
                            color: AppColors.complementario,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: _cerrar,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_flechas) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.all(tokens.espacioLg),
                    child: BotonFlechaFoto(
                      key: VisorFotos.claveAnterior,
                      siguiente: false,
                      onPressed: _actual > 0 ? () => _ir(_actual - 1) : null,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.all(tokens.espacioLg),
                    child: BotonFlechaFoto(
                      key: VisorFotos.claveSiguiente,
                      siguiente: true,
                      onPressed: _actual < _total - 1
                          ? () => _ir(_actual + 1)
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
