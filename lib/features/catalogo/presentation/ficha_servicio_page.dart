import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../contacto/presentation/boton_whatsapp.dart';
import '../domain/catalogo.dart';
import 'catalogo_providers.dart';

/// Ficha de un servicio del catálogo [RF-04][RF-05][RN-01][RNF-05].
///
/// Pública (`/catalogo/servicios/:id`): no pide iniciar sesión. Muestra la
/// galería de fotos, la categoría, el precio referencial con su aviso, la
/// descripción, las dimensiones, las observaciones y los materiales
/// habituales, y un botón para escribir por WhatsApp sobre este servicio.
/// En móvil la galería va arriba; desde 1024 px, en dos columnas.
class FichaServicioPage extends ConsumerWidget {
  const FichaServicioPage({required this.servicioId, super.key});

  final String servicioId;

  static const titulo = 'Servicio';
  static const textoNoDisponible = 'Este servicio ya no está disponible';
  static const notaPrecio = 'El precio final lo confirma la encargada.';
  static const textoCotizar = 'Pedir cotización';
  static const textoSoloWhatsApp = 'Este servicio se cotiza por WhatsApp';
  static const anchoMaximo = 1200.0;

  static const claveColumnaGaleria = ValueKey('ficha-galeria');
  static const claveColumnaDatos = ValueKey('ficha-datos');
  static const claveCotizar = ValueKey('ficha-cotizar');
  static const claveSoloWhatsApp = ValueKey('ficha-solo-whatsapp');
  static const claveEnviarSolicitud = ValueKey('ficha-enviar-solicitud');
  static const textoEnviarSolicitud = 'Enviar solicitud';

  /// Mensaje prellenado de WhatsApp con el nombre del servicio.
  static String mensajeWhatsApp(String servicio) =>
      'Hola, me interesa el servicio «$servicio» que vi en CreaFácil. '
      '¿Me pueden dar más información?';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ficha = ref.watch(fichaServicioProvider(servicioId));
    final nombre = ficha.value?.nombre;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          nombre ?? titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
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
            title: textoNoDisponible,
            message:
                'Puede que lo hayan retirado del catálogo. Mira los demás '
                'servicios: seguro que encuentras algo para ti.',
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
    return ContenidoFicha(ficha: datos);
  }

  Widget _centrado(Widget hijo) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: hijo,
    ),
  );
}

/// Contenido de la ficha ya cargada.
class ContenidoFicha extends StatelessWidget {
  const ContenidoFicha({required this.ficha, super.key});

  final FichaServicio ficha;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return LayoutBuilder(
      builder: (context, restricciones) {
        final tamano = PuntosCorte.de(restricciones.maxWidth);
        final dosColumnas = tamano == TamanoPantalla.escritorio;
        final margen = tamano == TamanoPantalla.movil
            ? tokens.espacioLg
            : tokens.espacioXl;

        final galeria = KeyedSubtree(
          key: FichaServicioPage.claveColumnaGaleria,
          child: CfGaleriaFotos(fotos: ficha.fotos, titulo: ficha.nombre),
        );
        final datos = KeyedSubtree(
          key: FichaServicioPage.claveColumnaDatos,
          child: _DatosFicha(ficha: ficha),
        );

        return SingleChildScrollView(
          padding: EdgeInsets.all(margen),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: FichaServicioPage.anchoMaximo,
              ),
              child: dosColumnas
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: galeria),
                        SizedBox(width: tokens.espacioXxl),
                        Expanded(flex: 5, child: datos),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        galeria,
                        SizedBox(height: tokens.espacioXl),
                        datos,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _DatosFicha extends StatelessWidget {
  const _DatosFicha({required this.ficha});

  final FichaServicio ficha;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final precio = ficha.textoPrecio;

    final secciones = <Widget>[
      if (ficha.descripcion != null)
        _Seccion(
          icono: Icons.notes_rounded,
          titulo: 'Descripción',
          child: Text(ficha.descripcion!, style: textos.bodyMedium),
        ),
      if (ficha.dimensionesOrientativas != null)
        _Seccion(
          icono: Icons.straighten_rounded,
          titulo: 'Dimensiones orientativas',
          child: Text(ficha.dimensionesOrientativas!, style: textos.bodyMedium),
        ),
      if (ficha.observaciones != null)
        _Seccion(
          icono: Icons.lightbulb_outline_rounded,
          titulo: 'Observaciones',
          child: Text(ficha.observaciones!, style: textos.bodyMedium),
        ),
      if (ficha.materialesHabituales.isNotEmpty)
        _Seccion(
          icono: Icons.palette_outlined,
          titulo: 'Materiales habituales',
          child: Wrap(
            spacing: tokens.espacioSm,
            runSpacing: tokens.espacioSm,
            children: [
              for (final m in ficha.materialesHabituales)
                CfTag(label: m, rounded: true),
            ],
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CfTag(
            label: ficha.categoriaNombre,
            severity: CfTagSeverity.primary,
            icon: Icons.category_outlined,
            rounded: true,
          ),
        ),
        SizedBox(height: tokens.espacioSm),
        Semantics(
          header: true,
          child: Text(ficha.nombre, style: textos.headlineSmall),
        ),
        if (precio != null) ...[
          SizedBox(height: tokens.espacioMd),
          Container(
            padding: EdgeInsets.all(tokens.espacioMd),
            decoration: BoxDecoration(
              color: AppColors.secundario.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(tokens.radioMd),
              border: Border.all(color: AppColors.borde),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  precio,
                  style: textos.titleMedium?.copyWith(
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
                        FichaServicioPage.notaPrecio,
                        style: textos.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: tokens.espacioLg),
        // RF-06: el servidor decide si se puede cotizar en la app. Si no,
        // se explica y WhatsApp pasa a ser la acción principal.
        if (ficha.sePuedeCotizar) ...[
          CfButton(
            key: FichaServicioPage.claveCotizar,
            label: FichaServicioPage.textoCotizar,
            icon: Icons.request_quote_outlined,
            expanded: true,
            onPressed: () => context.go(Rutas.cotizarServicio(ficha.id)),
          ),
          SizedBox(height: tokens.espacioSm),
          BotonWhatsApp(
            expanded: true,
            mensaje: FichaServicioPage.mensajeWhatsApp(ficha.nombre),
          ),
        ] else ...[
          Row(
            key: FichaServicioPage.claveSoloWhatsApp,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.chat_outlined,
                size: 18,
                color: AppColors.complementario,
              ),
              SizedBox(width: tokens.espacioXs),
              Expanded(
                child: Text(
                  FichaServicioPage.textoSoloWhatsApp,
                  style: textos.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.espacioSm),
          BotonWhatsApp(
            expanded: true,
            variant: CfButtonVariant.primary,
            mensaje: FichaServicioPage.mensajeWhatsApp(ficha.nombre),
          ),
          SizedBox(height: tokens.espacioSm),
          // RF-10: también se puede dejar una solicitud con fecha e
          // imágenes; la administradora responde con un precio (RF-11).
          CfButton(
            key: FichaServicioPage.claveEnviarSolicitud,
            label: FichaServicioPage.textoEnviarSolicitud,
            icon: Icons.send_rounded,
            variant: CfButtonVariant.secondary,
            expanded: true,
            onPressed: () => context.go(Rutas.solicitarServicio(ficha.id)),
          ),
        ],
        if (secciones.isNotEmpty) ...[
          SizedBox(height: tokens.espacioXl),
          CfCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < secciones.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: tokens.espacioMd),
                      child: const Divider(height: 1),
                    ),
                  secciones[i],
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.icono,
    required this.titulo,
    required this.child,
  });

  final IconData icono;
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icono, size: 20, color: AppColors.complementario),
            SizedBox(width: tokens.espacioSm),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  titulo,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: tokens.espacioSm),
        child,
      ],
    );
  }
}
