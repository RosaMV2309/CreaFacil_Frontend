import 'dart:convert';
import 'dart:io';

import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/autenticacion/presentation/widgets/cuenta_widgets.dart';
import 'package:creafacil_app/features/avisos/data/avisos_repository_impl.dart';
import 'package:creafacil_app/features/avisos/domain/avisos.dart';
import 'package:creafacil_app/features/avisos/presentation/avisos_page.dart';
import 'package:creafacil_app/features/avisos/presentation/avisos_providers.dart';
import 'package:creafacil_app/features/avisos/presentation/campana_avisos.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_falsa.dart';
import '../../helpers/app_prueba.dart';
import '../../helpers/avisos_falso.dart';
import '../../helpers/envolver.dart';
import '../../helpers/mis_cotizaciones_falso.dart';
import '../../helpers/pedidos_falso.dart';
import '../../helpers/sesion_falsa.dart';

Object? fixture(String nombre) => jsonDecode(
  File('test/fixtures/api/$nombre').readAsStringSync(encoding: utf8),
);

final _insignia = find.byKey(CampanaAvisos.claveInsignia);
final _campana = find.byKey(CampanaAvisos.clave);

void main() {
  group('contrato /notificaciones [RF-20]', () {
    test('lista: tipos, destino, leída, paginación y tipo desconocido', () {
      final p = AvisosModelo.pagina(fixture('notificaciones_lista.json'));
      expect(p.noLeidas, 3);
      expect(p.total, 5);
      expect(p.pagina, 1);
      expect(p.hayMas, isTrue);
      final [cot, ped, otro] = p.datos;
      expect(cot.id, 'not-ejemplo-1');
      expect(cot.tipo, TipoAviso.cotizacionDisponible);
      expect(cot.leida, isFalse);
      expect(cot.leidaEn, isNull);
      expect(cot.destino!.tipo, TipoDestinoAviso.cotizacion);
      expect(cot.destino!.id, 'cot-ejemplo-1');
      expect(cot.creadaEn, DateTime.utc(2027, 1, 5, 15, 30).toLocal());
      expect(ped.tipo, TipoAviso.cambioEstadoPedido);
      expect(ped.leida, isTrue);
      expect(ped.leidaEn, isNotNull);
      expect(ped.destino!.tipo, TipoDestinoAviso.pedido);
      expect(otro.tipo, TipoAviso.otro);
      expect(otro.destino, isNull);
      expect(otro.referenciaId, isNull);
    });

    test('contador y marcar leído', () {
      expect(AvisosModelo.noLeidas(fixture('notificaciones_contador.json')), 3);
      final m = AvisosModelo.marcado(fixture('notificacion_leida.json'));
      expect(m.noLeidas, 2);
      expect(m.aviso.leida, isTrue);
      expect(m.aviso.leidaEn, DateTime.utc(2027, 1, 5, 16).toLocal());
    });

    test('lectura tolerante y errores de forma', () {
      final base = {
        'id': 'a',
        'tipo': 'ABONO_RECHAZADO',
        'titulo': ' ',
        'creadaEn': '2027-01-01T00:00:00.000Z',
        'destino': {'tipo': 'PAGO', 'id': 'x'},
      };
      final a = AvisosModelo.aviso(base);
      expect(a.tipo, TipoAviso.abonoRechazado);
      expect(a.titulo, 'Aviso');
      expect(a.mensaje, '');
      expect(a.destino, isNull);
      expect(AvisosModelo.destino({'tipo': 'PEDIDO', 'id': ''}), isNull);
      expect(AvisosModelo.destino('x'), isNull);
      for (final tipo in TipoAviso.values.where((t) => t != TipoAviso.otro)) {
        expect(TipoAviso.desdeApi(tipo.valorApi), tipo);
      }
      expect(TipoAviso.desdeApi('OTRO'), TipoAviso.otro);
      expect(() => AvisosModelo.aviso(null), throwsFormatException);
      expect(() => AvisosModelo.aviso({'id': ''}), throwsFormatException);
      expect(() => AvisosModelo.aviso({'id': 'a'}), throwsFormatException);
      expect(() => AvisosModelo.pagina({'datos': 1}), throwsFormatException);
      expect(
        () => AvisosModelo.noLeidas({'noLeidas': -1}),
        throwsFormatException,
      );
      expect(() => AvisosModelo.marcado([]), throwsFormatException);
      // Sin paginación ni noLeidas: valores por defecto.
      final p = AvisosModelo.pagina({
        'datos': [base],
      });
      expect(p.total, 1);
      expect(p.hayMas, isFalse);
      expect(p.noLeidas, 1);
    });
  });

  group('repositorio de avisos', () {
    late AdaptadorHttpFalso adaptador;

    AvisosRepositoryImpl repo(Object cuerpo, {int estado = 200}) {
      adaptador = AdaptadorHttpFalso(
        (_) async => respuestaJson(estado, cuerpo),
      );
      return AvisosRepositoryImpl(
        ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          proveedorToken: const ProveedorTokenSinSesion(),
          dio: Dio()..httpClientAdapter = adaptador,
        ),
      );
    }

    test('listar envía filtro y paginación', () async {
      final p = await repo(fixture('notificaciones_lista.json')!)
          .listar(pagina: 2, soloNoLeidas: true);
      expect(p.datos, hasLength(3));
      final o = adaptador.peticiones.single;
      expect(o.method, 'GET');
      expect(o.path, endsWith('/notificaciones'));
      expect(o.queryParameters, {
        'soloNoLeidas': true,
        'pagina': 2,
        'porPagina': 20,
      });
    });

    test('contador, marcar uno y todos', () async {
      expect(await repo({'noLeidas': 4}).contador(), 4);
      expect(adaptador.peticiones.single.path, endsWith('/contador'));
      final m = await repo(fixture('notificacion_leida.json')!)
          .marcarLeido('a b');
      expect(m.noLeidas, 2);
      expect(adaptador.peticiones.single.method, 'PATCH');
      expect(adaptador.peticiones.single.path, endsWith('/a%20b/leida'));
      expect(await repo({'marcadas': 3, 'noLeidas': 0}).marcarTodos(), 3);
      expect(
        adaptador.peticiones.single.path,
        endsWith('/notificaciones/leidas'),
      );
    });

    test('respuestas ilegibles y 404', () async {
      await expectLater(
        repo({'x': 1}).marcarTodos(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        repo({'x': 1}).contador(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        repo({
          'error': {'codigo': 'NO_ENCONTRADO', 'mensaje': 'No existe.'},
        }, estado: 404).marcarLeido('z'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.tipo,
            'tipo',
            TipoErrorApi.noEncontrado,
          ),
        ),
      );
    });
  });

  group('campana y pantalla «Avisos» [RF-20][RNF-05]', () {
    late RepositorioAvisosFalso avisos;
    late RepositorioMisCotizacionesFalso cotizaciones;
    late RepositorioPedidosFalso pedidos;

    setUp(() {
      avisos = RepositorioAvisosFalso();
      cotizaciones = RepositorioMisCotizacionesFalso();
      pedidos = RepositorioPedidosFalso();
    });

    Future<ProviderContainer> abrir(
      WidgetTester tester, {
      String ruta = Rutas.inicio,
      bool conSesion = true,
      double ancho = 1280,
      Duration? intervalo,
    }) {
      fijarVentana(tester, ancho, 2400);
      return montarApp(
        tester,
        ruta: ruta,
        avisos: avisos,
        almacen: AlmacenSesionMemoria(conSesion ? sesionPrueba() : null),
        extra: [
          ...misCotizacionesSimuladas(cotizaciones),
          ...pedidosSimulados(pedidos),
          if (intervalo != null)
            intervaloAvisosProvider.overrideWithValue(intervalo),
        ],
      );
    }

    Future<void> tocar(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    String textoInsignia(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(of: _insignia, matching: find.byType(Text)),
        )
        .data!;

    test('insignia hasta 99+', () {
      expect(CampanaAvisos.textoInsignia(1), '1');
      expect(CampanaAvisos.textoInsignia(99), '99');
      expect(CampanaAvisos.textoInsignia(100), '99+');
    });

    testWidgets('sin sesión no hay campana', (tester) async {
      await abrir(tester, conSesion: false);
      expect(_campana, findsNothing);
      expect(avisos.llamadas, isEmpty);
    });

    testWidgets('con sesión: insignia de no leídos y abre «Avisos»', (
      tester,
    ) async {
      avisos.avisos.addAll([
        avisoPrueba(),
        avisoPrueba(id: 'av-2', titulo: 'Tu pedido fue aceptado'),
        avisoPrueba(id: 'av-3', leida: true, titulo: 'Leído'),
      ]);
      final c = await abrir(tester);
      expect(_campana, findsOneWidget);
      expect(textoInsignia(tester), '2');

      await tocar(tester, _campana);
      expect(rutaActual(c), Rutas.avisos);
      expect(find.text('Tu pedido fue aceptado'), findsOneWidget);
      expect(find.text('Leído'), findsOneWidget);
      expect(find.text('Nuevo'), findsNWidgets(2));
      expect(find.text('20/12/2026 09:30'), findsNWidgets(3));
      final tarjeta = tester.widget<CfCard>(
        find.byKey(AvisosPage.claveAviso('av-3')),
      );
      expect(tarjeta.variant, CfCardVariant.blanca);
      // En «Avisos» no se repite la campana.
      expect(_campana, findsNothing);
      expect(find.byKey(AccionCuenta.clavePerfil), findsOneWidget);
    });

    testWidgets('sin no leídos no hay insignia', (tester) async {
      avisos.avisos.add(avisoPrueba(leida: true));
      await abrir(tester);
      expect(_campana, findsOneWidget);
      expect(_insignia, findsNothing);
    });

    testWidgets('servidor anterior (404): sin insignia ni error', (
      tester,
    ) async {
      avisos.error = errorApi(404, 'NO_ENCONTRADO', 'Ruta no encontrada.');
      await abrir(tester);
      expect(_insignia, findsNothing);
      await tocar(tester, _campana);
      expect(find.text(AvisosPage.textoVacio), findsOneWidget);
      expect(find.byType(CfErrorState), findsNothing);
    });

    testWidgets('error: mensaje y «Reintentar»', (tester) async {
      avisos.avisos.add(avisoPrueba());
      avisos.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      await abrir(tester, ruta: Rutas.avisos);
      expect(find.text('No pudimos cargar tus avisos'), findsOneWidget);
      avisos.error = null;
      await tocar(tester, find.text('Reintentar'));
      expect(find.byKey(AvisosPage.claveAviso('av-1')), findsOneWidget);
    });

    testWidgets('vacío y filtro «Solo no leídos»', (tester) async {
      await abrir(tester, ruta: Rutas.avisos);
      expect(find.text(AvisosPage.textoVacio), findsOneWidget);

      avisos.avisos.addAll([
        avisoPrueba(),
        avisoPrueba(id: 'av-2', leida: true, titulo: 'Leído'),
      ]);
      await tocar(tester, find.byKey(AvisosPage.claveFiltro));
      expect(avisos.llamadas, contains('listar:1:true'));
      expect(find.byKey(AvisosPage.claveAviso('av-1')), findsOneWidget);
      expect(find.text('Leído'), findsNothing);
    });

    testWidgets('«Cargar más» trae la página siguiente', (tester) async {
      avisos.avisos.addAll([
        for (var i = 0; i < 25; i++) avisoPrueba(id: 'av-$i', titulo: 'A$i'),
      ]);
      await abrir(tester, ruta: Rutas.avisos);
      expect(find.text('A24'), findsNothing);
      await tocar(tester, find.byKey(AvisosPage.claveCargarMas));
      expect(avisos.llamadas, contains('listar:2:false'));
      await tester.scrollUntilVisible(find.text('A24'), 300);
      await tester.scrollUntilVisible(find.text('Mostrando 25 de 25'), 300);
      expect(find.text('Mostrando 25 de 25'), findsOneWidget);
    });

    testWidgets('error al cargar más conserva la lista', (tester) async {
      avisos.avisos.addAll([
        for (var i = 0; i < 21; i++) avisoPrueba(id: 'av-$i', titulo: 'A$i'),
      ]);
      avisos.paginaConError = 2;
      await abrir(tester, ruta: Rutas.avisos);
      await tocar(tester, find.byKey(AvisosPage.claveCargarMas));
      expect(find.text('No pudimos cargar más avisos'), findsOneWidget);
      expect(find.text('A0'), findsOneWidget);
    });

    testWidgets('tocar un aviso de cotización lo marca y la abre', (
      tester,
    ) async {
      avisos.avisos.addAll([avisoPrueba(), avisoPrueba(id: 'av-2')]);
      final c = await abrir(tester, ruta: Rutas.avisos);
      await tocar(tester, find.byKey(AvisosPage.claveAviso('av-1')));
      expect(avisos.llamadas, contains('marcar:av-1'));
      expect(avisos.avisos.first.leida, isTrue);
      expect(rutaActual(c), Rutas.miCotizacion('cot-1'));
      expect(textoInsignia(tester), '1');
    });

    testWidgets('aviso de pedido abre el pedido aunque falle el marcado', (
      tester,
    ) async {
      avisos.avisos.add(
        avisoPrueba(
          tipo: TipoAviso.cambioEstadoPedido,
          destino: const DestinoAviso(
            tipo: TipoDestinoAviso.pedido,
            id: 'ped-1',
          ),
        ),
      );
      avisos.errorMarcar = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      final c = await abrir(tester, ruta: Rutas.avisos);
      await tocar(tester, find.byKey(AvisosPage.claveAviso('av-1')));
      expect(rutaActual(c), Rutas.miPedido('ped-1'));
      expect(avisos.avisos.first.leida, isFalse);
    });

    testWidgets('aviso sin destino: se marca y no navega; leído no se '
        'vuelve a marcar', (tester) async {
      avisos.avisos.addAll([
        avisoPrueba(tipo: TipoAviso.otro, destino: null),
        avisoPrueba(id: 'av-2', leida: true, destino: null),
      ]);
      final c = await abrir(tester, ruta: Rutas.avisos);
      await tocar(tester, find.byKey(AvisosPage.claveAviso('av-1')));
      expect(rutaActual(c), Rutas.avisos);
      final tarjeta = tester.widget<CfCard>(
        find.byKey(AvisosPage.claveAviso('av-1')),
      );
      expect(tarjeta.variant, CfCardVariant.blanca);
      await tocar(tester, find.byKey(AvisosPage.claveAviso('av-2')));
      expect(avisos.llamadas.where((l) => l.startsWith('marcar:')), [
        'marcar:av-1',
      ]);
    });

    testWidgets('«Marcar todos como leídos» (y con el filtro activo)', (
      tester,
    ) async {
      avisos.avisos.addAll([avisoPrueba(), avisoPrueba(id: 'av-2')]);
      await abrir(tester, ruta: Rutas.avisos);
      await tocar(tester, find.byKey(AvisosPage.claveMarcarTodos));
      expect(avisos.llamadas, contains('marcarTodos'));
      expect(
        find.text('Marcamos todos tus avisos como leídos.'),
        findsOneWidget,
      );
      expect(find.text('Nuevo'), findsNothing);
      final boton = tester.widget<CfButton>(
        find.byKey(AvisosPage.claveMarcarTodos),
      );
      expect(boton.onPressed, isNull);

      avisos.avisos.add(avisoPrueba(id: 'av-3'));
      await tocar(tester, find.byKey(AvisosPage.claveFiltro));
      expect(find.byKey(AvisosPage.claveAviso('av-3')), findsOneWidget);
      await tocar(tester, find.byKey(AvisosPage.claveMarcarTodos));
      expect(find.text(AvisosPage.textoVacioFiltro), findsOneWidget);
    });

    testWidgets('error al marcar todos se muestra', (tester) async {
      avisos.avisos.add(avisoPrueba());
      avisos.errorMarcar = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      await abrir(tester, ruta: Rutas.avisos);
      await tocar(tester, find.byKey(AvisosPage.claveMarcarTodos));
      expect(
        find.textContaining('No pudimos marcar los avisos'),
        findsOneWidget,
      );
      expect(find.text('Nuevo'), findsOneWidget);
    });

    testWidgets('el contador se refresca cada intervalo', (tester) async {
      avisos.avisos.add(avisoPrueba());
      await abrir(tester, intervalo: const Duration(seconds: 1));
      expect(textoInsignia(tester), '1');
      avisos.avisos.add(avisoPrueba(id: 'av-2'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(textoInsignia(tester), '2');
    });

    testWidgets('al abrir otra pantalla vuelve a consultar', (tester) async {
      avisos.avisos.add(avisoPrueba());
      final c = await abrir(tester);
      avisos.avisos.add(avisoPrueba(id: 'av-2'));
      c.read(appRouterProviderParaPrueba).go(Rutas.misPedidos);
      await tester.pumpAndSettle();
      expect(textoInsignia(tester), '2');
    });

    testWidgets('móvil: sin desbordes', (tester) async {
      avisos.avisos.addAll([
        avisoPrueba(
          mensaje:
              'Un mensaje largo para comprobar que la tarjeta se adapta al '
              'ancho del móvil sin desbordarse en ningún caso.',
        ),
        avisoPrueba(id: 'av-2', tipo: TipoAviso.entregaProxima),
      ]);
      await abrir(tester, ruta: Rutas.avisos, ancho: 360);
      expect(tester.takeException(), isNull);
      expect(find.byKey(AvisosPage.claveMarcarTodos), findsOneWidget);
    });

    test('icono por tipo y ruta por destino', () {
      for (final tipo in TipoAviso.values) {
        expect(AvisosPage.icono(tipo), isA<IconData>());
      }
      expect(AvisosPage.rutaDestino(null), isNull);
    });
  });
}
