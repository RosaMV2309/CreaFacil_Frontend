import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/red.dart';
import '../data/catalogo_repository_impl.dart';
import '../domain/catalogo.dart';

final catalogoRepositoryProvider = Provider<CatalogoRepository>(
  (ref) => CatalogoRepositoryImpl(
    ref.watch(apiClientProvider),
    apiUrl: ref.watch(apiUrlProvider),
  ),
);

/// Búsqueda y filtro por categoría del catálogo [RF-03].
///
/// [escribir] espera [espera] sin cambios antes de buscar (debounce), para
/// no llamar a la API con cada letra.
class FiltroCatalogoController extends Notifier<FiltroCatalogo> {
  static const espera = Duration(milliseconds: 400);

  Timer? _temporizador;

  @override
  FiltroCatalogo build() {
    ref.onDispose(() => _temporizador?.cancel());
    return const FiltroCatalogo();
  }

  /// Texto que se está escribiendo en el buscador.
  void escribir(String texto) {
    _temporizador?.cancel();
    _temporizador = Timer(espera, () => buscar(texto));
  }

  /// Busca ya (por ejemplo, al pulsar Enter).
  void buscar(String texto) {
    _temporizador?.cancel();
    final q = texto.trim();
    if (q != state.q) {
      state = FiltroCatalogo(q: q, categoriaId: state.categoriaId);
    }
  }

  /// Elige una categoría o, con `null`, todas.
  void elegirCategoria(String? categoriaId) {
    if (categoriaId != state.categoriaId) {
      state = FiltroCatalogo(q: state.q, categoriaId: categoriaId);
    }
  }

  /// Quita la búsqueda y la categoría.
  void limpiar() {
    _temporizador?.cancel();
    state = const FiltroCatalogo();
  }
}

final filtroCatalogoProvider =
    NotifierProvider.autoDispose<FiltroCatalogoController, FiltroCatalogo>(
      FiltroCatalogoController.new,
    );

/// Catálogo completo, sin filtros: da las categorías de los chips y evita
/// una segunda petición cuando no hay filtro.
///
/// Sin reintentos automáticos: la clienta decide con «Reintentar».
final catalogoCompletoProvider =
    FutureProvider.autoDispose<List<CategoriaCatalogo>>(
      (ref) => ref.watch(catalogoRepositoryProvider).obtener(),
      retry: (intentos, error) => null,
    );

/// Lo que se ve en pantalla según el filtro. La búsqueda y el filtro los
/// resuelve el servidor (`?q=&categoriaId=`).
final catalogoProvider = FutureProvider.autoDispose<List<CategoriaCatalogo>>((
  ref,
) {
  final filtro = ref.watch(filtroCatalogoProvider);
  if (filtro.vacio) {
    return ref.watch(catalogoCompletoProvider.future);
  }
  return ref
      .watch(catalogoRepositoryProvider)
      .obtener(q: filtro.q, categoriaId: filtro.categoriaId);
}, retry: (intentos, error) => null);

/// Ficha de un servicio por su id [RF-04]. Sin reintentos automáticos: la
/// clienta decide con «Reintentar» (`ref.invalidate`).
final fichaServicioProvider = FutureProvider.autoDispose
    .family<FichaServicio, String>(
      (ref, id) => ref.watch(catalogoRepositoryProvider).obtenerServicio(id),
      retry: (intentos, error) => null,
    );

/// `true` si el error significa que el servicio ya no se puede ver: 404
/// (no existe, inactivo o categoría inactiva) o 400 (id con un formato que
/// nunca corresponderá a un servicio, por ejemplo una URL mal copiada).
bool servicioNoDisponible(Object? error) =>
    error is ApiException &&
    (error.tipo == TipoErrorApi.noEncontrado ||
        (error.tipo == TipoErrorApi.validacion && error.estadoHttp == 400));
