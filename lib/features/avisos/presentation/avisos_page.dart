import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/network/red.dart';
import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/lista_paginada.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../autenticacion/presentation/widgets/cuenta_widgets.dart';
import '../domain/avisos.dart';
import 'avisos_providers.dart';

/// «Avisos» de la clienta: lista paginada, filtro «Solo no leídos», marcar
/// como leídos y abrir la cotización o el pedido del aviso
/// [RF-20][RN-05][RNF-05]. Exige sesión (ruta protegida).
class AvisosPage extends ConsumerWidget {
  const AvisosPage({super.key});

  static const titulo = 'Avisos';
  static const textoVacio = 'No tienes avisos';
  static const textoVacioFiltro = 'No tienes avisos sin leer';
  static const anchoMaximo = 760.0;

  static const claveRecargar = ValueKey('avisos-recargar');
  static const claveCargarMas = ValueKey('avisos-cargar-mas');
  static const claveFiltro = ValueKey('avisos-solo-no-leidos');
  static const claveMarcarTodos = ValueKey('avisos-marcar-todos');
  static ValueKey<String> claveAviso(String id) => ValueKey('aviso-$id');

  static final _fechaHora = DateFormat('dd/MM/yyyy HH:mm');

  /// Fecha visible de un aviso.
  static String fecha(DateTime f) => _fechaHora.format(f);

  /// Ruta a la que lleva [destino] (`null`: no navega).
  static String? rutaDestino(DestinoAviso? destino) => switch (destino?.tipo) {
    TipoDestinoAviso.cotizacion => Rutas.miCotizacion(destino!.id),
    TipoDestinoAviso.pedido => Rutas.miPedido(destino!.id),
    null => null,
  };

  /// Icono de cada tipo de aviso.
  static IconData icono(TipoAviso tipo) => switch (tipo) {
    TipoAviso.cotizacionDisponible => Icons.request_quote_outlined,
    TipoAviso.pedidoAceptado => Icons.assignment_turned_in_outlined,
    TipoAviso.cambioEstadoPedido => Icons.sync_alt_rounded,
    TipoAviso.entregaProxima => Icons.event_available_outlined,
    TipoAviso.abonoConfirmado => Icons.paid_outlined,
    TipoAviso.abonoRechazado => Icons.money_off_outlined,
    TipoAviso.otro => Icons.notifications_none_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(avisosProvider);
    final tokens = CfTokens.of(context);
    final movil = PuntosCorte.deContexto(context) == TamanoPantalla.movil;
    final relleno = movil ? tokens.espacioMd : tokens.espacioXl;
    return Scaffold(
      appBar: AppBar(
        title: const Text(titulo),
        actions: [
          IconButton(
            key: claveRecargar,
            tooltip: 'Recargar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(avisosProvider),
          ),
          const AccionCuenta(conAvisos: false),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(relleno, relleno, relleno, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: anchoMaximo),
                  child: _Controles(hayAvisos: lista.value),
                ),
              ),
            ),
            Expanded(child: _cuerpo(context, ref, lista, relleno)),
          ],
        ),
      ),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<ListaPaginada<Aviso>> lista,
    double relleno,
  ) {
    if (lista.hasError && !lista.isLoading) {
      final error = lista.error;
      return Center(
        child: SingleChildScrollView(
          child: CfErrorState(
            title: 'No pudimos cargar tus avisos',
            message: error is ApiException
                ? error.mensaje
                : 'Revisa tu conexión e inténtalo de nuevo.',
            onRetry: () => ref.invalidate(avisosProvider),
          ),
        ),
      );
    }
    final datos = lista.value;
    if (datos == null || lista.isLoading && !lista.isRefreshing) {
      return const Center(child: CfSpinner(label: 'Cargando tus avisos…'));
    }
    final tokens = CfTokens.of(context);
    if (datos.elementos.isEmpty) {
      final filtrado = ref.watch(soloNoLeidosProvider);
      return RefreshIndicator(
        onRefresh: () => ref.refresh(avisosProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            CfEmptyState(
              icon: Icons.notifications_none_rounded,
              title: filtrado ? textoVacioFiltro : textoVacio,
              message: filtrado
                  ? 'Ya leíste todos tus avisos.'
                  : 'Aquí verás cuándo tu cotización esté lista y cómo '
                        'avanzan tus pedidos.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.refresh(avisosProvider.future),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(relleno),
        itemCount: datos.elementos.length + 1,
        separatorBuilder: (_, _) => SizedBox(height: tokens.espacioSm),
        itemBuilder: (context, indice) {
          final hijo = indice < datos.elementos.length
              ? _TarjetaAviso(aviso: datos.elementos[indice])
              : PieListaPaginada(
                  lista: datos,
                  claveCargarMas: claveCargarMas,
                  textoError: 'No pudimos cargar más avisos',
                  alCargarMas: () =>
                      ref.read(avisosProvider.notifier).cargarMas(),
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

/// Filtro «Solo no leídos» y «Marcar todos como leídos».
class _Controles extends ConsumerStatefulWidget {
  const _Controles({required this.hayAvisos});

  final ListaPaginada<Aviso>? hayAvisos;

  @override
  ConsumerState<_Controles> createState() => _ControlesState();
}

class _ControlesState extends ConsumerState<_Controles> {
  bool _marcando = false;

  Future<void> _marcarTodos() async {
    setState(() => _marcando = true);
    final error = await ref.read(avisosProvider.notifier).marcarTodos();
    if (!mounted) {
      return;
    }
    setState(() => _marcando = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error == null
              ? 'Marcamos todos tus avisos como leídos.'
              : 'No pudimos marcar los avisos: ${error.mensaje}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final soloNoLeidos = ref.watch(soloNoLeidosProvider);
    final noLeidos = ref.watch(contadorAvisosProvider).value ?? 0;
    final hayNoLeidos =
        noLeidos > 0 ||
        (widget.hayAvisos?.elementos.any((a) => !a.leida) ?? false);
    return Wrap(
      spacing: tokens.espacioMd,
      runSpacing: tokens.espacioSm,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        CfCheckbox(
          key: AvisosPage.claveFiltro,
          label: 'Solo no leídos',
          value: soloNoLeidos,
          onChanged: (v) => ref.read(soloNoLeidosProvider.notifier).cambiar(v),
        ),
        CfButton(
          key: AvisosPage.claveMarcarTodos,
          label: 'Marcar todos como leídos',
          icon: Icons.done_all_rounded,
          variant: CfButtonVariant.outlined,
          loading: _marcando,
          onPressed: hayNoLeidos && !_marcando ? _marcarTodos : null,
        ),
      ],
    );
  }
}

class _TarjetaAviso extends ConsumerWidget {
  const _TarjetaAviso({required this.aviso});

  final Aviso aviso;

  Future<void> _abrir(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    await ref.read(avisosProvider.notifier).marcarLeido(aviso);
    final ruta = AvisosPage.rutaDestino(aviso.destino);
    if (ruta != null) {
      router.go(ruta);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final a = aviso;
    final fecha = AvisosPage.fecha(a.creadaEn);
    return CfCard(
      key: AvisosPage.claveAviso(a.id),
      variant: a.leida ? CfCardVariant.blanca : CfCardVariant.pastel,
      padding: EdgeInsets.all(tokens.espacioMd),
      semanticLabel:
          '${a.leida ? '' : 'Sin leer. '}${a.titulo}. ${a.mensaje} $fecha',
      onTap: () => _abrir(context, ref),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AvisosPage.icono(a.tipo), color: AppColors.complementario),
          SizedBox(width: tokens.espacioMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: tokens.espacioSm,
                  runSpacing: tokens.espacioXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      a.titulo,
                      style: textos.titleSmall?.copyWith(
                        fontWeight: a.leida ? FontWeight.w500 : FontWeight.w700,
                      ),
                    ),
                    if (!a.leida)
                      const CfTag(
                        label: 'Nuevo',
                        rounded: true,
                        severity: CfTagSeverity.primary,
                      ),
                  ],
                ),
                if (a.mensaje.isNotEmpty) ...[
                  SizedBox(height: tokens.espacioXs),
                  Text(a.mensaje, style: textos.bodyMedium),
                ],
                SizedBox(height: tokens.espacioXs),
                Text(fecha, style: textos.bodySmall),
              ],
            ),
          ),
          if (a.destino != null)
            const Icon(Icons.chevron_right_rounded, color: AppColors.texto),
        ],
      ),
    );
  }
}
