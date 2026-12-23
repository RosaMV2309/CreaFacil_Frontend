import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/rutas.dart';
import '../../../core/theme/app_colors.dart';
import 'avisos_providers.dart';

/// Campana de avisos de la barra superior con la insignia de no leídos
/// [RF-20]. Sin sesión de cliente no aparece.
///
/// Se refresca al abrir la pantalla, al volver a la app y cada
/// [intervaloAvisosProvider] (lo programa [ContadorAvisos]).
class CampanaAvisos extends ConsumerStatefulWidget {
  const CampanaAvisos({super.key});

  static const clave = ValueKey('appbar-avisos');
  static const claveInsignia = ValueKey('appbar-avisos-insignia');

  /// Texto de la insignia: hasta «99+».
  static String textoInsignia(int n) => n > 99 ? '99+' : '$n';

  @override
  ConsumerState<CampanaAvisos> createState() => _CampanaAvisosState();
}

class _CampanaAvisosState extends ConsumerState<CampanaAvisos> {
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onResume: _refrescar);
    // Al abrir otra pantalla con la campana, vuelve a consultar.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refrescar());
  }

  void _refrescar() {
    if (mounted && ref.read(hayClienteProvider)) {
      ref.read(contadorAvisosProvider.notifier).refrescar();
    }
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(hayClienteProvider)) {
      return const SizedBox.shrink();
    }
    final noLeidas = ref.watch(contadorAvisosProvider).value ?? 0;
    final descripcion = noLeidas == 0
        ? 'Avisos'
        : 'Avisos, ${CampanaAvisos.textoInsignia(noLeidas)} sin leer';
    return IconButton(
      key: CampanaAvisos.clave,
      tooltip: descripcion,
      onPressed: () => context.go(Rutas.avisos),
      icon: Badge(
        key: noLeidas > 0 ? CampanaAvisos.claveInsignia : null,
        isLabelVisible: noLeidas > 0,
        backgroundColor: AppColors.terciario,
        textColor: AppColors.texto,
        label: Text(
          CampanaAvisos.textoInsignia(noLeidas),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        child: Icon(
          noLeidas > 0
              ? Icons.notifications_active_outlined
              : Icons.notifications_none_rounded,
        ),
      ),
    );
  }
}
