import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/router/rutas.dart';
import 'package:creafacil_app/features/autenticacion/presentation/autenticacion_providers.dart';
import 'package:creafacil_app/features/pedidos/domain/pedido.dart';
import 'package:creafacil_app/features/pedidos/presentation/mi_pedido_detalle_page.dart';
import 'package:creafacil_app/features/pedidos/presentation/mis_pedidos_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/envolver.dart';
import '../../helpers/pedidos_falso.dart';
import '../../helpers/sesion_falsa.dart';
import '../../helpers/solicitudes_falso.dart';

void main() {
  late RepositorioPedidosFalso repo;

  setUp(() => repo = RepositorioPedidosFalso());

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
        ...pedidosSimulados(repo),
        ...solicitudesSimuladas(
          RepositorioSolicitudesFalso([solicitudPrueba()]),
        ),
      ],
    );
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('lista «Mis pedidos» [RF-14]', () {
    testWidgets('sin sesión pide iniciarla y vuelve', (tester) async {
      final c = await abrir(tester, Rutas.misPedidos, conSesion: false);
      expect(rutaActual(c), Rutas.accesoDesde(Rutas.misPedidos));

      await c
          .read(sesionControllerProvider.notifier)
          .iniciarSesion(email: 'ana@app.creafacil.test', password: 'x');
      await tester.pumpAndSettle();
      expect(rutaActual(c), Rutas.misPedidos);
      expect(find.text(MisPedidosPage.textoVacio), findsOneWidget);
    });

    testWidgets('servicio, precio acordado, entrega prevista y estado con '
        'CfTag', (tester) async {
      repo.pedidos.addAll([
        pedidoPrueba(),
        pedidoPrueba(
          id: 'ped-2',
          estado: EstadoPedido.entregado,
          servicio: 'Mural infantil',
          precioCentavos: 12000,
        ),
      ]);
      final c = await abrir(tester, Rutas.misPedidos);

      expect(find.text('Mural infantil'), findsOneWidget);
      expect(find.text(r'Precio acordado: $ 49,60'), findsOneWidget);
      expect(find.text(r'Precio acordado: $ 120,00'), findsOneWidget);
      expect(find.text('Entrega prevista: 18/12/2026'), findsNWidgets(2));
      final etiqueta = tester.widget<CfTag>(
        find.descendant(
          of: find.byKey(MisPedidosPage.claveTarjeta('ped-2')),
          matching: find.byType(CfTag),
        ),
      );
      expect(etiqueta.severity, CfTagSeverity.success);
      expect(find.text('Mostrando 2 de 2'), findsOneWidget);

      await tocar(tester, find.byKey(MisPedidosPage.claveTarjeta('ped-2')));
      expect(rutaActual(c), Rutas.miPedido('ped-2'));
    });

    testWidgets('filtro por estado en el servidor y vacío del filtro', (
      tester,
    ) async {
      repo.pedidos.addAll([
        pedidoPrueba(),
        pedidoPrueba(id: 'ped-2', estado: EstadoPedido.listo),
      ]);
      await abrir(tester, Rutas.misPedidos);

      await tocar(
        tester,
        find.byKey(MisPedidosPage.claveFiltro(EstadoPedido.listo)),
      );
      expect(repo.llamadas.last, 'listar:1:LISTO');
      expect(find.byKey(MisPedidosPage.claveTarjeta('ped-2')), findsOneWidget);
      expect(find.byKey(MisPedidosPage.claveTarjeta('ped-1')), findsNothing);

      await tocar(
        tester,
        find.byKey(MisPedidosPage.claveFiltro(EstadoPedido.cancelado)),
      );
      expect(find.text(MisPedidosPage.textoVacioFiltro), findsOneWidget);

      await tocar(tester, find.byKey(MisPedidosPage.claveFiltro(null)));
      expect(repo.llamadas.last, 'listar:1:todos');
      expect(find.text('Mostrando 2 de 2'), findsOneWidget);
    });

    testWidgets('paginación, error al cargar más, error y reintentar', (
      tester,
    ) async {
      repo
        ..error = errorApi(500, 'ERROR_INTERNO', 'Error interno.')
        ..paginaConError = 2
        ..pedidos.addAll([
          for (var i = 0; i < 12; i++) pedidoPrueba(id: 'p$i'),
        ]);
      await abrir(tester, Rutas.misPedidos);
      expect(find.text('No pudimos cargar tus pedidos'), findsOneWidget);

      repo.error = null;
      await tocar(tester, find.text('Reintentar'));
      await tocar(tester, find.byKey(MisPedidosPage.claveCargarMas));
      expect(find.text('No pudimos cargar más pedidos'), findsOneWidget);

      repo.paginaConError = null;
      await tocar(tester, find.byKey(MisPedidosPage.claveCargarMas));
      expect(find.text('Mostrando 12 de 12'), findsOneWidget);

      await tocar(tester, find.byKey(MisPedidosPage.claveRecargar));
      expect(find.text('Mostrando 10 de 12'), findsNothing);
    });

    testWidgets('vacía lleva a «Mis solicitudes»', (tester) async {
      final c = await abrir(tester, Rutas.misPedidos);
      await tocar(tester, find.text('Ver mis solicitudes'));
      expect(rutaActual(c), Rutas.misSolicitudes);
    });
  });

  group('detalle del pedido [RF-14][RN-02]', () {
    testWidgets('fechas, precio acordado e historial con comentarios', (
      tester,
    ) async {
      repo.pedidos.add(
        pedidoPrueba(
          estado: EstadoPedido.enProceso,
          historial: [
            CambioPedido(
              estadoNuevo: EstadoPedido.pendiente,
              fecha: DateTime(2026, 12, 10, 9, 5),
            ),
            CambioPedido(
              estadoAnterior: EstadoPedido.pendiente,
              estadoNuevo: EstadoPedido.enProceso,
              comentario: 'Ya compramos los materiales',
              fecha: DateTime(2026, 12, 11, 15, 30),
            ),
          ],
        ),
      );
      final c = await abrir(tester, Rutas.miPedido('ped-1'));

      expect(find.text(r'Precio acordado: $ 49,60'), findsOneWidget);
      expect(find.text(MiPedidoDetallePage.notaPrecio), findsOneWidget);
      expect(find.text('15/12/2026'), findsOneWidget);
      expect(find.text('18/12/2026'), findsOneWidget);
      expect(find.text('3 días'), findsOneWidget);
      expect(find.text('10/12/2026 09:05'), findsOneWidget);
      expect(find.text('11/12/2026 15:30'), findsOneWidget);
      expect(find.text('Ya compramos los materiales'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(MiPedidoDetallePage.claveHistorial),
          matching: find.byType(CfTag),
        ),
        findsNWidgets(2),
      );

      await tocar(tester, find.byKey(MiPedidoDetallePage.claveVerSolicitud));
      expect(rutaActual(c), Rutas.miSolicitud('sol-1'));
    });

    testWidgets('entregado sin historial y sin solicitud', (tester) async {
      repo.pedidos.add(
        PedidoCliente(
          id: 'ped-1',
          estado: EstadoPedido.entregado,
          servicioNombre: 'Piñata',
          precioAcordado: const Precio.centavos(1000),
          fechaInicio: DateTime(2026, 12, 15),
          fechaEntregaPrevista: DateTime(2026, 12, 15),
          duracionEstimadaDias: 1,
          entregadoEn: DateTime(2026, 12, 15, 18),
          creadoEn: DateTime(2026, 12, 10),
        ),
      );
      await abrir(tester, Rutas.miPedido('ped-1'), ancho: 375);

      expect(find.text('1 día'), findsOneWidget);
      expect(find.text('15/12/2026 18:00'), findsOneWidget);
      expect(find.text('Aún no hay cambios.'), findsOneWidget);
      expect(find.byKey(MiPedidoDetallePage.claveVerSolicitud), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ajeno (404) y error de red con reintentar', (tester) async {
      final c = await abrir(tester, Rutas.miPedido('ajeno'));
      expect(find.text(MiPedidoDetallePage.textoNoEncontrado), findsOneWidget);
      await tocar(tester, find.text('Volver a mis pedidos'));
      expect(rutaActual(c), Rutas.misPedidos);

      repo.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      c.read(appRouterProviderParaPrueba).go(Rutas.miPedido('ped-1'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar el pedido'), findsOneWidget);
      repo
        ..error = null
        ..pedidos.add(pedidoPrueba());
      await tocar(tester, find.text('Reintentar'));
      expect(find.text(r'Precio acordado: $ 49,60'), findsOneWidget);
    });

    for (final ancho in [375.0, 768.0, 1280.0]) {
      testWidgets('lista y detalle sin desbordes a $ancho px', (tester) async {
        repo.pedidos.add(pedidoPrueba());
        final c = await abrir(tester, Rutas.misPedidos, ancho: ancho);
        expect(tester.takeException(), isNull);
        c.read(appRouterProviderParaPrueba).go(Rutas.miPedido('ped-1'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(MiPedidoDetallePage.titulo), findsOneWidget);
      });
    }
  });
}
