import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/autenticacion/presentation/autenticacion_providers.dart';
import 'package:creafacil_app/features/contacto/presentation/boton_whatsapp.dart';
import 'package:creafacil_app/features/cotizacion/domain/mis_cotizaciones.dart';
import 'package:creafacil_app/features/cotizacion/presentation/mi_cotizacion_detalle_page.dart';
import 'package:creafacil_app/features/cotizacion/presentation/mis_cotizaciones_page.dart';
import 'package:creafacil_app/features/cotizacion/presentation/pedir_cotizacion_page.dart';
import 'package:creafacil_app/features/cotizacion/presentation/widgets/comunes_mis_cotizaciones.dart';
import 'package:creafacil_app/features/inicio/presentation/inicio_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/catalogo_falso.dart';
import '../../helpers/cotizacion_falsa.dart';
import '../../helpers/envolver.dart';
import '../../helpers/mis_cotizaciones_falso.dart';
import '../../helpers/sesion_falsa.dart';
import '../../helpers/solicitudes_falso.dart';

void main() {
  late RepositorioMisCotizacionesFalso repo;

  setUp(() => repo = RepositorioMisCotizacionesFalso());

  Future<ProviderContainer> abrir(
    WidgetTester tester,
    String ruta, {
    bool conSesion = true,
    double ancho = 1280,
    List<Override> extra = const [],
  }) {
    fijarVentana(tester, ancho, 2400);
    return montarApp(
      tester,
      ruta: ruta,
      almacen: AlmacenSesionMemoria(conSesion ? sesionPrueba() : null),
      extra: [
        ...misCotizacionesSimuladas(repo),
        whatsappNumeroProvider.overrideWithValue('593991234567'),
        ...extra,
      ],
    );
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('lista «Mis cotizaciones» [RF-09]', () {
    testWidgets('muestra servicio, fecha, valor y estado de cada una', (
      tester,
    ) async {
      repo.cotizaciones.addAll([
        cotizacionCliente(id: 'a'),
        cotizacionCliente(
          id: 'b',
          estado: EstadoCotizacion.enviada,
          servicio: 'Mural infantil',
          precioFinalCentavos: 12000,
        ),
        cotizacionCliente(id: 'c', estado: EstadoCotizacion.aceptada),
        cotizacionCliente(id: 'd', estado: EstadoCotizacion.rechazada),
      ]);
      await abrir(tester, Rutas.misCotizaciones);

      expect(find.text(MisCotizacionesPage.titulo), findsOneWidget);
      expect(find.text('En revisión'), findsOneWidget);
      expect(find.text('Lista para responder'), findsOneWidget);
      expect(find.text('Aceptada'), findsOneWidget);
      expect(find.text('Rechazada'), findsOneWidget);
      expect(find.text(r'Estimado: $ 49,60'), findsNWidgets(3));
      expect(find.text(r'Precio final: $ 120,00'), findsOneWidget);
      expect(find.text('Mural infantil'), findsOneWidget);
      expect(find.text('Solicitada el 08/12/2026'), findsNWidgets(4));
      expect(find.text('Mostrando 4 de 4'), findsOneWidget);

      final etiqueta = tester.widget<CfTag>(
        find.widgetWithText(CfTag, 'Lista para responder'),
      );
      expect(etiqueta.severity, CfTagSeverity.info);
    });

    testWidgets('vacía: mensaje y botón al catálogo', (tester) async {
      final c = await abrir(tester, Rutas.misCotizaciones);

      expect(find.text(MisCotizacionesPage.textoVacio), findsOneWidget);
      await tocar(tester, find.text('Ir al catálogo'));
      expect(rutaActual(c), Rutas.catalogo);
    });

    testWidgets('error: CfErrorState y «Reintentar» vuelve a pedir', (
      tester,
    ) async {
      repo.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      await abrir(tester, Rutas.misCotizaciones);

      expect(find.byType(CfErrorState), findsOneWidget);
      expect(find.text('No pudimos cargar tus cotizaciones'), findsOneWidget);

      repo
        ..error = null
        ..cotizaciones.add(cotizacionCliente());
      await tocar(tester, find.text('Reintentar'));
      expect(find.text('En revisión'), findsOneWidget);
    });

    testWidgets('paginación con «Cargar más» y error al cargar la siguiente', (
      tester,
    ) async {
      repo.cotizaciones.addAll([
        for (var i = 0; i < 12; i++) cotizacionCliente(id: 'c$i'),
      ]);
      repo.paginaConError = 2;
      await abrir(tester, Rutas.misCotizaciones);

      expect(
        find.byKey(MisCotizacionesPage.claveTarjeta('c9')),
        findsOneWidget,
      );
      expect(find.byKey(MisCotizacionesPage.claveTarjeta('c10')), findsNothing);

      await tocar(tester, find.byKey(MisCotizacionesPage.claveCargarMas));
      expect(find.text('No pudimos cargar más cotizaciones'), findsOneWidget);
      expect(
        find.byKey(MisCotizacionesPage.claveTarjeta('c0')),
        findsOneWidget,
      );

      repo.paginaConError = null;
      await tocar(tester, find.byKey(MisCotizacionesPage.claveCargarMas));
      expect(
        find.byKey(MisCotizacionesPage.claveTarjeta('c11')),
        findsOneWidget,
      );
      expect(find.byKey(MisCotizacionesPage.claveCargarMas), findsNothing);
      expect(find.text('Mostrando 12 de 12'), findsOneWidget);
      expect(repo.llamadas, ['listar:1', 'listar:2', 'listar:2']);
    });

    testWidgets('recargar y deslizar para actualizar piden la página 1', (
      tester,
    ) async {
      await abrir(tester, Rutas.misCotizaciones);
      repo.cotizaciones.add(cotizacionCliente());

      await tocar(tester, find.byKey(MisCotizacionesPage.claveRecargar));
      expect(find.text('En revisión'), findsOneWidget);

      // El RefreshIndicator exige arrastrar ¼ del alto (2400 px).
      await tester.fling(find.byType(ListView), const Offset(0, 1000), 1000);
      await tester.pumpAndSettle();
      expect(repo.llamadas.where((l) => l == 'listar:1').length, 3);
    });

    testWidgets('tocar una tarjeta abre su detalle', (tester) async {
      repo.cotizaciones.add(cotizacionCliente(id: 'cot-9'));
      final c = await abrir(tester, Rutas.misCotizaciones);

      await tocar(
        tester,
        find.byKey(MisCotizacionesPage.claveTarjeta('cot-9')),
      );
      expect(rutaActual(c), Rutas.miCotizacion('cot-9'));
      expect(find.text(MiCotizacionDetallePage.titulo), findsOneWidget);
    });
  });

  group('acceso [RN-05]', () {
    testWidgets('sin sesión redirige a iniciar sesión y vuelve', (
      tester,
    ) async {
      final c = await abrir(
        tester,
        Rutas.miCotizacion('cot-1'),
        conSesion: false,
      );
      expect(rutaActual(c), Rutas.accesoDesde(Rutas.miCotizacion('cot-1')));
      expect(repo.llamadas, isEmpty);

      repo.cotizaciones.add(cotizacionCliente());
      await c
          .read(sesionControllerProvider.notifier)
          .iniciarSesion(email: 'ana@app.creafacil.test', password: 'x');
      await tester.pumpAndSettle();
      expect(rutaActual(c), Rutas.miCotizacion('cot-1'));
    });

    testWidgets('entradas desde el inicio (botón y AppBar)', (tester) async {
      final c = await abrir(tester, Rutas.inicio, conSesion: false);

      await tocar(tester, find.byKey(InicioPage.claveMisCotizaciones));
      expect(rutaActual(c), Rutas.accesoDesde(Rutas.misCotizaciones));

      c.read(appRouterProviderParaPrueba).go(Rutas.inicio);
      await tester.pumpAndSettle();
      await tocar(tester, find.byKey(AccionMisCotizaciones.clave));
      expect(rutaActual(c), Rutas.accesoDesde(Rutas.misCotizaciones));
    });

    testWidgets('«Ver mis cotizaciones» tras enviar una cotización', (
      tester,
    ) async {
      final catalogo = RepositorioCatalogoFalso();
      final cotizar = RepositorioCotizacionFalso();
      final c = await abrir(
        tester,
        Rutas.cotizarServicio('srv-pinata-numeros'),
        extra: [
          ...catalogoSimulado(catalogo),
          ...cotizacionSimulada(cotizar),
          ...solicitudesSimuladas(RepositorioSolicitudesFalso()),
        ],
      );
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Piñata del número 5 en tonos rosados',
      );
      await elegirFecha(tester, '20');
      await tocar(tester, find.text(PedirCotizacionPage.textoEnviar));

      await tocar(
        tester,
        find.byKey(PedirCotizacionPage.claveVerMisCotizaciones),
      );
      expect(rutaActual(c), Rutas.misCotizaciones);
      expect(find.text(MisCotizacionesPage.titulo), findsOneWidget);
    });
  });

  group('detalle [RN-01]', () {
    testWidgets('estimada: datos, nota RN-01 y sin botones si está '
        'pendiente', (tester) async {
      repo.cotizaciones.add(cotizacionCliente());
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      expect(find.text('Piñata de números'), findsOneWidget);
      expect(find.text('En revisión'), findsOneWidget);
      expect(find.text(r'Estimado: $ 49,60'), findsOneWidget);
      expect(find.text(MiCotizacionDetallePage.notaEstimada), findsOneWidget);
      expect(find.text(MiCotizacionDetallePage.notaConfirmada), findsNothing);
      expect(find.text('Media'), findsOneWidget);
      expect(find.text('30.00 × — cm'), findsOneWidget);
      expect(find.text('Piñata del número 5 en tonos rosados'), findsOneWidget);
      expect(
        find.byKey(MiCotizacionDetallePage.claveObservaciones),
        findsNothing,
      );
      expect(find.byKey(MiCotizacionDetallePage.claveAceptar), findsNothing);
      expect(find.byKey(MiCotizacionDetallePage.claveRechazar), findsNothing);
      // Sin desglose: nunca materiales ni mano de obra.
      expect(find.textContaining('Mano de obra'), findsNothing);
    });

    testWidgets('con precio final: «Precio confirmado» y observaciones', (
      tester,
    ) async {
      repo.cotizaciones.add(
        cotizacionCliente(
          estado: EstadoCotizacion.enviada,
          precioFinalCentavos: 5500,
          observaciones: 'Incluye el palo para romperla.',
        ),
      );
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      expect(find.text(r'Precio final: $ 55,00'), findsOneWidget);
      expect(find.text(r'Estimado inicial: $ 49,60'), findsOneWidget);
      expect(find.text(MiCotizacionDetallePage.notaConfirmada), findsOneWidget);
      expect(find.text(MiCotizacionDetallePage.notaEstimada), findsNothing);
      expect(find.text('Incluye el palo para romperla.'), findsOneWidget);
      expect(find.text('Enviada el 09/12/2026'), findsNothing);
      expect(find.text('09/12/2026'), findsOneWidget);
    });

    for (final estado in [
      EstadoCotizacion.pendiente,
      EstadoCotizacion.aceptada,
      EstadoCotizacion.rechazada,
    ]) {
      testWidgets('sin botones en ${estado.etiqueta}', (tester) async {
        repo.cotizaciones.add(cotizacionCliente(estado: estado));
        await abrir(tester, Rutas.miCotizacion('cot-1'));
        expect(find.byKey(MiCotizacionDetallePage.claveAceptar), findsNothing);
        expect(find.byKey(MiCotizacionDetallePage.claveRechazar), findsNothing);
      });
    }

    testWidgets('404: «No encontramos esta cotización» y volver', (
      tester,
    ) async {
      final c = await abrir(tester, Rutas.miCotizacion('ajena'));

      expect(
        find.text(MiCotizacionDetallePage.textoNoEncontrada),
        findsOneWidget,
      );
      await tocar(tester, find.text('Volver a mis cotizaciones'));
      expect(rutaActual(c), Rutas.misCotizaciones);
    });

    testWidgets('error de red al cargar: reintentar', (tester) async {
      repo.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      await abrir(tester, Rutas.miCotizacion('cot-1'));
      expect(find.text('No pudimos cargar la cotización'), findsOneWidget);

      repo
        ..error = null
        ..cotizaciones.add(cotizacionCliente());
      await tocar(tester, find.text('Reintentar'));
      expect(find.text(MiCotizacionDetallePage.notaEstimada), findsOneWidget);
    });
  });

  group('aceptar y rechazar [RF-12]', () {
    setUp(
      () => repo.cotizaciones.add(
        cotizacionCliente(estado: EstadoCotizacion.enviada),
      ),
    );

    testWidgets('botones en ENVIADA: Aceptar principal y Rechazar '
        'secundario', (tester) async {
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      final aceptar = tester.widget<CfButton>(
        find.byKey(MiCotizacionDetallePage.claveAceptar),
      );
      final rechazar = tester.widget<CfButton>(
        find.byKey(MiCotizacionDetallePage.claveRechazar),
      );
      expect(aceptar.variant, CfButtonVariant.primary);
      expect(rechazar.variant, CfButtonVariant.outlined);
    });

    testWidgets('cancelar el diálogo no envía nada', (tester) async {
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveAceptar));
      expect(
        find.text(MiCotizacionDetallePage.mensajeConfirmarAceptar),
        findsOneWidget,
      );
      await tocar(tester, find.byKey(CfConfirmDialog.claveCancelar));
      expect(repo.llamadas.where((l) => l.startsWith('aceptar')), isEmpty);
    });

    testWidgets('aceptar confirmado: mensaje, recarga y sin botones', (
      tester,
    ) async {
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveAceptar));
      await tocar(tester, find.byKey(CfConfirmDialog.claveConfirmar));

      expect(repo.llamadas, contains('aceptar:cot-1'));
      expect(find.text(MiCotizacionDetallePage.textoAceptada), findsOneWidget);
      expect(find.text('Aceptada'), findsOneWidget);
      expect(find.byKey(MiCotizacionDetallePage.claveAceptar), findsNothing);
      expect(repo.llamadas.where((l) => l == 'obtener:cot-1').length, 2);
    });

    testWidgets('rechazar confirmado (diálogo de peligro)', (tester) async {
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveRechazar));
      expect(
        find.text(MiCotizacionDetallePage.mensajeConfirmarRechazar),
        findsOneWidget,
      );
      await tocar(tester, find.byKey(CfConfirmDialog.claveConfirmar));

      expect(repo.llamadas, contains('rechazar:cot-1'));
      expect(find.text(MiCotizacionDetallePage.textoRechazada), findsOneWidget);
      expect(find.text('Rechazada'), findsOneWidget);
      expect(find.byKey(MiCotizacionDetallePage.claveRechazar), findsNothing);
    });

    testWidgets('409: mensaje claro y recarga con el estado real', (
      tester,
    ) async {
      repo.estadoAntesDeResponder = EstadoCotizacion.rechazada;
      await abrir(tester, Rutas.miCotizacion('cot-1'));

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveAceptar));
      await tocar(tester, find.byKey(CfConfirmDialog.claveConfirmar));

      expect(find.text('La cotización cambió de estado'), findsOneWidget);
      expect(
        find.textContaining('Solo se puede aceptar una cotización enviada'),
        findsOneWidget,
      );
      expect(find.text('Rechazada'), findsOneWidget);
      expect(find.byKey(MiCotizacionDetallePage.claveAceptar), findsNothing);
    });

    testWidgets('404 al responder: «No encontramos esta cotización»', (
      tester,
    ) async {
      await abrir(tester, Rutas.miCotizacion('cot-1'));
      repo.errorAlResponder = errorApi(
        404,
        'NO_ENCONTRADO',
        'La cotización no existe.',
      );

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveRechazar));
      await tocar(tester, find.byKey(CfConfirmDialog.claveConfirmar));

      expect(
        find.text(MiCotizacionDetallePage.textoNoEncontrada),
        findsOneWidget,
      );
    });

    testWidgets('sin conexión: CfMessage y los botones siguen', (tester) async {
      await abrir(tester, Rutas.miCotizacion('cot-1'));
      repo.errorAlResponder = errorApi(
        503,
        'SERVICIO_NO_DISPONIBLE',
        'No pudimos conectar con el servidor.',
      );

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveAceptar));
      await tocar(tester, find.byKey(CfConfirmDialog.claveConfirmar));

      expect(find.text('No se pudo enviar tu respuesta'), findsOneWidget);
      expect(find.byKey(MiCotizacionDetallePage.claveAceptar), findsOneWidget);
      expect(repo.llamadas.where((l) => l == 'obtener:cot-1').length, 1);

      await tocar(tester, find.byTooltip('Cerrar'));
      expect(find.byKey(MiCotizacionDetallePage.claveMensaje), findsNothing);
    });
  });

  group('diseño adaptable [RNF-05]', () {
    for (final ancho in [360.0, 800.0, 1280.0]) {
      testWidgets('lista y detalle sin desbordes a $ancho px', (tester) async {
        repo.cotizaciones.add(
          cotizacionCliente(
            estado: EstadoCotizacion.enviada,
            servicio: 'Mural infantil personalizado para habitación',
            observaciones: 'Texto largo ' * 20,
          ),
        );
        final c = await abrir(tester, Rutas.misCotizaciones, ancho: ancho);
        expect(tester.takeException(), isNull);

        c.read(appRouterProviderParaPrueba).go(Rutas.miCotizacion('cot-1'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final aceptar = tester.widget<CfButton>(
          find.byKey(MiCotizacionDetallePage.claveAceptar),
        );
        expect(aceptar.expanded, ancho < 600);
        expect(
          tester
              .getSize(find.byKey(MiCotizacionDetallePage.claveAceptar))
              .width,
          ancho < 600 ? greaterThan(250) : lessThan(250),
        );
      });
    }
  });

  group('formato', () {
    test('medidas y etiquetas', () {
      expect(
        FormatoMisCotizaciones.medidas(
          cotizacionCliente(anchoCm: null, altoCm: null),
        ),
        isNull,
      );
      expect(
        FormatoMisCotizaciones.medidas(cotizacionCliente(altoCm: '20.00')),
        '30.00 × 20.00 cm',
      );
      expect(cotizacionCliente().sePuedeResponder, isFalse);
      expect(
        cotizacionCliente(estado: EstadoCotizacion.enviada).sePuedeResponder,
        isTrue,
      );
      expect(Rutas.esProtegida(Rutas.misCotizaciones), isTrue);
      expect(Rutas.esProtegida(Rutas.miCotizacion('x')), isTrue);
      expect(Rutas.esProtegida(Rutas.catalogo), isFalse);
    });
  });
}
