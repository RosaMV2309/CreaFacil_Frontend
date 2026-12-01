import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../contacto/presentation/boton_whatsapp.dart';
import '../domain/catalogo.dart';
import 'catalogo_providers.dart';
import 'widgets/chips_categorias.dart';
import 'widgets/tarjeta_servicio.dart';

/// Catálogo de servicios por categorías [RF-03][RN-01][RNF-05].
///
/// Es público: se ve sin iniciar sesión. Tiene buscador (con espera antes de
/// consultar), filtro por categoría con chips, «tirar para actualizar» y los
/// estados de carga, vacío y error.
class CatalogoPage extends ConsumerStatefulWidget {
  const CatalogoPage({super.key});

  static const titulo = 'Catálogo';
  static const textoVacio = 'Aún no hay servicios publicados';
  static const textoSinResultados = 'No encontramos servicios';
  static const claveBuscador = ValueKey('catalogo-buscador');
  static const claveActualizar = ValueKey('catalogo-actualizar');

  /// Ancho máximo del contenido en pantallas grandes.
  static const anchoMaximo = 1200.0;

  /// Columnas de tarjetas según el ancho disponible.
  static int columnas(double ancho) => switch (PuntosCorte.de(ancho)) {
    TamanoPantalla.movil => 2,
    TamanoPantalla.tablet => 3,
    TamanoPantalla.escritorio => 4,
  };

  @override
  ConsumerState<CatalogoPage> createState() => _CatalogoPageState();
}

class _CatalogoPageState extends ConsumerState<CatalogoPage> {
  late final TextEditingController _busqueda;

  @override
  void initState() {
    super.initState();
    _busqueda = TextEditingController(text: ref.read(filtroCatalogoProvider).q);
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  FiltroCatalogoController get _filtro =>
      ref.read(filtroCatalogoProvider.notifier);

  Future<void> _actualizar() async {
    ref
      ..invalidate(catalogoCompletoProvider)
      ..invalidate(catalogoProvider);
    try {
      await ref.read(catalogoProvider.future);
    } on Object {
      // El error ya se muestra en la pantalla con «Reintentar».
    }
  }

  void _quitarFiltros() {
    _busqueda.clear();
    _filtro.limpiar();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final filtro = ref.watch(filtroCatalogoProvider);
    final catalogo = ref.watch(catalogoProvider);
    final categorias =
        ref.watch(catalogoCompletoProvider).value ??
        const <CategoriaCatalogo>[];
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    final margen = movil ? tokens.espacioLg : tokens.espacioXl;

    return Scaffold(
      appBar: AppBar(
        title: const Text(CatalogoPage.titulo),
        actions: [
          IconButton(
            key: CatalogoPage.claveActualizar,
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _actualizar,
          ),
          const AccionCuenta(),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _actualizar,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _ancho(
                margen,
                Padding(
                  padding: EdgeInsets.only(top: margen),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CfInputText(
                        key: CatalogoPage.claveBuscador,
                        label: 'Buscar servicios',
                        hint: 'Por ejemplo, mural o piñata',
                        controller: _busqueda,
                        prefixIcon: Icons.search_rounded,
                        maxLength: FiltroCatalogo.maximoBusqueda,
                        textInputAction: TextInputAction.search,
                        onChanged: _filtro.escribir,
                        onSubmitted: _filtro.buscar,
                        suffix: catalogo.isLoading && catalogo.hasValue
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: CfSpinner(size: 20),
                              )
                            : null,
                      ),
                      if (categorias.isNotEmpty) ...[
                        SizedBox(height: tokens.espacioMd),
                        ChipsCategorias(
                          categorias: categorias,
                          seleccionada: filtro.categoriaId,
                          onSeleccionar: _filtro.elegirCategoria,
                        ),
                      ],
                      SizedBox(height: tokens.espacioSm),
                    ],
                  ),
                ),
              ),
              ..._contenido(catalogo, filtro, margen, tokens),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _contenido(
    AsyncValue<List<CategoriaCatalogo>> catalogo,
    FiltroCatalogo filtro,
    double margen,
    CfTokens tokens,
  ) {
    if (catalogo.hasError && !catalogo.isLoading) {
      final error = catalogo.error;
      return [
        _relleno(
          CfErrorState(
            title: 'No pudimos cargar el catálogo',
            message: error is ApiException
                ? error.mensaje
                : 'Revisa tu conexión e inténtalo de nuevo.',
            onRetry: _actualizar,
          ),
        ),
      ];
    }
    final datos = catalogo.value;
    if (datos == null) {
      return [_relleno(const CfSpinner(label: 'Cargando el catálogo…'))];
    }
    if (datos.isEmpty) {
      return [
        _relleno(
          filtro.vacio
              ? const CfEmptyState(
                  icon: Icons.palette_outlined,
                  title: CatalogoPage.textoVacio,
                  message:
                      'Muy pronto verás aquí nuestras manualidades, '
                      'decoraciones y murales. Mientras tanto, escríbenos.',
                  action: BotonWhatsApp(),
                )
              : CfEmptyState(
                  icon: Icons.search_off_rounded,
                  title: CatalogoPage.textoSinResultados,
                  message: 'Prueba con otra palabra o elige otra categoría.',
                  action: CfButton(
                    label: 'Quitar filtros',
                    icon: Icons.filter_alt_off_outlined,
                    variant: CfButtonVariant.outlined,
                    onPressed: _quitarFiltros,
                  ),
                ),
        ),
      ];
    }
    return [
      for (final categoria in datos)
        _ancho(
          margen,
          Padding(
            padding: EdgeInsets.only(top: tokens.espacioLg),
            child: SeccionCategoria(
              categoria: categoria,
              onAbrir: (s) => context.go(Rutas.servicioCatalogo(s.id)),
            ),
          ),
        ),
      SliverToBoxAdapter(child: SizedBox(height: tokens.espacioXxl)),
    ];
  }

  /// Contenido centrado con ancho máximo y márgenes laterales.
  Widget _ancho(double margen, Widget hijo) => SliverToBoxAdapter(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: CatalogoPage.anchoMaximo),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: margen),
          child: hijo,
        ),
      ),
    ),
  );

  /// Estado (carga, vacío o error) que ocupa el resto de la pantalla.
  Widget _relleno(Widget hijo) =>
      SliverFillRemaining(hasScrollBody: false, child: Center(child: hijo));
}

/// Sección de una categoría: nombre, descripción y tarjetas en cuadrícula.
class SeccionCategoria extends StatelessWidget {
  const SeccionCategoria({
    required this.categoria,
    required this.onAbrir,
    super.key,
  });

  final CategoriaCatalogo categoria;
  final ValueChanged<ServicioCatalogo> onAbrir;

  static ValueKey<String> clave(String id) => ValueKey('categoria-$id');

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return Column(
      key: clave(categoria.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(categoria.nombre, style: textos.titleLarge),
        ),
        if (categoria.descripcion != null) ...[
          SizedBox(height: tokens.espacioXs),
          Text(categoria.descripcion!, style: textos.bodyMedium),
        ],
        SizedBox(height: tokens.espacioMd),
        LayoutBuilder(
          builder: (context, restricciones) {
            final columnas = CatalogoPage.columnas(restricciones.maxWidth);
            final servicios = categoria.servicios;
            final filas = <Widget>[];
            for (var i = 0; i < servicios.length; i += columnas) {
              if (i > 0) {
                filas.add(SizedBox(height: tokens.espacioMd));
              }
              filas.add(
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = 0; j < columnas; j++) ...[
                        if (j > 0) SizedBox(width: tokens.espacioMd),
                        Expanded(
                          child: i + j < servicios.length
                              ? TarjetaServicio(
                                  servicio: servicios[i + j],
                                  onTap: () => onAbrir(servicios[i + j]),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }
            return Column(children: filas);
          },
        ),
      ],
    );
  }
}
