import 'package:creafacil_app/features/catalogo/domain/catalogo.dart';
import 'package:creafacil_app/features/catalogo/presentation/catalogo_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalogo_falso.dart';

void main() {
  late RepositorioCatalogoFalso repositorio;
  late ProviderContainer contenedor;

  setUp(() {
    repositorio = RepositorioCatalogoFalso();
    contenedor = ProviderContainer(overrides: catalogoSimulado(repositorio));
    addTearDown(contenedor.dispose);
  });

  FiltroCatalogoController filtro() =>
      contenedor.read(filtroCatalogoProvider.notifier);

  test('FiltroCatalogo: vacío, igualdad y hash', () {
    expect(const FiltroCatalogo().vacio, isTrue);
    expect(const FiltroCatalogo(q: 'a').vacio, isFalse);
    expect(const FiltroCatalogo(categoriaId: 'c').vacio, isFalse);
    expect(const FiltroCatalogo(q: 'a'), const FiltroCatalogo(q: 'a'));
    expect(
      const FiltroCatalogo(q: 'a').hashCode,
      const FiltroCatalogo(q: 'a').hashCode,
    );
    expect(const FiltroCatalogo(q: 'a') == const FiltroCatalogo(), isFalse);
  });

  test('sin filtro, una sola petición para la lista y los chips', () async {
    contenedor
      ..listen(catalogoProvider, (a, b) {})
      ..listen(catalogoCompletoProvider, (a, b) {});

    final datos = await contenedor.read(catalogoProvider.future);

    expect(datos, hasLength(2));
    expect(repositorio.consultas, [(q: '', categoriaId: null)]);
  });

  test('filtrar por categoría pide al servidor solo esa categoría', () async {
    contenedor.listen(catalogoProvider, (a, b) {});
    await contenedor.read(catalogoProvider.future);

    filtro().elegirCategoria('cat-pinatas');
    final datos = await contenedor.read(catalogoProvider.future);

    expect(datos.single.id, 'cat-pinatas');
    expect(repositorio.consultas.last, (q: '', categoriaId: 'cat-pinatas'));

    // Elegir la misma categoría no repite la petición.
    final antes = repositorio.consultas.length;
    filtro().elegirCategoria('cat-pinatas');
    await contenedor.read(catalogoProvider.future);
    expect(repositorio.consultas, hasLength(antes));
  });

  test('la búsqueda espera a que se deje de escribir (debounce)', () async {
    contenedor.listen(filtroCatalogoProvider, (a, b) {});
    filtro()
      ..escribir('m')
      ..escribir('mu')
      ..escribir(' mural ');
    await Future<void>.delayed(FiltroCatalogoController.espera ~/ 2);
    expect(contenedor.read(filtroCatalogoProvider).q, '');

    await Future<void>.delayed(FiltroCatalogoController.espera);
    expect(contenedor.read(filtroCatalogoProvider).q, 'mural');
  });

  test('buscar combina el texto con la categoría elegida', () async {
    contenedor.listen(catalogoProvider, (a, b) {});
    filtro()
      ..elegirCategoria('cat-murales')
      ..buscar('jardín');

    final datos = await contenedor.read(catalogoProvider.future);

    expect(datos.single.servicios.single.nombre, 'Mural de jardín');
    expect(repositorio.consultas.last, (
      q: 'jardín',
      categoriaId: 'cat-murales',
    ));
    expect(
      contenedor.read(filtroCatalogoProvider),
      const FiltroCatalogo(q: 'jardín', categoriaId: 'cat-murales'),
    );
  });

  test('limpiar vuelve al catálogo completo y cancela la espera', () async {
    contenedor.listen(filtroCatalogoProvider, (a, b) {});
    filtro()
      ..buscar('mural')
      ..elegirCategoria('cat-murales')
      ..escribir('otra')
      ..limpiar();
    await Future<void>.delayed(FiltroCatalogoController.espera * 2);
    expect(contenedor.read(filtroCatalogoProvider).vacio, isTrue);
  });

  test('el error del servidor llega al provider sin reintentos', () async {
    repositorio.respuesta = (c) async => throw Exception('caída');
    contenedor.listen(catalogoProvider, (a, b) {});

    await expectLater(
      contenedor.read(catalogoProvider.future),
      throwsException,
    );
    expect(repositorio.consultas, hasLength(1));
  });
}
