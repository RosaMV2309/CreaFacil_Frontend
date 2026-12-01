import 'dart:async';

import 'package:creafacil_app/core/design_system/cf_components.dart'
    show CfErrorState, CfSpinner;
import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/catalogo/domain/catalogo.dart';
import 'package:creafacil_app/features/catalogo/presentation/catalogo_page.dart';
import 'package:creafacil_app/features/catalogo/presentation/catalogo_providers.dart';
import 'package:creafacil_app/features/catalogo/presentation/ficha_servicio_page.dart';
import 'package:creafacil_app/features/catalogo/presentation/widgets/chips_categorias.dart';
import 'package:creafacil_app/features/catalogo/presentation/widgets/tarjeta_servicio.dart';
import 'package:creafacil_app/features/inicio/presentation/inicio_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/catalogo_falso.dart';
import '../../helpers/envolver.dart';

void main() {
  late RepositorioCatalogoFalso repositorio;

  setUp(() => repositorio = RepositorioCatalogoFalso());

  Future<void> abrirCatalogo(WidgetTester tester) async {
    await montarApp(
      tester,
      ruta: Rutas.catalogo,
      extra: catalogoSimulado(repositorio),
    );
  }

  Finder tarjeta(String id) => find.byKey(TarjetaServicio.clave(id));

  testWidgets('«Explorar el catálogo» abre el catálogo sin iniciar sesión', (
    tester,
  ) async {
    final contenedor = await montarApp(
      tester,
      extra: catalogoSimulado(repositorio),
    );
    expect(find.byType(InicioPage), findsOneWidget);

    await tester.tap(find.text('Explorar el catálogo'));
    await tester.pumpAndSettle();

    expect(rutaActual(contenedor), Rutas.catalogo);
    expect(find.byType(CatalogoPage), findsOneWidget);
    expect(find.text('Mural infantil'), findsOneWidget);

    // «Atrás» vuelve al inicio.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(rutaActual(contenedor), Rutas.inicio);
  });

  testWidgets('muestra las categorías con su descripción y sus servicios', (
    tester,
  ) async {
    await abrirCatalogo(tester);

    final seccion = find.byKey(SeccionCategoria.clave('cat-murales'));
    expect(seccion, findsOneWidget);
    expect(
      find.descendant(of: seccion, matching: find.text('Murales')),
      findsOneWidget,
    );
    expect(
      find.text('Murales pintados a mano para paredes interiores.'),
      findsOneWidget,
    );
    expect(
      find.descendant(of: seccion, matching: find.byType(TarjetaServicio)),
      findsNWidgets(3),
    );
    expect(find.byKey(SeccionCategoria.clave('cat-pinatas')), findsOneWidget);
    // Chips: «Todas» más una por categoría.
    expect(find.byKey(ChipsCategorias.clave(null)), findsOneWidget);
    expect(find.byKey(ChipsCategorias.clave('cat-pinatas')), findsOneWidget);
  });

  testWidgets('tarjeta con precio referencial y tarjeta sin precio', (
    tester,
  ) async {
    await abrirCatalogo(tester);

    expect(
      find.descendant(
        of: tarjeta('srv-mural'),
        matching: find.text(r'Desde $ 120,50 (referencial)'),
      ),
      findsOneWidget,
    );
    expect(find.text(r'Desde $ 1.234,50 (referencial)'), findsOneWidget);
    expect(
      find.descendant(
        of: tarjeta('srv-mural-2'),
        matching: find.textContaining('Desde'),
      ),
      findsNothing,
    );
    // Sin portada: marcador con la ilustración del logotipo.
    expect(
      find.descendant(
        of: tarjeta('srv-mural-2'),
        matching: find.byKey(PortadaServicio.claveMarcador),
      ),
      findsOneWidget,
    );
  });

  testWidgets('el lector de pantalla anuncia nombre y precio como botón', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await abrirCatalogo(tester);

    expect(
      tester.getSemantics(tarjeta('srv-mural')),
      matchesSemantics(
        label: r'Mural infantil. Desde $ 120,50 (referencial)',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    expect(
      tester.getSize(find.byKey(ChipsCategorias.clave('cat-murales'))).height,
      greaterThanOrEqualTo(48),
    );
    semantica.dispose();
  });

  testWidgets('al tocar una tarjeta abre la ficha del servicio', (
    tester,
  ) async {
    await abrirCatalogo(tester);
    final contenedor = ProviderScopeHelper.contenedor(tester);

    await tester.ensureVisible(tarjeta('srv-pinata'));
    await tester.pumpAndSettle();
    await tester.tap(tarjeta('srv-pinata'));
    await tester.pumpAndSettle();

    expect(rutaActual(contenedor), Rutas.servicioCatalogo('srv-pinata'));
    expect(find.byType(FichaServicioPage), findsOneWidget);
    expect(repositorio.fichasPedidas, ['srv-pinata']);

    // «Atrás» vuelve al catálogo.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(rutaActual(contenedor), Rutas.catalogo);
  });

  testWidgets('la ficha abierta directamente vuelve al catálogo', (
    tester,
  ) async {
    final contenedor = await montarApp(
      tester,
      ruta: Rutas.servicioCatalogo('srv-mural'),
      extra: catalogoSimulado(repositorio),
    );

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(rutaActual(contenedor), Rutas.catalogo);

    // «Atrás» desde el catálogo vuelve al inicio.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(rutaActual(contenedor), Rutas.inicio);
  });

  testWidgets('el chip de una categoría filtra en el servidor', (tester) async {
    await abrirCatalogo(tester);

    await tester.tap(find.byKey(ChipsCategorias.clave('cat-pinatas')));
    await tester.pumpAndSettle();

    expect(repositorio.consultas.last, (q: '', categoriaId: 'cat-pinatas'));
    expect(find.byKey(SeccionCategoria.clave('cat-murales')), findsNothing);
    expect(find.text('Piñata de estrella'), findsOneWidget);
    // Los chips siguen mostrando todas las categorías.
    expect(find.byKey(ChipsCategorias.clave('cat-murales')), findsOneWidget);

    await tester.tap(find.byKey(ChipsCategorias.clave(null)));
    await tester.pumpAndSettle();
    expect(find.byKey(SeccionCategoria.clave('cat-murales')), findsOneWidget);
  });

  testWidgets('buscar sin resultados y «Quitar filtros»', (tester) async {
    await abrirCatalogo(tester);

    await tester.enterText(find.byKey(CatalogoPage.claveBuscador), 'zzz');
    await tester.pump(FiltroCatalogoController.espera);
    await tester.pumpAndSettle();

    expect(repositorio.consultas.last, (q: 'zzz', categoriaId: null));
    expect(find.text(CatalogoPage.textoSinResultados), findsOneWidget);

    await tester.tap(find.text('Quitar filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Mural infantil'), findsOneWidget);
    expect(find.text('zzz'), findsNothing);
  });

  testWidgets('buscar con Enter filtra sin esperar', (tester) async {
    await abrirCatalogo(tester);

    await tester.enterText(find.byKey(CatalogoPage.claveBuscador), 'jardín');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Mural de jardín'), findsOneWidget);
    expect(find.text('Mural infantil'), findsNothing);
  });

  testWidgets('sin servicios publicados muestra el estado vacío', (
    tester,
  ) async {
    repositorio.respuesta = (c) async => [];
    await abrirCatalogo(tester);

    expect(find.text(CatalogoPage.textoVacio), findsOneWidget);
    expect(find.byType(ChipsCategorias), findsNothing);
  });

  testWidgets('error con «Reintentar» que vuelve a cargar', (tester) async {
    repositorio.respuesta = (c) async => throw const ApiException(
      tipo: TipoErrorApi.sinConexion,
      codigo: 'SIN_CONEXION',
      mensaje: 'No se pudo conectar con el servidor.',
    );
    await abrirCatalogo(tester);

    expect(find.byType(CfErrorState), findsOneWidget);
    expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);

    repositorio.respuesta = filtrarLocalmente(catalogoDePrueba);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.byType(CfErrorState), findsNothing);
    expect(find.text('Mural infantil'), findsOneWidget);
  });

  testWidgets('un error inesperado muestra un mensaje genérico', (
    tester,
  ) async {
    repositorio.respuesta = (c) async => throw StateError('x');
    await abrirCatalogo(tester);

    expect(
      find.text('Revisa tu conexión e inténtalo de nuevo.'),
      findsOneWidget,
    );
  });

  testWidgets('muestra la carga y luego el catálogo', (tester) async {
    final espera = Completer<List<CategoriaCatalogo>>();
    repositorio.respuesta = (c) => espera.future;
    await montarApp(tester, extra: catalogoSimulado(repositorio));
    final contenedor = ProviderScopeHelper.contenedor(tester);

    contenedor.read(appRouterProviderParaPrueba).go(Rutas.catalogo);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CfSpinner), findsOneWidget);

    espera.complete(catalogoDePrueba);
    await tester.pumpAndSettle();
    expect(find.text('Mural infantil'), findsOneWidget);
  });

  testWidgets('actualizar (botón y tirar hacia abajo) vuelve a pedir', (
    tester,
  ) async {
    await abrirCatalogo(tester);
    final antes = repositorio.consultas.length;

    await tester.tap(find.byKey(CatalogoPage.claveActualizar));
    await tester.pumpAndSettle();
    expect(repositorio.consultas.length, antes + 1);

    await tester.fling(find.text('Mural infantil'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(repositorio.consultas.length, antes + 2);
  });

  testWidgets('la portada con URL usa Image.network y su marcador de error', (
    tester,
  ) async {
    await montar(
      tester,
      const SizedBox(
        width: 200,
        height: 150,
        child: PortadaServicio(url: 'http://localhost:3000/uploads/a.png'),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
    // En las pruebas no hay red: la imagen falla y se ve el marcador.
    await tester.pumpAndSettle();
    expect(find.byKey(PortadaServicio.claveMarcador), findsOneWidget);
  });

  for (final ancho in [375.0, 768.0, 1280.0]) {
    testWidgets('el catálogo se adapta sin desbordes a ${ancho.toInt()} px', (
      tester,
    ) async {
      fijarVentana(tester, ancho, 900);
      await abrirCatalogo(tester);

      expect(tester.takeException(), isNull);
      final primera = tester.getRect(tarjeta('srv-mural'));
      final segunda = tester.getRect(tarjeta('srv-mural-2'));
      expect(primera.left, greaterThanOrEqualTo(0));
      expect(primera.right, lessThanOrEqualTo(ancho));
      // Las dos primeras tarjetas comparten fila en todos los anchos.
      expect(segunda.top, primera.top);
      expect(segunda.height, primera.height);
      // Más columnas cuanto más ancha es la pantalla.
      final esperadas = CatalogoPage.columnas(ancho);
      expect(primera.width, lessThan(ancho / esperadas));
      if (esperadas >= 3) {
        expect(tester.getRect(tarjeta('srv-mural-3')).top, primera.top);
      } else {
        expect(
          tester.getRect(tarjeta('srv-mural-3')).top,
          greaterThan(primera.bottom),
        );
      }
    });
  }

  test('columnas por ancho: 2 en móvil, 3 en tablet y 4 en escritorio', () {
    expect(CatalogoPage.columnas(375), 2);
    expect(CatalogoPage.columnas(768), 3);
    expect(CatalogoPage.columnas(1200), 4);
  });
}
