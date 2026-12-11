import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/autenticacion/presentation/autenticacion_providers.dart';
import 'package:creafacil_app/features/catalogo/presentation/ficha_servicio_page.dart';
import 'package:creafacil_app/features/contacto/presentation/boton_whatsapp.dart';
import 'package:creafacil_app/features/cotizacion/domain/cotizacion.dart';
import 'package:creafacil_app/features/cotizacion/presentation/cotizacion_providers.dart';
import 'package:creafacil_app/features/cotizacion/presentation/pedir_cotizacion_page.dart';
import 'package:creafacil_app/features/solicitudes/domain/solicitud.dart'
    show ValidacionesSolicitud;
import 'package:creafacil_app/features/solicitudes/presentation/widgets/campos_solicitud.dart';
import 'package:creafacil_app/features/solicitudes/presentation/widgets/exito_solicitud.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/catalogo_falso.dart';
import '../../helpers/cotizacion_falsa.dart';
import '../../helpers/envolver.dart';
import '../../helpers/sesion_falsa.dart';
import '../../helpers/solicitudes_falso.dart';

const _estimado = r'Estimado: $ 10,30';

void main() {
  late RepositorioCatalogoFalso catalogo;
  late RepositorioCotizacionFalso cotizaciones;
  late RepositorioSolicitudesFalso solicitudes;
  late SelectorImagenesFalso solicitudesSelector;

  setUp(() {
    catalogo = RepositorioCatalogoFalso();
    cotizaciones = RepositorioCotizacionFalso();
    solicitudes = RepositorioSolicitudesFalso();
    solicitudesSelector = SelectorImagenesFalso();
  });

  Future<ProviderContainer> abrir(
    WidgetTester tester,
    String ruta, {
    bool conSesion = false,
    double ancho = 1280,
  }) {
    fijarVentana(tester, ancho, 2400);
    return montarApp(
      tester,
      ruta: ruta,
      almacen: AlmacenSesionMemoria(conSesion ? sesionPrueba() : null),
      extra: [
        ...catalogoSimulado(catalogo),
        ...cotizacionSimulada(cotizaciones),
        ...solicitudesSimuladas(solicitudes, solicitudesSelector),
        whatsappNumeroProvider.overrideWithValue('593991234567'),
      ],
    );
  }

  Future<ProviderContainer> abrirFormulario(
    WidgetTester tester, {
    String id = 'srv-pinata-numeros',
    bool conSesion = false,
    double ancho = 1280,
  }) => abrir(
    tester,
    Rutas.cotizarServicio(id),
    conSesion: conSesion,
    ancho: ancho,
  );

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> calcular(WidgetTester tester) =>
      tocar(tester, find.text(PedirCotizacionPage.textoCalcular));

  Future<void> enviar(WidgetTester tester) =>
      tocar(tester, find.text(PedirCotizacionPage.textoEnviar));

  Finder casilla(String nombre) => find.widgetWithText(CfCheckbox, nombre);

  group('ficha del servicio', () {
    testWidgets('cotizable: «Pedir cotización» principal y WhatsApp '
        'se mantiene; lleva al formulario', (tester) async {
      final c = await abrir(
        tester,
        Rutas.servicioCatalogo('srv-pinata-numeros'),
      );

      expect(find.text(FichaServicioPage.textoCotizar), findsOneWidget);
      expect(find.text(BotonWhatsApp.etiqueta), findsOneWidget);
      expect(find.text(FichaServicioPage.textoSoloWhatsApp), findsNothing);
      final boton = tester.widget<CfButton>(
        find.byKey(FichaServicioPage.claveCotizar),
      );
      expect(boton.variant, CfButtonVariant.primary);

      await tocar(tester, find.byKey(FichaServicioPage.claveCotizar));
      expect(rutaActual(c), Rutas.cotizarServicio('srv-pinata-numeros'));
      expect(find.byType(FormularioCotizacion), findsOneWidget);
    });

    testWidgets('no cotizable: «Se cotiza por WhatsApp» sin botón de '
        'cotizar', (tester) async {
      await abrir(tester, Rutas.servicioCatalogo('srv-mural-2'));

      expect(find.text(FichaServicioPage.textoSoloWhatsApp), findsOneWidget);
      expect(find.byKey(FichaServicioPage.claveCotizar), findsNothing);
      expect(find.text(BotonWhatsApp.etiqueta), findsOneWidget);
    });

    testWidgets('cotizable con lista vacía (API nueva) → WhatsApp', (
      tester,
    ) async {
      await abrir(tester, Rutas.servicioCatalogo('srv-sin-materiales'));

      expect(find.text(FichaServicioPage.textoSoloWhatsApp), findsOneWidget);
      expect(find.byKey(FichaServicioPage.claveCotizar), findsNothing);
    });

    testWidgets('API anterior sin la lista: manda «cotizable»', (tester) async {
      await abrir(tester, Rutas.servicioCatalogo('srv-antiguo'));

      expect(find.byKey(FichaServicioPage.claveCotizar), findsOneWidget);
    });
  });

  group('pantalla «Pedir cotización»', () {
    testWidgets('servicio no cotizable abierto por URL → WhatsApp', (
      tester,
    ) async {
      await abrirFormulario(tester, id: 'srv-mural-2');

      expect(find.text(PedirCotizacionPage.textoWhatsApp), findsOneWidget);
      expect(find.text(BotonWhatsApp.etiqueta), findsOneWidget);
      expect(find.byType(FormularioCotizacion), findsNothing);
    });

    testWidgets('servicio inexistente → no disponible', (tester) async {
      final c = await abrirFormulario(tester, id: 'no-existe');

      expect(find.text(FichaServicioPage.textoNoDisponible), findsOneWidget);
      await tocar(tester, find.text('Volver al catálogo'));
      expect(rutaActual(c), Rutas.catalogo);
    });

    testWidgets('error de red al cargar el servicio → Reintentar', (
      tester,
    ) async {
      catalogo.ficha = (_) async => throw errorApi(500, 'ERROR', 'Falló.');
      await abrirFormulario(tester);

      expect(find.text('No pudimos cargar el servicio'), findsOneWidget);
      catalogo.ficha = fichaLocal(fichasDePrueba);
      await tocar(tester, find.text('Reintentar'));
      expect(find.byType(FormularioCotizacion), findsOneWidget);
    });

    testWidgets('formulario: complejidad con explicación, cantidad, medidas '
        'con su nota, materiales todos marcados y detalles', (tester) async {
      await abrirFormulario(tester);

      for (final c in Complejidad.values) {
        expect(find.text(c.etiqueta), findsOneWidget);
        expect(find.text(c.explicacion), findsOneWidget);
      }
      expect(find.text(PedirCotizacionPage.notaMedidas), findsOneWidget);
      for (final m in fichaCotizable.materialesCotizables!) {
        expect(tester.widget<CfCheckbox>(casilla(m.nombre)).value, isTrue);
      }
      expect(find.text('Detalles del diseño'), findsOneWidget);
      expect(find.text(PedirCotizacionPage.textoSinSesion), findsOneWidget);
    });

    testWidgets('validaciones sin llamar a la API', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(find.byKey(PedirCotizacionPage.claveCantidad), '');
      await calcular(tester);
      expect(find.text(ValidacionesCotizacion.obligatorio), findsOneWidget);

      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveCantidad),
        '101',
      );
      await tester.enterText(find.byKey(PedirCotizacionPage.claveAncho), '1,5');
      await tester.enterText(find.byKey(PedirCotizacionPage.claveAlto), '0');
      for (final m in fichaCotizable.materialesCotizables!) {
        await tocar(tester, casilla(m.nombre));
      }
      await calcular(tester);

      expect(find.text(ValidacionesCotizacion.mensajeCantidad), findsOneWidget);
      expect(find.textContaining('Usa el punto'), findsOneWidget);
      expect(find.text('La medida debe ser mayor que 0.'), findsOneWidget);
      expect(
        find.text(ValidacionesCotizacion.mensajeMateriales),
        findsOneWidget,
      );
      expect(cotizaciones.calculos, isEmpty);
    });

    testWidgets('calcular: estimado del servidor con la nota RN-01, sin '
        'desglose; envía los materiales elegidos', (tester) async {
      await abrirFormulario(tester);

      await calcular(tester);

      expect(find.text(_estimado), findsOneWidget);
      expect(find.text(PedirCotizacionPage.notaEstimado), findsOneWidget);
      expect(find.text('Estimada'), findsOneWidget);
      final datos = cotizaciones.calculos.single;
      expect(datos.servicioId, 'srv-pinata-numeros');
      expect(datos.complejidad, Complejidad.baja);
      expect(datos.cantidad, 1);
      expect(datos.materialIds, ['mat-fomix', 'mat-crepe', 'mat-silicona']);
      expect(datos.aJson(conDetalles: false).containsKey('anchoCm'), isFalse);

      // Cambiar un dato oculta el estimado anterior.
      await tocar(tester, find.text('Alta'));
      expect(find.text(_estimado), findsNothing);

      await tocar(tester, casilla('Fomix'));
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveAncho),
        '120.5',
      );
      await calcular(tester);
      final segundo = cotizaciones.calculos.last;
      expect(segundo.complejidad, Complejidad.alta);
      expect(segundo.materialIds, ['mat-crepe', 'mat-silicona']);
      expect(segundo.anchoCm, '120.5');
    });

    testWidgets('API anterior: no envía materialIds', (tester) async {
      await abrirFormulario(tester, id: 'srv-antiguo');

      expect(
        find.text('Se usarán los materiales habituales del servicio.'),
        findsOneWidget,
      );
      await calcular(tester);
      expect(cotizaciones.calculos.single.materialIds, isNull);
      expect(find.text(_estimado), findsOneWidget);
    });

    testWidgets('422: se cotiza por WhatsApp con su botón', (tester) async {
      cotizaciones.alCalcular = (_) async => throw errorApi(
        422,
        'NO_COTIZABLE',
        'Este servicio se cotiza por WhatsApp.',
      );
      await abrirFormulario(tester);

      await calcular(tester);

      expect(
        find.text('Este servicio se cotiza por WhatsApp.'),
        findsOneWidget,
      );
      expect(find.text(BotonWhatsApp.etiqueta), findsOneWidget);
      expect(find.text(_estimado), findsNothing);
    });

    testWidgets('429: pide esperar un minuto', (tester) async {
      cotizaciones.alCalcular = (_) async =>
          throw errorApi(429, 'DEMASIADOS_INTENTOS', 'Demasiadas solicitudes.');
      await abrirFormulario(tester);

      await calcular(tester);

      expect(find.text(PedirCotizacionPage.textoLimite), findsOneWidget);
    });

    testWidgets('400 del servidor: errores en sus campos', (tester) async {
      cotizaciones.alCalcular = (_) async =>
          throw errorApi(400, 'VALIDACION', 'Datos no válidos.', [
            {'campo': 'materialIds.0', 'mensaje': 'Material no permitido'},
            {'campo': 'cantidad', 'mensaje': 'Cantidad rechazada'},
          ]);
      await abrirFormulario(tester);

      await calcular(tester);

      expect(find.text('Material no permitido'), findsOneWidget);
      expect(find.text('Cantidad rechazada'), findsOneWidget);
      expect(find.text('Revisa los datos'), findsOneWidget);
    });

    testWidgets('sin conexión: mensaje claro', (tester) async {
      cotizaciones.alCalcular = (_) async => throw const ApiException(
        tipo: TipoErrorApi.sinConexion,
        codigo: 'SIN_CONEXION',
        mensaje: 'No se pudo conectar con el servidor.',
      );
      await abrirFormulario(tester);

      await calcular(tester);

      expect(find.text('Sin conexión'), findsOneWidget);
      expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);
    });

    testWidgets('enviar sin sesión: va a iniciar sesión y vuelve con los '
        'datos', (tester) async {
      final c = await abrirFormulario(tester);

      await tocar(tester, find.text('Media'));
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveCantidad),
        '3',
      );
      await tester.enterText(find.byKey(PedirCotizacionPage.claveAlto), '40');
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Números dorados con mi nombre',
      );
      await tocar(tester, casilla('Silicona'));
      await elegirFecha(tester, '20');
      solicitudesSelector.siguientes = [imagenPrueba('mural.jpg')];
      await tocar(tester, find.byKey(CampoImagenesReferencia.claveGaleria));
      await enviar(tester);

      final destino = Rutas.cotizarServicio('srv-pinata-numeros');
      expect(rutaActual(c), Rutas.accesoDesde(destino));
      expect(solicitudes.creadas, isEmpty);

      await c
          .read(sesionControllerProvider.notifier)
          .iniciarSesion(email: 'ana@app.creafacil.test', password: 'x');
      await tester.pumpAndSettle();

      expect(rutaActual(c), destino);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('Números dorados con mi nombre'), findsOneWidget);
      expect(tester.widget<CfCheckbox>(casilla('Silicona')).value, isFalse);
      expect(tester.widget<CfCheckbox>(casilla('Fomix')).value, isTrue);
      expect(find.text(PedirCotizacionPage.textoSinSesion), findsNothing);
      // También se conservan la fecha y la imagen.
      expect(find.text('20/11/2026'), findsOneWidget);
      expect(
        find.text('1 de 5. ${ValidacionesSolicitud.avisoImagenes}'),
        findsOneWidget,
      );

      await enviar(tester);
      final solicitud = solicitudes.creadas.single;
      final datos = solicitud.cotizacion!;
      expect(datos.complejidad, Complejidad.media);
      expect(datos.cantidad, 3);
      expect(datos.altoCm, '40');
      expect(datos.materialIds, ['mat-fomix', 'mat-crepe']);
      expect(solicitud.fechaApi, '2026-11-20');
      expect(solicitud.imagenes.single.nombre, 'mural.jpg');
      expect(find.text(PedirCotizacionPage.textoExito), findsOneWidget);
    });

    testWidgets('enviar con sesión: detalles obligatorios (10–2000) y 201 '
        'con estado «Pendiente»', (tester) async {
      final c = await abrirFormulario(tester, conSesion: true);

      await enviar(tester);
      expect(find.text(ValidacionesCotizacion.obligatorio), findsOneWidget);
      expect(find.text(ValidacionesSolicitud.mensajeFecha), findsOneWidget);

      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Corto',
      );
      await enviar(tester);
      expect(
        find.text(ValidacionesCotizacion.mensajeDetallesMinimo),
        findsOneWidget,
      );
      expect(solicitudes.creadas, isEmpty);

      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Piñata del número 5 en tonos rosados',
      );
      await elegirFecha(tester, '20');
      await enviar(tester);

      final datos = solicitudes.creadas.single;
      expect(datos.descripcion, 'Piñata del número 5 en tonos rosados');
      expect(datos.imagenes, isEmpty);
      final campos = {for (final e in datos.campos()) e.key: e.value};
      expect(campos['descripcion'], 'Piñata del número 5 en tonos rosados');
      expect(campos['fechaDeseada'], '2026-11-20');
      expect(campos['complejidad'], 'BAJA');
      expect(cotizaciones.creadas, isEmpty);
      expect(find.byKey(ExitoSolicitud.clave), findsOneWidget);
      expect(find.text(PedirCotizacionPage.textoExito), findsOneWidget);
      expect(find.text('En revisión'), findsOneWidget);
      expect(find.text(_estimado), findsOneWidget);
      expect(find.text(PedirCotizacionPage.notaEstimado), findsOneWidget);
      expect(c.read(borradoresCotizacionProvider), isEmpty);

      await tocar(tester, find.text('Volver al servicio'));
      expect(rutaActual(c), Rutas.servicioCatalogo('srv-pinata-numeros'));
    });

    testWidgets('calcular sin sesión no exige los detalles', (tester) async {
      await abrirFormulario(tester);
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Corto',
      );

      await calcular(tester);

      expect(find.text(_estimado), findsOneWidget);
      expect(
        cotizaciones.calculos.single
            .aJson(conDetalles: false)
            .containsKey('detallesDiseno'),
        isFalse,
      );
    });

    testWidgets('error del servidor al enviar se muestra en el campo', (
      tester,
    ) async {
      solicitudes.errorAlCrear = errorApi(
        400,
        'VALIDACION',
        'Datos no válidos.',
        [
          {'campo': 'descripcion', 'mensaje': 'Detalle rechazado'},
          {'campo': 'fechaDeseada', 'mensaje': 'Fecha rechazada'},
          {'campo': 'imagenes.0', 'mensaje': 'La imagen 1 no es válida'},
        ],
      );
      final c = await abrirFormulario(tester, conSesion: true);
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Un diseño muy bonito',
      );
      await elegirFecha(tester, '20');

      await enviar(tester);

      expect(find.text('Detalle rechazado'), findsOneWidget);
      expect(find.text('Fecha rechazada'), findsOneWidget);
      expect(find.text('La imagen 1 no es válida'), findsOneWidget);
      expect(find.text(PedirCotizacionPage.textoExito), findsNothing);
      // El borrador se conserva por si hay que volver a entrar.
      expect(
        c.read(borradoresCotizacionProvider),
        contains('srv-pinata-numeros'),
      );
    });

    for (final ancho in [375.0, 1280.0]) {
      testWidgets('diseño adaptable a $ancho px', (tester) async {
        await abrirFormulario(tester, ancho: ancho);
        await calcular(tester);

        expect(tester.takeException(), isNull);
        final calcularY = tester
            .getTopLeft(find.byKey(PedirCotizacionPage.claveCalcular))
            .dy;
        final enviarY = tester
            .getTopLeft(find.byKey(PedirCotizacionPage.claveEnviar))
            .dy;
        // En móvil los botones van apilados; en web, en una fila.
        if (ancho < 600) {
          expect(enviarY, greaterThan(calcularY));
        } else {
          expect(enviarY, calcularY);
        }
        expect(find.text(_estimado), findsOneWidget);
      });
    }
  });
}
