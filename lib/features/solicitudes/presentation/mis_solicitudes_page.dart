import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/lista_paginada.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../../cotizacion/presentation/widgets/comunes_mis_cotizaciones.dart';
import '../domain/solicitud.dart';
import 'solicitudes_providers.dart';

/// «Mis solicitudes»: lista paginada de las solicitudes de la clienta
/// [RF-10][RF-14][RN-01][RN-05][RNF-05]. Exige sesión (ruta protegida).
class MisSolicitudesPage extends ConsumerWidget {
  const MisSolicitudesPage({super.key});

  static const titulo = 'Mis solicitudes';
  static const textoVacio = 'Aún no tienes solicitudes';
  static const textoSinPrecio = 'Sin precio todavía';
  static const anchoMaximo = 760.0;

  static const claveRecargar = ValueKey('mis-solicitudes-recargar');
  static const claveCargarMas = ValueKey('mis-solicitudes-cargar-mas');
  static ValueKey<String> claveTarjeta(String id) =>
      ValueKey('mis-solicitudes-$id');

  /// Valor que se muestra: el de la cotización (si la hay). Solo formato.
  static String valor(Solicitud s) => s.cotizacion == null
      ? textoSinPrecio
      : FormatoMisCotizaciones.valor(s.cotizacion!);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(misSolicitudesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(titulo),
        actions: [
          IconButton(
            key: claveRecargar,
            tooltip: 'Recargar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(misSolicitudesProvider),
          ),
          const AccionCuenta(),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(child: _cuerpo(context, ref, lista)),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<ListaPaginada<Solicitud>> lista,
  ) {
    if (lista.hasError && !lista.isLoading) {
      final error = lista.error;
      return Center(
        child: SingleChildScrollView(
          child: CfErrorState(
            title: 'No pudimos cargar tus solicitudes',
            message: error is ApiException
                ? error.mensaje
                : 'Revisa tu conexión e inténtalo de nuevo.',
            onRetry: () => ref.invalidate(misSolicitudesProvider),
          ),
        ),
      );
    }
    final datos = lista.value;
    if (datos == null) {
      return const Center(child: CfSpinner(label: 'Cargando tus solicitudes…'));
    }
    if (datos.elementos.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.refresh(misSolicitudesProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            CfEmptyState(
              icon: Icons.assignment_outlined,
              title: textoVacio,
              message:
                  'Elige un servicio del catálogo y envía tu solicitud con '
                  'la fecha deseada.',
              action: CfButton(
                label: 'Ir al catálogo',
                icon: Icons.palette_outlined,
                onPressed: () => context.go(Rutas.catalogo),
              ),
            ),
          ],
        ),
      );
    }

    final tokens = CfTokens.of(context);
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    final relleno = movil ? tokens.espacioMd : tokens.espacioXl;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(misSolicitudesProvider.future),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(relleno),
        itemCount: datos.elementos.length + 1,
        separatorBuilder: (_, _) => SizedBox(height: tokens.espacioMd),
        itemBuilder: (context, indice) {
          final hijo = indice < datos.elementos.length
              ? _TarjetaSolicitud(solicitud: datos.elementos[indice])
              : PieListaPaginada(
                  lista: datos,
                  claveCargarMas: claveCargarMas,
                  textoError: 'No pudimos cargar más solicitudes',
                  alCargarMas: () =>
                      ref.read(misSolicitudesProvider.notifier).cargarMas(),
                );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: anchoMaximo),
              child: hijo,
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaSolicitud extends StatelessWidget {
  const _TarjetaSolicitud({required this.solicitud});

  final Solicitud solicitud;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final s = solicitud;
    final fecha =
        'Para el ${ValidacionesSolicitud.fechaVisible(s.fechaDeseada)}';
    return CfCard(
      key: MisSolicitudesPage.claveTarjeta(s.id),
      semanticLabel:
          '${s.servicioNombre}. $fecha. '
          '${FormatoMisCotizaciones.etiquetaEstado(s.estado)}. '
          '${MisSolicitudesPage.valor(s)}',
      onTap: () => context.go(Rutas.miSolicitud(s.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: tokens.espacioSm,
                  runSpacing: tokens.espacioXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(s.servicioNombre, style: textos.titleMedium),
                    EtiquetaEstadoCotizacion(estado: s.estado),
                  ],
                ),
                SizedBox(height: tokens.espacioXs),
                Text(fecha, style: textos.bodySmall),
                SizedBox(height: tokens.espacioXs),
                Text(
                  MisSolicitudesPage.valor(s),
                  style: textos.titleSmall?.copyWith(
                    color: AppColors.complementario,
                  ),
                ),
                if (s.pedido != null) ...[
                  SizedBox(height: tokens.espacioXs),
                  Text(
                    'Pedido: ${s.pedido!.estado.etiqueta}',
                    style: textos.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.texto),
        ],
      ),
    );
  }
}
