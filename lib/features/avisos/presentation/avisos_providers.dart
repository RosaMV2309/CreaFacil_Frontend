import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../../../core/widgets/lista_paginada.dart';
import '../../autenticacion/domain/usuario.dart';
import '../../autenticacion/presentation/autenticacion_providers.dart';
import '../data/avisos_repository_impl.dart';
import '../domain/avisos.dart';

final avisosRepositoryProvider = Provider<AvisosRepository>(
  (ref) => AvisosRepositoryImpl(ref.watch(apiClientProvider)),
);

/// Cada cuánto se vuelve a consultar el contador de no leídos.
final intervaloAvisosProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 60),
);

/// `true` si hay sesión de CLIENTE (los avisos son solo suyos, RN-05).
final hayClienteProvider = Provider<bool>(
  (ref) =>
      ref.watch(usuarioActualProvider.select((u) => u?.rol)) ==
      RolUsuario.cliente,
);

/// Número de avisos no leídos para la insignia de la campana [RF-20].
///
/// - `null`: sin sesión de cliente o servidor sin avisos (404): sin insignia
///   y sin mostrar errores.
/// - Se vuelve a consultar con un único temporizador por consulta, que se
///   cancela al descartar el provider (sin bucles).
class ContadorAvisos extends AsyncNotifier<int?> {
  @override
  Future<int?> build() async {
    ref.watch(usuarioActualProvider.select((u) => u?.id));
    if (!ref.watch(hayClienteProvider)) {
      return null;
    }
    final temporizador = Timer(
      ref.watch(intervaloAvisosProvider),
      ref.invalidateSelf,
    );
    ref.onDispose(temporizador.cancel);
    try {
      return await ref.read(avisosRepositoryProvider).contador();
    } on ApiException {
      // La campana nunca muestra errores: sin insignia.
      return null;
    }
  }

  /// Fija el número devuelto por el servidor tras marcar avisos.
  void fijar(int noLeidas) {
    if (ref.read(hayClienteProvider)) {
      state = AsyncData(noLeidas);
    }
  }

  /// Vuelve a consultar si ya tenía un valor (no duplica la primera carga).
  void refrescar() {
    if (state.hasValue && !state.isLoading) {
      ref.invalidateSelf();
    }
  }
}

final contadorAvisosProvider =
    AsyncNotifierProvider.autoDispose<ContadorAvisos, int?>(ContadorAvisos.new);

/// Filtro «Solo no leídos» de la pantalla «Avisos».
class FiltroSoloNoLeidos extends Notifier<bool> {
  @override
  bool build() => false;

  void cambiar(bool valor) => state = valor;
}

final soloNoLeidosProvider = NotifierProvider<FiltroSoloNoLeidos, bool>(
  FiltroSoloNoLeidos.new,
);

/// Lista paginada de avisos de la clienta [RF-20][RN-05].
///
/// Si el servidor aún no tiene avisos (404), la lista queda vacía sin error.
class AvisosController extends AsyncNotifier<ListaPaginada<Aviso>> {
  static const porPagina = AvisosRepositoryImpl.porPaginaDefecto;

  bool _soloNoLeidos = false;

  @override
  Future<ListaPaginada<Aviso>> build() async {
    ref.watch(usuarioActualProvider.select((u) => u?.id));
    _soloNoLeidos = ref.watch(soloNoLeidosProvider);
    try {
      final pagina = await ref
          .read(avisosRepositoryProvider)
          .listar(pagina: 1, porPagina: porPagina, soloNoLeidas: _soloNoLeidos);
      _fijarContador(pagina.noLeidas);
      return _lista(pagina);
    } on ApiException catch (error) {
      if (error.tipo == TipoErrorApi.noEncontrado) {
        return const ListaPaginada(
          elementos: [],
          pagina: 1,
          hayMas: false,
          total: 0,
        );
      }
      rethrow;
    }
  }

  ListaPaginada<Aviso> _lista(PaginaAvisos p) => ListaPaginada(
    elementos: p.datos,
    pagina: p.pagina,
    hayMas: p.hayMas,
    total: p.total,
  );

  void _fijarContador(int noLeidas) =>
      ref.read(contadorAvisosProvider.notifier).fijar(noLeidas);

  Future<void> cargarMas() async {
    final actual = state.value;
    if (actual == null || !actual.hayMas || actual.cargandoMas) {
      return;
    }
    state = AsyncData(actual.copiar(cargandoMas: true));
    try {
      final siguiente = await ref
          .read(avisosRepositoryProvider)
          .listar(
            pagina: actual.pagina + 1,
            porPagina: porPagina,
            soloNoLeidas: _soloNoLeidos,
          );
      final ids = actual.elementos.map((a) => a.id).toSet();
      _fijarContador(siguiente.noLeidas);
      state = AsyncData(
        actual.copiar(
          elementos: [
            ...actual.elementos,
            ...siguiente.datos.where((a) => !ids.contains(a.id)),
          ],
          pagina: siguiente.pagina,
          hayMas: siguiente.hayMas,
          total: siguiente.total,
        ),
      );
    } on ApiException catch (error) {
      state = AsyncData(actual.copiar(errorMas: error));
    }
  }

  /// Marca [aviso] como leído (si no lo estaba). Un fallo no impide abrir
  /// su destino: el aviso sigue sin leer.
  Future<void> marcarLeido(Aviso aviso) async {
    if (aviso.leida) {
      return;
    }
    try {
      final marcado = await ref
          .read(avisosRepositoryProvider)
          .marcarLeido(aviso.id);
      _fijarContador(marcado.noLeidas);
      _reemplazar(
        (a) => a.id == aviso.id ? a.comoLeido(marcado.aviso.leidaEn) : a,
      );
    } on ApiException {
      return;
    }
  }

  /// Marca todos como leídos. Devuelve el error para mostrarlo, o `null`.
  Future<ApiException?> marcarTodos() async {
    try {
      await ref.read(avisosRepositoryProvider).marcarTodos();
      _fijarContador(0);
      if (_soloNoLeidos) {
        ref.invalidateSelf();
      } else {
        _reemplazar((a) => a.leida ? a : a.comoLeido());
      }
      return null;
    } on ApiException catch (error) {
      return error;
    }
  }

  void _reemplazar(Aviso Function(Aviso) cambio) {
    final actual = state.value;
    if (actual != null) {
      state = AsyncData(
        actual.copiar(elementos: actual.elementos.map(cambio).toList()),
      );
    }
  }
}

final avisosProvider =
    AsyncNotifierProvider.autoDispose<AvisosController, ListaPaginada<Aviso>>(
      AvisosController.new,
    );
