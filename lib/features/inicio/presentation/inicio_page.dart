import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/herramientas_dev.dart';
import '../../../core/design_system/cf_components.dart';
import '../../../core/router/rutas.dart';
import '../../../core/widgets/cf_logo.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../contacto/presentation/boton_whatsapp.dart';
import '../../cotizacion/presentation/widgets/comunes_mis_cotizaciones.dart';
import '../../estado_api/presentation/estado_api_tarjeta.dart';

/// Pantalla de bienvenida de la app del cliente: logotipo, accesos y el
/// estado de la conexión con la API [RNF-04][RNF-05].
class InicioPage extends StatelessWidget {
  const InicioPage({super.key});

  static const subtitulo = 'Manualidades, decoraciones y murales por encargo';

  /// Clave de la tarjeta de bienvenida (la del logotipo).
  static const claveBienvenida = ValueKey('inicio-bienvenida');

  /// Clave del acceso a «Mis cotizaciones» (RF-09).
  static const claveMisCotizaciones = ValueKey('inicio-mis-cotizaciones');

  /// Accesos a «Mis solicitudes» y «Mis pedidos» (RF-10, RF-14).
  static const claveMisSolicitudes = ValueKey('inicio-mis-solicitudes');
  static const claveMisPedidos = ValueKey('inicio-mis-pedidos');

  /// Lado del logotipo completo según el tamaño de pantalla [RNF-05].
  static double tamanoLogo(TamanoPantalla tamano) => switch (tamano) {
    TamanoPantalla.movil => 180,
    TamanoPantalla.tablet => 220,
    TamanoPantalla.escritorio => 260,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final tamano = PuntosCorte.deContexto(context);
    final movil = tamano == TamanoPantalla.movil;

    return Scaffold(
      appBar: AppBar(
        title: const CfMarcaEncabezado(),
        actions: const [
          AccionMisCotizaciones(),
          AccionCuenta(),
          SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(
              movil ? tokens.espacioLg : tokens.espacioXl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CfCard(
                    key: claveBienvenida,
                    padding: EdgeInsets.all(
                      movil ? tokens.espacioXl : tokens.espacioXxl,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CfLogo(size: tamanoLogo(tamano)),
                        SizedBox(height: tokens.espacioLg),
                        Text(
                          subtitulo,
                          textAlign: TextAlign.center,
                          style: textos.bodyLarge,
                        ),
                        SizedBox(height: tokens.espacioXl),
                        CfButton(
                          label: 'Explorar el catálogo',
                          icon: Icons.palette_outlined,
                          expanded: movil,
                          // Público: se abre sin iniciar sesión [RF-03].
                          onPressed: () => context.go(Rutas.catalogo),
                        ),
                        SizedBox(height: tokens.espacioMd),
                        // Protegidas: sin sesión piden iniciarla y vuelven.
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: tokens.espacioSm,
                          runSpacing: tokens.espacioSm,
                          children: [
                            CfButton(
                              key: claveMisSolicitudes,
                              label: 'Mis solicitudes',
                              icon: Icons.assignment_outlined,
                              variant: CfButtonVariant.outlined,
                              expanded: movil,
                              onPressed: () => context.go(Rutas.misSolicitudes),
                            ),
                            CfButton(
                              key: claveMisCotizaciones,
                              label: 'Mis cotizaciones',
                              icon: Icons.request_quote_outlined,
                              variant: CfButtonVariant.outlined,
                              expanded: movil,
                              onPressed: () =>
                                  context.go(Rutas.misCotizaciones),
                            ),
                            CfButton(
                              key: claveMisPedidos,
                              label: 'Mis pedidos',
                              icon: Icons.inventory_2_outlined,
                              variant: CfButtonVariant.outlined,
                              expanded: movil,
                              onPressed: () => context.go(Rutas.misPedidos),
                            ),
                          ],
                        ),
                        SizedBox(height: tokens.espacioMd),
                        BotonWhatsApp(expanded: movil),
                        const _BotonComponentes(),
                      ],
                    ),
                  ),
                  SizedBox(height: tokens.espacioLg),
                  TarjetaCuenta(expandido: movil),
                  SizedBox(height: tokens.espacioLg),
                  const EstadoApiTarjeta(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Acceso al catálogo de componentes; solo con las herramientas de
/// desarrollo activas.
class _BotonComponentes extends ConsumerWidget {
  const _BotonComponentes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(mostrarHerramientasDevProvider)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.only(top: CfTokens.of(context).espacioSm),
      child: CfButton(
        label: 'Ver componentes',
        variant: CfButtonVariant.text,
        icon: Icons.widgets_outlined,
        tooltip: 'Solo en modo desarrollo',
        onPressed: () => context.push(Rutas.componentes),
      ),
    );
  }
}
