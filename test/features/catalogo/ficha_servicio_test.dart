import 'dart:async';

import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/catalogo/domain/catalogo.dart';
import 'package:creafacil_app/features/catalogo/presentation/catalogo_page.dart';
import 'package:creafacil_app/features/catalogo/presentation/catalogo_providers.dart';
import 'package:creafacil_app/features/catalogo/presentation/ficha_servicio_page.dart';
import 'package:creafacil_app/features/contacto/data/abridor_enlaces.dart';
import 'package:creafacil_app/features/contacto/presentation/boton_whatsapp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/catalogo_falso.dart';
import '../../helpers/envolver.dart';

class _AbridorFalso implements AbridorEnlaces {
  final abiertos = <Uri>[];

  @override
  Future<bool> abrir(Uri enlace) async {
    abiertos.add(enlace);
    return true;
  }
}

const _error500 = ApiException(
  tipo: TipoErrorApi.servidor,
  codigo: 'ERROR_INTERNO',
  mensaje: 'El servidor tuvo un problema.',
  estadoHttp: 500,
);

void main() {
  late RepositorioCatalogoFalso repositorio;

  setUp(() => repositorio = RepositorioCatalogoFalso());

  Future<ProviderContainer> abrirFicha(
    WidgetTester tester,
    String id, {
    String numero = '',
    AbridorEnlaces? abridor,
  }) => montarApp(
    tester,
    ruta: Rutas.servicioCatalogo(id),
    extra: [
      ...catalogoSimulado(repositorio),
      whatsappNumeroProvider.overrideWithValue(numero),
      if (abridor != null) abridorEnlacesProvider.overrideWithValue(abridor),
    ],
  );

  Finder botonCotizar() => find.descendant(
    of: find.byKey(FichaServicioPage.claveCotizar),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  group('fichaServicioProvider (controlador)', () {
    ProviderContainer contenedor() {
      final c = ProviderContainer(overrides: catalogoSimulado(repositorio));
      addTearDown(c.dispose);
      return c;
    }

    test('pide la ficha al repositorio por su id', () async {
      final c = contenedor();
      final sub = c.listen(fichaServicioProvider('srv-mural'), (_, _) {});
      addTearDown(sub.close);

      expect(
        await c.read(fichaServicioProvider('srv-mural').future),
        fichaMural,
      );
      expect(repositorio.fichasPedidas, ['srv-mural']);
    });

    test('404 sin reintentos automáticos; invalidar vuelve a pedir', () async {
      final c = contenedor();
      final sub = c.listen(fichaServicioProvider('x'), (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        c.read(fichaServicioProvider('x').future),
        throwsA(errorServicioNoEncontrado),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(repositorio.fichasPedidas, ['x']);

      repositorio.ficha = (id) async => fichaMural;
      c.invalidate(fichaServicioProvider('x'));
      expect(await c.read(fichaServicioProvider('x').future), fichaMural);
      expect(repositorio.fichasPedidas, ['x', 'x']);
    });

    test('servicioNoDisponible: 404 y 400, no otros errores', () {
      expect(servicioNoDisponible(errorServicioNoEncontrado), isTrue);
      expect(
        servicioNoDisponible(
          const ApiException(
            tipo: TipoErrorApi.validacion,
            codigo: 'VALIDACION',
            mensaje: 'x',
            estadoHttp: 400,
          ),
        ),
        isTrue,
      );
      expect(servicioNoDisponible(_error500), isFalse);
      expect(servicioNoDisponible(StateError('x')), isFalse);
      expect(servicioNoDisponible(null), isFalse);
    });
  });

  testWidgets('ficha completa: galería, categoría, precio con su nota, '
      'secciones y materiales', (tester) async {
    await abrirFicha(tester, 'srv-mural');

    expect(find.byType(FichaServicioPage), findsOneWidget);
    // Título en la barra y en la ficha.
    expect(find.text('Mural infantil'), findsNWidgets(2));
    expect(find.text('Murales'), findsOneWidget);
    expect(find.text(r'Desde $ 120,50 (referencial)'), findsOneWidget);
    expect(find.text(FichaServicioPage.notaPrecio), findsOneWidget);
    expect(find.text('1 de 3'), findsOneWidget);
    expect(find.byKey(CfGaleriaFotos.claveMiniatura(2)), findsOneWidget);
    for (final t in [
      'Descripción',
      fichaMural.descripcion!,
      'Dimensiones orientativas',
      fichaMural.dimensionesOrientativas!,
      'Observaciones',
      fichaMural.observaciones!,
      'Materiales habituales',
      'Barniz',
      'Pintura acrílica',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text(BotonWhatsApp.etiqueta), findsOneWidget);
    // «Pedir cotización» se ve deshabilitado hasta la Fase 3.
    expect(tester.widget<ButtonStyleButton>(botonCotizar()).enabled, isFalse);
    expect(find.text(FichaServicioPage.textoProximamente), findsOneWidget);
  });

  testWidgets('ficha sin fotos, sin precio y sin secciones', (tester) async {
    await abrirFicha(tester, 'srv-mural-2');

    expect(find.text('Mural de jardín'), findsNWidgets(2));
    expect(find.byKey(CfGaleriaFotos.claveSinFotos), findsOneWidget);
    expect(find.textContaining('Desde'), findsNothing);
    expect(find.text(FichaServicioPage.notaPrecio), findsNothing);
    for (final t in [
      'Descripción',
      'Dimensiones orientativas',
      'Observaciones',
      'Materiales habituales',
    ]) {
      expect(find.text(t), findsNothing, reason: t);
    }
    expect(find.byType(CfCard), findsNothing);
  });

  testWidgets('WhatsApp en coral con el mensaje prellenado del servicio', (
    tester,
  ) async {
    final abridor = _AbridorFalso();
    await abrirFicha(
      tester,
      'srv-mural',
      numero: '593000000000',
      abridor: abridor,
    );

    final boton = find.widgetWithText(CfButton, BotonWhatsApp.etiqueta);
    expect(tester.widget<CfButton>(boton).variant, CfButtonVariant.primary);
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();

    final enlace = abridor.abiertos.single;
    expect(enlace.host, 'wa.me');
    expect(enlace.path, '/593000000000');
    expect(
      enlace.queryParameters['text'],
      FichaServicioPage.mensajeWhatsApp('Mural infantil'),
    );
    expect(enlace.queryParameters['text'], contains('«Mural infantil»'));
  });

  testWidgets('sin número de WhatsApp el botón queda deshabilitado', (
    tester,
  ) async {
    await abrirFicha(tester, 'srv-mural');

    expect(
      tester
          .widget<CfButton>(
            find.widgetWithText(CfButton, BotonWhatsApp.etiqueta),
          )
          .onPressed,
      isNull,
    );
    expect(find.text(BotonWhatsApp.textoSinNumero), findsOneWidget);
  });

  testWidgets('tocar la foto abre el visor a pantalla completa', (
    tester,
  ) async {
    await abrirFicha(tester, 'srv-mural');

    await tester.tap(find.byKey(CfGaleriaFotos.claveFotoPrincipal));
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsOneWidget);

    await tester.tap(find.byKey(VisorFotos.claveCerrar));
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsNothing);
    expect(find.byType(FichaServicioPage), findsOneWidget);
  });

  testWidgets('404: «Este servicio ya no está disponible» y «Volver al '
      'catálogo»', (tester) async {
    final contenedor = await abrirFicha(tester, 'no-existe');

    expect(find.text(FichaServicioPage.textoNoDisponible), findsOneWidget);
    expect(find.byType(CfErrorState), findsNothing);

    await tester.tap(find.text('Volver al catálogo'));
    await tester.pumpAndSettle();
    expect(rutaActual(contenedor), Rutas.catalogo);
    expect(find.byType(CatalogoPage), findsOneWidget);
  });

  testWidgets('400 (id no válido) también se ve como no disponible', (
    tester,
  ) async {
    repositorio.ficha = (id) async => throw const ApiException(
      tipo: TipoErrorApi.validacion,
      codigo: 'VALIDACION',
      mensaje: 'Los datos enviados no son válidos.',
      estadoHttp: 400,
    );
    await abrirFicha(tester, 'abc');

    expect(find.text(FichaServicioPage.textoNoDisponible), findsOneWidget);
  });

  testWidgets('error con «Reintentar» que vuelve a cargar', (tester) async {
    repositorio.ficha = (id) async => throw _error500;
    await abrirFicha(tester, 'srv-mural');

    expect(find.byType(CfErrorState), findsOneWidget);
    expect(find.text('El servidor tuvo un problema.'), findsOneWidget);

    repositorio.ficha = fichaLocal(fichasDePrueba);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.byType(CfErrorState), findsNothing);
    expect(find.text(r'Desde $ 120,50 (referencial)'), findsOneWidget);
    expect(repositorio.fichasPedidas, ['srv-mural', 'srv-mural']);
  });

  testWidgets('un error inesperado muestra un mensaje genérico', (
    tester,
  ) async {
    repositorio.ficha = (id) async => throw StateError('x');
    await abrirFicha(tester, 'srv-mural');

    expect(
      find.text('Revisa tu conexión e inténtalo de nuevo.'),
      findsOneWidget,
    );
  });

  testWidgets('muestra la carga y luego la ficha', (tester) async {
    final espera = Completer<FichaServicio>();
    repositorio.ficha = (id) => espera.future;
    final contenedor = await montarApp(
      tester,
      extra: catalogoSimulado(repositorio),
    );

    contenedor
        .read(appRouterProviderParaPrueba)
        .go(Rutas.servicioCatalogo('srv-mural'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CfSpinner), findsOneWidget);
    expect(find.text(FichaServicioPage.titulo), findsOneWidget);

    espera.complete(fichaMural);
    await tester.pumpAndSettle();
    expect(find.text('Mural infantil'), findsNWidgets(2));
  });

  testWidgets('la foto principal se anuncia con su posición y el servicio', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await abrirFicha(tester, 'srv-mural');

    expect(
      find.bySemanticsLabel('Foto 1 de 3 de Mural infantil'),
      findsOneWidget,
    );
    semantica.dispose();
  });

  for (final ancho in [375.0, 768.0, 1280.0]) {
    testWidgets('la ficha se adapta sin desbordes a ${ancho.toInt()} px', (
      tester,
    ) async {
      fijarVentana(tester, ancho, 900);
      await abrirFicha(tester, 'srv-mural');

      expect(tester.takeException(), isNull);
      final galeria = tester.getRect(
        find.byKey(FichaServicioPage.claveColumnaGaleria),
      );
      final datos = tester.getRect(
        find.byKey(FichaServicioPage.claveColumnaDatos),
      );
      expect(galeria.left, greaterThanOrEqualTo(0));
      expect(datos.right, lessThanOrEqualTo(ancho));
      if (ancho >= 1024) {
        // Dos columnas: la galería a la izquierda y los datos a la derecha.
        expect(datos.left, greaterThan(galeria.right));
        expect(datos.top, galeria.top);
      } else {
        // Una columna: los datos debajo de la galería.
        expect(datos.top, greaterThan(galeria.bottom));
        expect(datos.width, galeria.width);
      }
    });
  }
}
