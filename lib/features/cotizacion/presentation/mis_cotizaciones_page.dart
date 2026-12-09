import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../domain/mis_cotizaciones.dart';
import 'mis_cotizaciones_providers.dart';
import 'widgets/comunes_mis_cotizaciones.dart';

/// «Mis cotizaciones»: lista paginada de las cotizaciones de la clienta
/// [RF-09][RN-01][RN-05][RNF-05]. Exige sesión (ruta protegida).
class MisCotizacionesPage extends ConsumerWidget {
  const MisCotizacionesPage({super.key});

  static const titulo = 'Mis cotizaciones';
  static const textoVacio = 'Aún no tienes cotizaciones';
  static const anchoMaximo = 760.0;

  static const claveRecargar = ValueKey('mis-cotizaciones-recargar');
  static const claveCargarMas = ValueKey('mis-cotizaciones-cargar-mas');
  static ValueKey<String> claveTarjeta(String id) =>
      ValueKey('mis-cotizaciones-$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(misCotizacionesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(titulo),
        actions: [
          IconButton(
            key: claveRecargar,
            tooltip: 'Recargar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(misCotizacionesProvider),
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
    AsyncValue<ListaMisCotizaciones> lista,
  ) {
    if (lista.hasError && !lista.isLoading) {
      final error = lista.error;
      return Center(
        child: SingleChildScrollView(
          child: CfErrorState(
            title: 'No pudimos cargar tus cotizaciones',
            message: error is ApiException
                ? error.mensaje
                : 'Revisa tu conexión e inténtalo de nuevo.',
            onRetry: () => ref.invalidate(misCotizacionesProvider),
          ),
        ),
      );
    }
    final datos = lista.value;
    if (datos == null) {
      return const Center(
        child: CfSpinner(label: 'Cargando tus cotizaciones…'),
      );
    }
    if (datos.cotizaciones.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.refresh(misCotizacionesProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            CfEmptyState(
              icon: Icons.request_quote_outlined,
              title: textoVacio,
              message:
                  'Elige un servicio del catálogo y pide una cotización '
                  'estimada.',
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
      onRefresh: () => ref.refresh(misCotizacionesProvider.future),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(relleno),
        itemCount: datos.cotizaciones.length + 1,
        separatorBuilder: (_, _) => SizedBox(height: tokens.espacioMd),
        itemBuilder: (context, indice) {
          final hijo = indice < datos.cotizaciones.length
              ? _TarjetaCotizacion(cotizacion: datos.cotizaciones[indice])
              : _PiePaginacion(lista: datos);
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

class _TarjetaCotizacion extends StatelessWidget {
  const _TarjetaCotizacion({required this.cotizacion});

  final CotizacionCliente cotizacion;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final c = cotizacion;
    return CfCard(
      key: MisCotizacionesPage.claveTarjeta(c.id),
      semanticLabel:
          '${c.servicioNombre}. '
          '${FormatoMisCotizaciones.etiquetaEstado(c.estado)}. '
          '${FormatoMisCotizaciones.valor(c)}',
      onTap: () => context.go(Rutas.miCotizacion(c.id)),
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
                    Text(c.servicioNombre, style: textos.titleMedium),
                    EtiquetaEstadoCotizacion(estado: c.estado),
                  ],
                ),
                SizedBox(height: tokens.espacioXs),
                Text(
                  'Solicitada el ${FormatoMisCotizaciones.fecha(c.creadaEn)}',
                  style: textos.bodySmall,
                ),
                SizedBox(height: tokens.espacioXs),
                Text(
                  FormatoMisCotizaciones.valor(c),
                  style: textos.titleSmall?.copyWith(
                    color: AppColors.complementario,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.texto),
        ],
      ),
    );
  }
}

class _PiePaginacion extends ConsumerWidget {
  const _PiePaginacion({required this.lista});

  final ListaMisCotizaciones lista;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = CfTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lista.errorMas != null) ...[
          CfMessage(
            severity: CfMessageSeverity.error,
            title: 'No pudimos cargar más cotizaciones',
            text: lista.errorMas!.mensaje,
          ),
          SizedBox(height: tokens.espacioSm),
        ],
        if (lista.hayMas)
          Center(
            child: CfButton(
              key: MisCotizacionesPage.claveCargarMas,
              label: 'Cargar más',
              icon: Icons.expand_more_rounded,
              variant: CfButtonVariant.outlined,
              loading: lista.cargandoMas,
              onPressed: () =>
                  ref.read(misCotizacionesProvider.notifier).cargarMas(),
            ),
          )
        else
          Text(
            'Mostrando ${lista.cotizaciones.length} de ${lista.total}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
