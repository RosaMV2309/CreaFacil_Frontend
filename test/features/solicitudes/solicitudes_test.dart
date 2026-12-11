import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/autenticacion/presentation/autenticacion_providers.dart';
import 'package:creafacil_app/features/catalogo/presentation/ficha_servicio_page.dart';
import 'package:creafacil_app/features/contacto/presentation/boton_whatsapp.dart';
import 'package:creafacil_app/features/cotizacion/presentation/mi_cotizacion_detalle_page.dart';
import 'package:creafacil_app/features/cotizacion/presentation/pedir_cotizacion_page.dart';
import 'package:creafacil_app/features/inicio/presentation/inicio_page.dart';
import 'package:creafacil_app/features/pedidos/presentation/mis_pedidos_page.dart';
import 'package:creafacil_app/features/solicitudes/data/selector_imagenes.dart';
import 'package:creafacil_app/features/solicitudes/domain/solicitud.dart';
import 'package:creafacil_app/features/solicitudes/presentation/enviar_solicitud_page.dart';
import 'package:creafacil_app/features/solicitudes/presentation/mi_solicitud_detalle_page.dart';
import 'package:creafacil_app/features/solicitudes/presentation/mis_solicitudes_page.dart';
import 'package:creafacil_app/features/solicitudes/presentation/widgets/campos_solicitud.dart';
import 'package:creafacil_app/features/solicitudes/presentation/widgets/exito_solicitud.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/catalogo_falso.dart';
import '../../helpers/cotizacion_falsa.dart';
import '../../helpers/envolver.dart';
import '../../helpers/mis_cotizaciones_falso.dart';
import '../../helpers/pedidos_falso.dart';
import '../../helpers/sesion_falsa.dart';
import '../../helpers/solicitudes_falso.dart';

void main() {
  late RepositorioCatalogoFalso catalogo;
  late RepositorioSolicitudesFalso solicitudes;
  late SelectorImagenesFalso selector;
  late RepositorioMisCotizacionesFalso cotizaciones;

  setUp(() {
    catalogo = RepositorioCatalogoFalso();
    solicitudes = RepositorioSolicitudesFalso();
    selector = SelectorImagenesFalso();
    cotizaciones = RepositorioMisCotizacionesFalso();
  });

  Future<ProviderContainer> abrir(
    WidgetTester tester,
    String ruta, {
    bool conSesion = true,
    double ancho = 1280,
  }) {
    fijarVentana(tester, ancho, 2400);
    return montarApp(
      tester,
      ruta: ruta,
      almacen: AlmacenSesionMemoria(conSesion ? sesionPrueba() : null),
      extra: [
        ...catalogoSimulado(catalogo),
        ...cotizacionSimulada(RepositorioCotizacionFalso()),
        ...solicitudesSimuladas(solicitudes, selector),
        ...misCotizacionesSimuladas(cotizaciones),
        ...pedidosSimulados(RepositorioPedidosFalso([pedidoPrueba()])),
        whatsappNumeroProvider.overrideWithValue('593991234567'),
      ],
    );
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> galeria(WidgetTester tester, List<ImagenReferencia> imagenes) {
    selector.siguientes = imagenes;
    return tocar(tester, find.byKey(CampoImagenesReferencia.claveGaleria));
  }

  Finder miniaturas() =>
      find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage);

  group('servicio no cotizable: «Enviar solicitud» [RF-10]', () {
    testWidgets('la ficha ofrece WhatsApp y «Enviar solicitud»; sin sesión '
        'pide iniciarla y vuelve al formulario', (tester) async {
      final c = await abrir(
        tester,
        Rutas.servicioCatalogo('srv-mural-2'),
        conSesion: false,
      );

      expect(find.text(BotonWhatsApp.etiqueta), findsOneWidget);
      await tocar(tester, find.byKey(FichaServicioPage.claveEnviarSolicitud));
      final destino = Rutas.solicitarServicio('srv-mural-2');
      expect(rutaActual(c), Rutas.accesoDesde(destino));

      await c
          .read(sesionControllerProvider.notifier)
          .iniciarSesion(email: 'ana@app.creafacil.test', password: 'x');
      await tester.pumpAndSettle();
      expect(rutaActual(c), destino);
      expect(find.byType(FormularioSolicitud), findsOneWidget);
      expect(find.text(EnviarSolicitudPage.avisoPrecio), findsOneWidget);
    });

    testWidgets('«Pedir cotización» abierta por URL también lo ofrece', (
      tester,
    ) async {
      final c = await abrir(tester, Rutas.cotizarServicio('srv-mural-2'));

      await tocar(tester, find.byKey(PedirCotizacionPage.claveEnviarSolicitud));
      expect(rutaActual(c), Rutas.solicitarServicio('srv-mural-2'));
    });

    testWidgets('valida descripción y fecha; envía sin datos de cotización', (
      tester,
    ) async {
      final c = await abrir(tester, Rutas.solicitarServicio('srv-mural-2'));

      await tocar(tester, find.byKey(FormularioSolicitud.claveEnviar));
      expect(find.text(ValidacionesSolicitud.mensajeFecha), findsOneWidget);
      expect(solicitudes.creadas, isEmpty);

      await tester.enterText(
        find.byKey(FormularioSolicitud.claveDescripcion),
        'Mural de la selva para el cuarto',
      );
      await elegirFecha(tester, '18');
      await galeria(tester, [imagenPrueba('selva.jpg')]);
      await tocar(tester, find.byKey(FormularioSolicitud.claveEnviar));

      final datos = solicitudes.creadas.single;
      expect(datos.cotizacion, isNull);
      expect(datos.fechaApi, '2026-11-18');
      expect(datos.imagenes.single.nombre, 'selva.jpg');
      expect(datos.campos().map((e) => e.key), [
        'servicioId',
        'descripcion',
        'fechaDeseada',
      ]);
      expect(find.text(ExitoSolicitud.texto), findsOneWidget);

      await tocar(tester, find.byKey(ExitoSolicitud.claveVerMisSolicitudes));
      expect(rutaActual(c), Rutas.misSolicitudes);
    });

    testWidgets('servicio inexistente o error al cargarlo', (tester) async {
      final c = await abrir(tester, Rutas.solicitarServicio('no-existe'));
      expect(find.text(FichaServicioPage.textoNoDisponible), findsOneWidget);
      await tocar(tester, find.text('Volver al catálogo'));
      expect(rutaActual(c), Rutas.catalogo);

      catalogo.ficha = (_) async => throw errorApi(500, 'ERROR', 'Falló.');
      c
          .read(appRouterProviderParaPrueba)
          .go(Rutas.solicitarServicio('srv-mural-2'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar el servicio'), findsOneWidget);
      catalogo.ficha = fichaLocal(fichasDePrueba);
      await tocar(tester, find.text('Reintentar'));
      expect(find.byType(FormularioSolicitud), findsOneWidget);
    });

    for (final (estado, codigo, campo) in [
      (400, 'VALIDACION', 'imagenes.1'),
      (413, 'ARCHIVO_DEMASIADO_GRANDE', null),
    ]) {
      testWidgets('$estado del servidor: el error se ve en las imágenes', (
        tester,
      ) async {
        solicitudes.errorAlCrear = errorApi(
          estado,
          codigo,
          'Imagen rechazada',
          [
            if (campo != null) {'campo': campo, 'mensaje': 'Imagen 2 inválida'},
          ],
        );
        await abrir(tester, Rutas.solicitarServicio('srv-mural-2'));
        await tester.enterText(
          find.byKey(FormularioSolicitud.claveDescripcion),
          'Mural de la selva para el cuarto',
        );
        await elegirFecha(tester, '18');
        await tocar(tester, find.byKey(FormularioSolicitud.claveEnviar));

        expect(
          find.text(campo == null ? 'Imagen rechazada' : 'Imagen 2 inválida'),
          findsWidgets,
        );
        expect(find.text(ExitoSolicitud.texto), findsNothing);
      });
    }
  });

  group('fecha deseada e imágenes [RF-10]', () {
    testWidgets('el calendario empieza mañana y acaba en dos años', (
      tester,
    ) async {
      await abrir(tester, Rutas.solicitarServicio('srv-mural-2'));

      await tocar(tester, find.byKey(CampoFechaDeseada.claveBoton));
      final dialogo = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialogo.firstDate, DateTime(2026, 11, 15));
      expect(dialogo.lastDate, DateTime(2026, 11, 14 + 730));
      // Cancelar no cambia nada.
      await tocar(
        tester,
        find
            .descendant(
              of: find.byType(DatePickerDialog),
              matching: find.byType(TextButton),
            )
            .first,
      );
      expect(find.text('Sin elegir'), findsOneWidget);

      await elegirFecha(tester, '30');
      expect(find.text('30/11/2026'), findsOneWidget);
      expect(find.text('Cambiar fecha'), findsOneWidget);
    });

    testWidgets('añadir, quitar, límite de 5 y tamaño máximo', (tester) async {
      await abrir(tester, Rutas.solicitarServicio('srv-mural-2'));
      expect(
        find.text('0 de 5. ${ValidacionesSolicitud.avisoImagenes}'),
        findsOneWidget,
      );

      await galeria(tester, [
        imagenPrueba('a.jpg'),
        imagenPrueba('b.jpg'),
        imagenPrueba(
          'enorme.jpg',
          tamano: ValidacionesSolicitud.maximoBytes + 1,
        ),
      ]);
      expect(miniaturas(), findsNWidgets(2));
      expect(
        find.text(ValidacionesSolicitud.mensajeTamano('enorme.jpg')),
        findsOneWidget,
      );
      expect(selector.pedidos.last, (OrigenImagen.galeria, 5));

      selector.siguientes = [imagenPrueba('foto.jpg')];
      await tocar(tester, find.byKey(CampoImagenesReferencia.claveCamara));
      expect(selector.pedidos.last, (OrigenImagen.camara, 3));
      expect(miniaturas(), findsNWidgets(3));

      // El selector devuelve más de las que caben: se toman 2 y se avisa.
      await galeria(tester, [
        for (var i = 0; i < 4; i++) imagenPrueba('x$i.jpg'),
      ]);
      expect(miniaturas(), findsNWidgets(5));
      expect(find.text(ValidacionesSolicitud.mensajeLimite), findsOneWidget);
      final botonGaleria = tester.widget<CfButton>(
        find.byKey(CampoImagenesReferencia.claveGaleria),
      );
      expect(botonGaleria.onPressed, isNull);

      await tocar(tester, find.byKey(CampoImagenesReferencia.claveQuitar(0)));
      expect(miniaturas(), findsNWidgets(4));
      expect(
        find.text('4 de 5. ${ValidacionesSolicitud.avisoImagenes}'),
        findsOneWidget,
      );

      selector.fallar = true;
      await galeria(tester, const []);
      expect(
        find.text('No se pudo abrir la galería o la cámara.'),
        findsOneWidget,
      );
    });

    testWidgets('servicio cotizable: 422 NO_COTIZABLE al enviar', (
      tester,
    ) async {
      solicitudes.errorAlCrear = errorApi(
        422,
        'NO_COTIZABLE',
        'Este servicio se cotiza por WhatsApp.',
      );
      await abrir(tester, Rutas.cotizarServicio('srv-pinata-numeros'));
      await tester.enterText(
        find.byKey(PedirCotizacionPage.claveDetalles),
        'Piñata del número 5',
      );
      await elegirFecha(tester, '20');
      await tocar(tester, find.text(PedirCotizacionPage.textoEnviar));

      expect(
        find.text('Este servicio se cotiza por WhatsApp.'),
        findsOneWidget,
      );
      expect(find.text(BotonWhatsApp.etiqueta), findsWidgets);
    });
  });

  group('«Mis solicitudes» [RF-14][RN-05]', () {
    testWidgets('sin sesión pide iniciarla y vuelve', (tester) async {
      final c = await abrir(tester, Rutas.misSolicitudes, conSesion: false);
      expect(rutaActual(c), Rutas.accesoDesde(Rutas.misSolicitudes));

      await c
          .read(sesionControllerProvider.notifier)
          .iniciarSesion(email: 'ana@app.creafacil.test', password: 'x');
      await tester.pumpAndSettle();
      expect(rutaActual(c), Rutas.misSolicitudes);
      expect(find.text(MisSolicitudesPage.textoVacio), findsOneWidget);
    });

    testWidgets('lista: servicio, fecha deseada, estado y valor', (
      tester,
    ) async {
      solicitudes.solicitudes.addAll([
        solicitudPrueba(
          id: 's1',
          estado: EstadoCotizacion.enviada,
          cotizacion: cotizacionCliente(estado: EstadoCotizacion.enviada),
        ),
        solicitudPrueba(
          id: 's2',
          servicio: 'Mural infantil',
          pedido: const ResumenPedido(
            id: 'ped-1',
            estado: EstadoPedido.enProceso,
          ),
        ),
      ]);
      final c = await abrir(tester, Rutas.misSolicitudes);

      expect(find.text('Mural infantil'), findsOneWidget);
      expect(find.text('Para el 20/12/2026'), findsNWidgets(2));
      expect(find.text(r'Estimado: $ 49,60'), findsOneWidget);
      expect(find.text(MisSolicitudesPage.textoSinPrecio), findsOneWidget);
      expect(find.text('Lista para responder'), findsOneWidget);
      expect(find.text('Pedido: En proceso'), findsOneWidget);
      expect(find.text('Mostrando 2 de 2'), findsOneWidget);

      await tocar(tester, find.byKey(MisSolicitudesPage.claveTarjeta('s2')));
      expect(rutaActual(c), Rutas.miSolicitud('s2'));
    });

    testWidgets('error, reintentar y paginación con «Cargar más»', (
      tester,
    ) async {
      solicitudes.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      await abrir(tester, Rutas.misSolicitudes);
      expect(find.text('No pudimos cargar tus solicitudes'), findsOneWidget);

      solicitudes
        ..error = null
        ..paginaConError = 2
        ..solicitudes.addAll([
          for (var i = 0; i < 12; i++) solicitudPrueba(id: 's$i'),
        ]);
      await tocar(tester, find.text('Reintentar'));
      expect(find.byKey(MisSolicitudesPage.claveCargarMas), findsOneWidget);

      await tocar(tester, find.byKey(MisSolicitudesPage.claveCargarMas));
      expect(find.text('No pudimos cargar más solicitudes'), findsOneWidget);

      solicitudes.paginaConError = null;
      await tocar(tester, find.byKey(MisSolicitudesPage.claveCargarMas));
      expect(find.text('Mostrando 12 de 12'), findsOneWidget);

      int primeras() =>
          solicitudes.llamadas.where((l) => l == 'listar:1').length;
      final antes = primeras();
      await tocar(tester, find.byKey(MisSolicitudesPage.claveRecargar));
      expect(primeras(), antes + 1);
    });

    testWidgets('lista vacía lleva al catálogo', (tester) async {
      final c = await abrir(tester, Rutas.misSolicitudes);
      await tocar(tester, find.text('Ir al catálogo'));
      expect(rutaActual(c), Rutas.catalogo);
    });
  });

  group('detalle de la solicitud', () {
    testWidgets('sin cotización: aviso de que la administradora responderá', (
      tester,
    ) async {
      solicitudes.solicitudes.add(solicitudPrueba());
      await abrir(tester, Rutas.miSolicitud('sol-1'));

      expect(find.text('Piñata del número 5 en tonos rosados'), findsOneWidget);
      expect(find.text('20/12/2026'), findsOneWidget);
      expect(
        find.text(MiSolicitudDetallePage.textoSinCotizacion),
        findsOneWidget,
      );
      expect(find.byKey(MiSolicitudDetallePage.claveVerPedido), findsNothing);
    });

    testWidgets('imágenes: si un enlace falla (caducado) recarga el detalle '
        'una vez y luego permite reintentar', (tester) async {
      solicitudes.solicitudes.add(
        solicitudPrueba(
          imagenes: [
            ImagenSolicitud(
              id: 'i1',
              orden: 0,
              url: 'http://localhost:3000/api/v1/archivos/solicitudes/i1',
              caducaEn: DateTime(2026, 12, 10),
            ),
            const ImagenSolicitud(id: 'i2', orden: 1),
          ],
        ),
      );
      await abrir(tester, Rutas.miSolicitud('sol-1'));
      // En las pruebas no hay red: la imagen falla.
      await tester.pumpAndSettle();

      expect(
        find.byKey(MiSolicitudDetallePage.claveImagen('i1')),
        findsOneWidget,
      );
      expect(
        find.text(MiSolicitudDetallePage.textoImagenNoDisponible),
        findsNWidgets(2),
      );
      expect(solicitudes.llamadas.where((l) => l == 'obtener:sol-1').length, 2);

      await tocar(
        tester,
        find.byKey(MiSolicitudDetallePage.claveRecargarImagenes),
      );
      await tester.pumpAndSettle();
      expect(
        solicitudes.llamadas.where((l) => l == 'obtener:sol-1').length,
        greaterThanOrEqualTo(3),
      );
    });

    testWidgets('cotización enviada: notas RN-01, aceptar y recarga', (
      tester,
    ) async {
      final cot = cotizacionCliente(
        id: 'cot-9',
        estado: EstadoCotizacion.enviada,
        observaciones: 'Incluye el palo',
      );
      cotizaciones.cotizaciones.add(cot);
      solicitudes.solicitudes.add(
        solicitudPrueba(estado: EstadoCotizacion.enviada, cotizacion: cot),
      );
      await abrir(tester, Rutas.miSolicitud('sol-1'));

      expect(find.text('Cotización'), findsOneWidget);
      expect(find.text(MiCotizacionDetallePage.notaEstimada), findsOneWidget);
      expect(find.text('Incluye el palo'), findsOneWidget);

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveAceptar));
      await tocar(tester, find.text('Aceptar').last);

      expect(cotizaciones.llamadas, contains('aceptar:cot-9'));
      expect(find.text(MiCotizacionDetallePage.textoAceptada), findsOneWidget);
      expect(solicitudes.llamadas.where((l) => l == 'obtener:sol-1').length, 2);
    });

    testWidgets('rechazar con 409 muestra el aviso; cancelar no hace nada', (
      tester,
    ) async {
      final cot = cotizacionCliente(
        id: 'cot-9',
        estado: EstadoCotizacion.enviada,
      );
      cotizaciones
        ..cotizaciones.add(cot)
        ..estadoAntesDeResponder = EstadoCotizacion.aceptada;
      solicitudes.solicitudes.add(
        solicitudPrueba(estado: EstadoCotizacion.enviada, cotizacion: cot),
      );
      await abrir(tester, Rutas.miSolicitud('sol-1'), ancho: 375);

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveRechazar));
      await tocar(tester, find.text('Cancelar'));
      expect(cotizaciones.llamadas, isEmpty);

      await tocar(tester, find.byKey(MiCotizacionDetallePage.claveRechazar));
      await tocar(tester, find.text('Rechazar').last);
      expect(find.text('La cotización cambió de estado'), findsOneWidget);
      await tocar(tester, find.byTooltip('Cerrar'));
      expect(find.text('La cotización cambió de estado'), findsNothing);
    });

    testWidgets('con pedido: «Ver pedido» abre su detalle', (tester) async {
      solicitudes.solicitudes.add(
        solicitudPrueba(
          estado: EstadoCotizacion.aceptada,
          cotizacion: cotizacionCliente(estado: EstadoCotizacion.aceptada),
          pedido: const ResumenPedido(
            id: 'ped-1',
            estado: EstadoPedido.pendiente,
          ),
        ),
      );
      final c = await abrir(tester, Rutas.miSolicitud('sol-1'));

      expect(find.byKey(MiCotizacionDetallePage.claveAceptar), findsNothing);
      await tocar(tester, find.byKey(MiSolicitudDetallePage.claveVerPedido));
      expect(rutaActual(c), Rutas.miPedido('ped-1'));
    });

    testWidgets('ajena (404) y error de red', (tester) async {
      final c = await abrir(tester, Rutas.miSolicitud('ajena'));
      expect(
        find.text(MiSolicitudDetallePage.textoNoEncontrada),
        findsOneWidget,
      );
      await tocar(tester, find.text('Volver a mis solicitudes'));
      expect(rutaActual(c), Rutas.misSolicitudes);

      solicitudes.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      c.read(appRouterProviderParaPrueba).go(Rutas.miSolicitud('sol-1'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar la solicitud'), findsOneWidget);
    });
  });

  group('inicio y diseño adaptable [RNF-05]', () {
    testWidgets('accesos del inicio llevan a cada lista', (tester) async {
      final c = await abrir(tester, Rutas.inicio);

      await tocar(tester, find.byKey(InicioPage.claveMisSolicitudes));
      expect(rutaActual(c), Rutas.misSolicitudes);
      c.read(appRouterProviderParaPrueba).go(Rutas.inicio);
      await tester.pumpAndSettle();
      await tocar(tester, find.byKey(InicioPage.claveMisPedidos));
      expect(rutaActual(c), Rutas.misPedidos);
      expect(find.text(MisPedidosPage.titulo), findsOneWidget);
    });

    for (final ancho in [375.0, 1280.0]) {
      testWidgets('formulario y detalle sin desbordes a $ancho px', (
        tester,
      ) async {
        solicitudes.solicitudes.add(
          solicitudPrueba(
            estado: EstadoCotizacion.enviada,
            cotizacion: cotizacionCliente(estado: EstadoCotizacion.enviada),
          ),
        );
        final c = await abrir(
          tester,
          Rutas.solicitarServicio('srv-mural-2'),
          ancho: ancho,
        );
        await galeria(tester, [imagenPrueba('a.jpg'), imagenPrueba('b.jpg')]);
        expect(tester.takeException(), isNull);

        c.read(appRouterProviderParaPrueba).go(Rutas.miSolicitud('sol-1'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final aceptar = tester.getTopLeft(
          find.byKey(MiCotizacionDetallePage.claveAceptar),
        );
        final rechazar = tester.getTopLeft(
          find.byKey(MiCotizacionDetallePage.claveRechazar),
        );
        if (ancho < 600) {
          expect(rechazar.dy, greaterThan(aceptar.dy));
        } else {
          expect(rechazar.dy, aceptar.dy);
        }
      });
    }
  });
}
