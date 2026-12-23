import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/router/app_router.dart';
import 'package:creafacil_app/features/pagos/domain/pago.dart';
import 'package:creafacil_app/features/pagos/presentation/pago_pedido_page.dart';
import 'package:creafacil_app/features/pagos/presentation/widgets/comunes_pagos.dart';
import 'package:creafacil_app/features/pagos/presentation/widgets/formulario_comprobante.dart';
import 'package:creafacil_app/features/pagos/presentation/widgets/historial_pagos.dart';
import 'package:creafacil_app/features/pagos/presentation/widgets/tarjeta_pagos_pedido.dart';
import 'package:creafacil_app/features/pedidos/domain/pedido.dart';
import 'package:creafacil_app/features/pedidos/presentation/mis_pedidos_page.dart';
import 'package:creafacil_app/features/solicitudes/presentation/solicitudes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_prueba.dart';
import '../../helpers/envolver.dart';
import '../../helpers/pagos_falso.dart';
import '../../helpers/pedidos_falso.dart';
import '../../helpers/sesion_falsa.dart';
import '../../helpers/solicitudes_falso.dart';

void main() {
  late RepositorioPedidosFalso pedidos;
  late RepositorioPagosFalso pagos;
  late SelectorImagenesFalso selector;

  setUp(() {
    pedidos = RepositorioPedidosFalso();
    pagos = RepositorioPagosFalso(pagoPedidoPrueba());
    selector = SelectorImagenesFalso();
  });

  Future<ProviderContainer> abrir(
    WidgetTester tester,
    String ruta, {
    double ancho = 1280,
  }) {
    fijarVentana(tester, ancho, 2600);
    return montarApp(
      tester,
      ruta: ruta,
      almacen: AlmacenSesionMemoria(sesionPrueba()),
      extra: [
        ...pedidosSimulados(pedidos),
        ...pagosSimulados(pagos),
        selectorImagenesProvider.overrideWithValue(selector),
      ],
    );
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Abre el calendario de la fecha del pago, elige [dia] y confirma.
  Future<void> elegirFechaPago(WidgetTester tester, String dia) async {
    await tocar(tester, find.byKey(FormularioComprobante.claveFecha));
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text(dia),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
  }

  Finder campo(Key clave) => find.descendant(
    of: find.byKey(clave),
    matching: find.byType(EditableText),
  );

  String textoMonto(WidgetTester tester) => tester
      .widget<EditableText>(campo(FormularioComprobante.claveMonto))
      .controller
      .text;

  /// Rellena el formulario completo con datos válidos.
  Future<void> rellenar(WidgetTester tester, {bool monto = true}) async {
    if (monto) {
      await tocar(tester, find.byKey(FormularioComprobante.claveMinimo));
    }
    selector.siguientes = [imagenPrueba('comprobante.jpg')];
    await tocar(tester, find.byKey(FormularioComprobante.claveGaleria));
    await tester.enterText(
      find.descendant(
        of: find.byKey(FormularioComprobante.claveReferencia),
        matching: find.byType(EditableText),
      ),
      'AB-1234',
    );
    await elegirFechaPago(tester, '10');
  }

  Finder enviar() => find.byKey(FormularioComprobante.claveEnviar);

  group('Mis pedidos: tarjeta y etiqueta de pagos [RN-02]', () {
    testWidgets('lista: «Anticipo pendiente» sin el mínimo y «Saldo '
        'pendiente» cuando ya está asegurado', (tester) async {
      pedidos.pedidos.addAll([
        pedidoPrueba(pagos: resumenPrueba()),
        pedidoPrueba(
          id: 'ped-2',
          pagos: resumenPrueba(
            anticipo: EstadoAnticipo.confirmado,
            totalCentavos: 3000,
          ),
        ),
        pedidoPrueba(
          id: 'ped-3',
          estado: EstadoPedido.cancelado,
          pagos: resumenPrueba(),
        ),
        pedidoPrueba(id: 'ped-4'),
        pedidoPrueba(
          id: 'ped-5',
          pagos: resumenPrueba(anticipo: EstadoAnticipo.enRevision),
        ),
        pedidoPrueba(
          id: 'ped-6',
          pagos: resumenPrueba(
            anticipo: EstadoAnticipo.confirmado,
            saldo: EstadoSaldo.pagado,
            totalCentavos: 4960,
          ),
        ),
      ]);
      await abrir(tester, Rutas.misPedidos);

      Finder en(String id, String texto) => find.descendant(
        of: find.byKey(MisPedidosPage.claveTarjeta(id)),
        matching: find.text(texto),
      );
      const anticipo = EtiquetaAnticipoPendiente.texto;
      final saldo = EtiquetaSaldoPendiente.texto(const Precio.centavos(1960));
      expect(saldo, r'Saldo pendiente $ 19,60');
      expect(en('ped-1', anticipo), findsOneWidget);
      expect(en('ped-2', anticipo), findsNothing);
      expect(en('ped-2', saldo), findsOneWidget);
      expect(en('ped-3', anticipo), findsNothing);
      expect(en('ped-4', anticipo), findsNothing);
      // En revisión aún no alcanza el mínimo confirmado.
      expect(en('ped-5', anticipo), findsOneWidget);
      expect(en('ped-6', anticipo), findsNothing);
      expect(find.textContaining('Saldo pendiente'), findsOneWidget);
    });

    testWidgets('detalle: montos del servidor y «Pagar anticipo» abre la '
        'pantalla de pago', (tester) async {
      pedidos.pedidos.add(
        pedidoPrueba(
          pagos: resumenPrueba(totalCentavos: 0),
          anticipoVenceEn: DateTime(2026, 11, 16, 12),
        ),
      );
      final c = await abrir(tester, Rutas.miPedido('ped-1'));

      final tarjeta = find.byKey(TarjetaPagosPedido.clave);
      expect(tarjeta, findsOneWidget);
      expect(find.text('Mínimo para asegurar (50 %): '), findsOneWidget);
      expect(find.text(r'$ 24,80'), findsOneWidget);
      expect(find.text('Saldo pendiente: '), findsOneWidget);
      expect(find.text(r'$ 49,60'), findsOneWidget);
      expect(find.text('Total confirmado: '), findsOneWidget);
      expect(find.text(r'$ 0,00'), findsOneWidget);
      expect(find.text('En revisión: '), findsNothing);
      expect(find.textContaining('antes del 16/11/2026'), findsOneWidget);
      expect(find.text(TarjetaPagosPedido.textoAgenda), findsOneWidget);
      expect(find.byKey(TarjetaPagosPedido.claveVer), findsNothing);

      await tocar(tester, find.byKey(TarjetaPagosPedido.clavePagar));
      expect(rutaActual(c), Rutas.pagoPedido('ped-1'));
    });

    testWidgets('detalle: sin botón de pagar si no queda nada por abonar o '
        'está cancelado; «Abonar al saldo» si está asegurado; aviso de plazo '
        'vencido', (tester) async {
      pedidos.pedidos.addAll([
        pedidoPrueba(
          pagos: resumenPrueba(
            anticipo: EstadoAnticipo.enRevision,
            enRevisionCentavos: 4960,
          ),
        ),
        pedidoPrueba(
          id: 'ped-2',
          ocupaAgenda: true,
          pagos: resumenPrueba(
            anticipo: EstadoAnticipo.confirmado,
            saldo: EstadoSaldo.pagado,
            totalCentavos: 4960,
          ),
        ),
        pedidoPrueba(
          id: 'ped-3',
          estado: EstadoPedido.cancelado,
          pagos: resumenPrueba(),
        ),
        pedidoPrueba(
          id: 'ped-4',
          pagos: resumenPrueba(),
          anticipoVencido: true,
          anticipoVenceEn: DateTime(2026, 11, 12, 9),
        ),
        pedidoPrueba(id: 'ped-5'),
        pedidoPrueba(
          id: 'ped-6',
          ocupaAgenda: true,
          pagos: resumenPrueba(
            anticipo: EstadoAnticipo.confirmado,
            totalCentavos: 2480,
          ),
        ),
      ]);
      final c = await abrir(tester, Rutas.miPedido('ped-1'));
      expect(find.byKey(TarjetaPagosPedido.clavePagar), findsNothing);
      expect(find.text('En revisión'), findsOneWidget);
      expect(find.text('En revisión: '), findsOneWidget);
      await tocar(tester, find.byKey(TarjetaPagosPedido.claveVer));
      expect(rutaActual(c), Rutas.pagoPedido('ped-1'));

      c.read(appRouterProvider).go(Rutas.miPedido('ped-2'));
      await tester.pumpAndSettle();
      expect(find.byKey(TarjetaPagosPedido.clavePagar), findsNothing);
      expect(find.text('Pagado'), findsOneWidget);
      expect(find.text(FormatoPagos.textoAsegurado), findsOneWidget);
      expect(find.text(r'$ 49,60'), findsOneWidget);
      expect(find.text(TarjetaPagosPedido.textoAgenda), findsNothing);

      c.read(appRouterProvider).go(Rutas.miPedido('ped-3'));
      await tester.pumpAndSettle();
      expect(find.byKey(TarjetaPagosPedido.clavePagar), findsNothing);
      expect(find.byKey(TarjetaPagosPedido.claveVer), findsOneWidget);

      c.read(appRouterProvider).go(Rutas.miPedido('ped-4'));
      await tester.pumpAndSettle();
      expect(find.byKey(TarjetaPagosPedido.clavePagar), findsOneWidget);
      expect(find.textContaining('venció el 12/11/2026'), findsOneWidget);

      c.read(appRouterProvider).go(Rutas.miPedido('ped-5'));
      await tester.pumpAndSettle();
      expect(find.byKey(TarjetaPagosPedido.clave), findsNothing);

      c.read(appRouterProvider).go(Rutas.miPedido('ped-6'));
      await tester.pumpAndSettle();
      expect(find.text(TarjetaPagosPedido.textoAbonar), findsOneWidget);
      await tocar(tester, find.byKey(TarjetaPagosPedido.clavePagar));
      expect(rutaActual(c), Rutas.pagoPedido('ped-6'));
    });
  });

  group('pantalla «Pago del pedido»', () {
    testWidgets('anticipo destacado, saldo, cuenta, política, instrucciones '
        'y copiar el número', (tester) async {
      pagos.vista = pagoPedidoPrueba(
        politica: 'Si cancelas, se devuelve el anticipo hasta 48 horas antes.',
        venceEn: DateTime(2026, 11, 16, 12),
      );
      final copiados = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (llamada) async {
          if (llamada.method == 'Clipboard.setData') {
            copiados.add((llamada.arguments as Map)['text']);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));

      expect(
        find.text(r'Mínimo para asegurar tu pedido (50 %): $ 24,80'),
        findsOneWidget,
      );
      expect(find.text(r'Precio acordado: $ 49,60'), findsOneWidget);
      expect(find.text('Total confirmado: '), findsOneWidget);
      expect(find.text('En revisión: '), findsOneWidget);
      expect(find.text('Saldo pendiente: '), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(PagoPedidoPage.claveFalta)).data,
        r'Te faltan $ 24,80 confirmados para asegurar el pedido.',
      );
      expect(
        tester.widget<Text>(find.byKey(PagoPedidoPage.claveMaximo)).data,
        r'Puedes abonar hasta $ 49,60 ahora.',
      );
      expect(find.byKey(PagoPedidoPage.claveAsegurado), findsNothing);
      expect(find.byKey(PagoPedidoPage.claveCuenta), findsOneWidget);
      expect(find.text('Banco Pichincha'), findsOneWidget);
      expect(find.text('Ahorros'), findsOneWidget);
      expect(find.text('0000000000'), findsOneWidget);
      expect(find.text('[newman] Titular de ejemplo'), findsOneWidget);
      expect(find.text('1700000001'), findsOneWidget);
      expect(find.byKey(PagoPedidoPage.clavePolitica), findsOneWidget);
      expect(find.textContaining('antes del 16/11/2026'), findsOneWidget);
      expect(
        find.textContaining(PagoPedidoPage.textoInstrucciones),
        findsOneWidget,
      );
      expect(find.textContaining('en efectivo'), findsOneWidget);
      expect(find.byKey(FormularioComprobante.clave), findsOneWidget);
      expect(find.text(HistorialPagos.textoVacio), findsOneWidget);

      await tocar(tester, find.byKey(PagoPedidoPage.claveCopiar));
      expect(copiados, ['0000000000']);
      expect(find.text(PagoPedidoPage.textoCopiado), findsOneWidget);
    });

    testWidgets('sin cuenta: mensaje del servidor y WhatsApp; plazo vencido '
        'es solo un aviso', (tester) async {
      pagos.vista = pagoPedidoPrueba(
        cuenta: null,
        mensajeCuenta:
            'Los datos de pago aún no están disponibles; contacta por '
            'WhatsApp.',
        vencido: true,
        venceEn: DateTime(2026, 11, 12, 9),
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));

      expect(find.byKey(PagoPedidoPage.claveCuenta), findsNothing);
      expect(find.byKey(PagoPedidoPage.claveSinCuenta), findsOneWidget);
      expect(find.textContaining('aún no están disponibles'), findsOneWidget);
      expect(find.text('Escríbenos por WhatsApp'), findsOneWidget);
      expect(find.text('Plazo vencido'), findsOneWidget);
      expect(find.textContaining('venció el 12/11/2026'), findsOneWidget);
      // No bloquea: el formulario sigue disponible.
      expect(find.byKey(FormularioComprobante.clave), findsOneWidget);
    });

    testWidgets('en revisión y confirmado: sin formulario ni cuenta', (
      tester,
    ) async {
      pagos.vista = pagoPedidoPrueba(
        resumen: resumenPrueba(anticipo: EstadoAnticipo.enRevision),
        pagos: [pagoRegistradoPrueba()],
      );
      final c = await abrir(tester, Rutas.pagoPedido('ped-1'));
      expect(find.byKey(FormularioComprobante.clave), findsNothing);
      expect(find.text(PagoPedidoPage.textoEnRevision), findsOneWidget);

      pagos.vista = pagoPedidoPrueba(
        cuenta: null,
        resumen: resumenPrueba(
          anticipo: EstadoAnticipo.confirmado,
          totalCentavos: 2480,
        ),
      );
      c.read(appRouterProvider).go(Rutas.miPedido('ped-1'));
      await tester.pumpAndSettle();
      c.read(appRouterProvider).go(Rutas.pagoPedido('ped-1'));
      await tester.pumpAndSettle();
      expect(find.text(PagoPedidoPage.textoConfirmado), findsOneWidget);
      expect(find.byKey(PagoPedidoPage.claveAsegurado), findsOneWidget);
      expect(
        tester
            .widget<CfTag>(find.byKey(PagoPedidoPage.claveEstadoMinimo))
            .label,
        FormatoPagos.textoAsegurado,
      );
      expect(find.byKey(PagoPedidoPage.claveFalta), findsNothing);
      expect(find.byKey(PagoPedidoPage.claveMaximo), findsNothing);
      expect(find.byKey(PagoPedidoPage.claveSinCuenta), findsNothing);

      await tocar(tester, find.text('Volver al pedido'));
      expect(rutaActual(c), Rutas.miPedido('ped-1'));
    });

    testWidgets('ajeno (404) y error de red con reintentar', (tester) async {
      final c = await abrir(tester, Rutas.pagoPedido('ajeno'));
      expect(find.text(PagoPedidoPage.textoNoEncontrado), findsOneWidget);
      await tocar(tester, find.text('Volver a mis pedidos'));
      expect(rutaActual(c), Rutas.misPedidos);

      pagos.error = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      c.read(appRouterProvider).go(Rutas.pagoPedido('ped-1'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar los datos de pago'), findsOneWidget);
      pagos.error = null;
      await tocar(tester, find.text('Reintentar'));
      expect(find.byKey(FormularioComprobante.clave), findsOneWidget);
    });
  });

  group('formulario «Subir comprobante»', () {
    testWidgets('validaciones: monto, imagen, referencia y fecha '
        'obligatorias', (tester) async {
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await tocar(tester, enviar());

      expect(find.text(ValidacionesPago.mensajeSinMonto), findsOneWidget);
      expect(find.text(ValidacionesPago.mensajeSinComprobante), findsOneWidget);
      expect(find.text(ValidacionesPago.mensajeSinReferencia), findsOneWidget);
      expect(find.text(ValidacionesPago.mensajeSinFecha), findsOneWidget);
      expect(pagos.enviados, isEmpty);
    });

    testWidgets('el calendario no permite fechas futuras ni de hace más de '
        'un año', (tester) async {
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await tocar(tester, find.byKey(FormularioComprobante.claveFecha));
      final dialogo = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      final hoy = ValidacionesPago.hoy(ahoraPrueba);
      expect(dialogo.lastDate, hoy);
      expect(dialogo.firstDate, ValidacionesPago.fechaMinima(ahoraPrueba));
    });

    testWidgets('imagen de más de 10 MB: aviso; luego vista previa, '
        'quitar y error de la galería', (tester) async {
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      expect(find.text(ValidacionesPago.avisoComprobante), findsOneWidget);

      selector.siguientes = [
        imagenPrueba('grande.jpg', tamano: ValidacionesPago.maximoBytes + 1),
      ];
      await tocar(tester, find.byKey(FormularioComprobante.claveGaleria));
      expect(
        find.text(ValidacionesPago.mensajeTamano('grande.jpg')),
        findsOneWidget,
      );
      expect(find.byKey(FormularioComprobante.clavePrevia), findsNothing);

      selector.siguientes = [imagenPrueba('foto.jpg')];
      await tocar(tester, find.byKey(FormularioComprobante.claveCamara));
      expect(selector.pedidos.last.$2, 1);
      expect(find.byKey(FormularioComprobante.clavePrevia), findsOneWidget);
      expect(find.text('foto.jpg'), findsOneWidget);

      await tocar(tester, find.byKey(FormularioComprobante.claveQuitar));
      expect(find.byKey(FormularioComprobante.clavePrevia), findsNothing);

      selector.fallar = true;
      await tocar(tester, find.byKey(FormularioComprobante.claveGaleria));
      expect(
        find.text('No se pudo abrir la galería o la cámara.'),
        findsOneWidget,
      );
    });

    testWidgets('monto: mínimo y tope visibles, botones que rellenan y aviso '
        'de abono parcial', (tester) async {
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      expect(
        find.textContaining(
          r'Mínimo para asegurar el pedido: $ 24,80. Puedes abonar hasta '
          r'$ 49,60.',
        ),
        findsOneWidget,
      );
      expect(find.text(r'Pagar el mínimo ($ 24,80)'), findsOneWidget);
      expect(find.text(r'Pagar el total ($ 49,60)'), findsOneWidget);

      await tocar(tester, find.byKey(FormularioComprobante.claveMinimo));
      expect(textoMonto(tester), '24.80');
      expect(find.byKey(FormularioComprobante.claveParcial), findsNothing);

      await tester.enterText(campo(FormularioComprobante.claveMonto), '10.00');
      await tester.pump();
      expect(
        find.text(ValidacionesPago.textoParcial(const Precio.centavos(2480))),
        findsOneWidget,
      );

      await tocar(tester, find.byKey(FormularioComprobante.claveTotal));
      expect(textoMonto(tester), '49.60');
      expect(find.byKey(FormularioComprobante.claveParcial), findsNothing);

      // Por encima del tope del servidor: error antes de enviar.
      await tester.enterText(campo(FormularioComprobante.claveMonto), '49.61');
      await tocar(tester, enviar());
      expect(
        find.text(ValidacionesPago.mensajeTope(const Precio.centavos(4960))),
        findsOneWidget,
      );
      expect(pagos.enviados, isEmpty);
    });

    testWidgets('lo en revisión ya cubre el mínimo: solo «Pagar el total»', (
      tester,
    ) async {
      pagos.vista = pagoPedidoPrueba(
        resumen: resumenPrueba(
          anticipo: EstadoAnticipo.enRevision,
          enRevisionCentavos: 2480,
        ),
        puedeSubir: true,
        pagos: [pagoRegistradoPrueba()],
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      expect(find.text(PagoPedidoPage.textoEnRevision), findsOneWidget);
      expect(find.byKey(FormularioComprobante.claveMinimo), findsNothing);
      expect(find.text(r'Pagar el total ($ 24,80)'), findsOneWidget);
      await tester.enterText(campo(FormularioComprobante.claveMonto), '5.00');
      await tester.pump();
      expect(find.byKey(FormularioComprobante.claveParcial), findsNothing);
    });

    testWidgets('servidor anterior: sin campo de monto y no se envía', (
      tester,
    ) async {
      pagos.vista = pagoPedidoPrueba(
        resumen: resumenPrueba(servidorAnterior: true),
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      expect(find.byKey(FormularioComprobante.claveMonto), findsNothing);
      expect(find.byKey(PagoPedidoPage.claveMaximo), findsNothing);
      await rellenar(tester, monto: false);
      await tocar(tester, enviar());
      expect(pagos.enviados.single.monto, isNull);
    });

    testWidgets('envío correcto: con monto, queda en revisión', (tester) async {
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await rellenar(tester);
      expect(
        tester
            .widget<Text>(find.byKey(FormularioComprobante.claveFechaTexto))
            .data,
        '10/11/2026',
      );
      await tocar(tester, enviar());

      final datos = pagos.enviados.single;
      expect(datos.monto, const Precio.centavos(2480));
      expect(datos.referencia, 'AB-1234');
      expect(datos.fechaApi, '2026-11-10');
      expect(datos.comprobante.nombre, 'comprobante.jpg');
      expect(find.text(PagoPedidoPage.textoEnviado), findsOneWidget);
      expect(find.byKey(FormularioComprobante.clave), findsNothing);
      expect(find.text(PagoPedidoPage.textoEnRevision), findsOneWidget);
      expect(find.byKey(HistorialPagos.clavePago('pago-1')), findsOneWidget);

      await tocar(tester, find.byTooltip('Cerrar'));
      expect(find.text(PagoPedidoPage.textoEnviado), findsNothing);
    });

    testWidgets('tras un abono se puede subir otro con el formulario limpio', (
      tester,
    ) async {
      pagos.vistaTrasSubir = pagoPedidoPrueba(
        resumen: resumenPrueba(
          anticipo: EstadoAnticipo.enRevision,
          enRevisionCentavos: 1000,
        ),
        puedeSubir: true,
        pagos: [
          pagoRegistradoPrueba(tipo: TipoPago.abono, montoCentavos: 1000),
        ],
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await rellenar(tester);
      await tester.enterText(campo(FormularioComprobante.claveMonto), '10.00');
      await tocar(tester, enviar());

      expect(pagos.enviados.single.monto, const Precio.centavos(1000));
      expect(find.text(PagoPedidoPage.textoEnviado), findsOneWidget);
      expect(find.text(r'Abono: $ 10,00'), findsOneWidget);
      expect(find.byKey(FormularioComprobante.clave), findsOneWidget);
      expect(textoMonto(tester), isEmpty);
      expect(find.byKey(FormularioComprobante.clavePrevia), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(PagoPedidoPage.claveMaximo)).data,
        r'Puedes abonar hasta $ 39,60 ahora.',
      );
    });

    testWidgets('400 en «monto» bajo su campo; 409 por tope: aviso y recarga', (
      tester,
    ) async {
      pagos.errorAlSubir = errorApi(400, 'VALIDACION', 'Datos no válidos.', [
        {
          'campo': 'monto',
          'ubicacion': 'body',
          'mensaje':
              r'El abono no puede superar $ 20.00: es lo que falta por pagar, '
              'contando los abonos en revisión.',
        },
      ]);
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await rellenar(tester);
      await tocar(tester, enviar());
      expect(find.textContaining(r'no puede superar $ 20.00'), findsOneWidget);
      expect(find.byKey(FormularioComprobante.claveError), findsNothing);
      await tester.enterText(campo(FormularioComprobante.claveMonto), '20.00');
      await tester.pumpAndSettle();
      expect(find.textContaining(r'no puede superar $ 20.00'), findsNothing);

      pagos.errorAlSubir = errorApi(
        409,
        'CONFLICTO',
        'Los abonos en revisión ya cubren todo lo que falta. Espera la '
            'verificación de la encargada.',
      );
      pagos.vista = pagoPedidoPrueba(
        resumen: resumenPrueba(
          anticipo: EstadoAnticipo.enRevision,
          enRevisionCentavos: 4960,
        ),
        pagos: [pagoRegistradoPrueba(montoCentavos: 4960)],
      );
      await tocar(tester, enviar());
      expect(find.byKey(PagoPedidoPage.claveAviso), findsOneWidget);
      expect(
        find.textContaining('ya cubren todo lo que falta'),
        findsOneWidget,
      );
      expect(find.byKey(FormularioComprobante.clave), findsNothing);
      expect(
        pagos.llamadas.where((l) => l.startsWith('obtener')),
        hasLength(2),
      );
    });

    testWidgets('409 duplicado: mensaje claro y se limpia al corregir', (
      tester,
    ) async {
      pagos.errorAlSubir = errorApi(
        409,
        'CONFLICTO',
        'Esta referencia de transferencia ya está registrada en otro pago. '
            'Revisa el número; si el problema sigue, contacta por WhatsApp.',
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await rellenar(tester);
      await tocar(tester, enviar());

      expect(find.text(FormularioComprobante.textoDuplicado), findsOneWidget);
      expect(find.byKey(FormularioComprobante.clave), findsOneWidget);
      expect(
        pagos.llamadas.where((l) => l.startsWith('obtener')),
        hasLength(1),
      );

      await tester.enterText(
        find.descendant(
          of: find.byKey(FormularioComprobante.claveReferencia),
          matching: find.byType(EditableText),
        ),
        'CD5678',
      );
      await tester.pump();
      expect(find.text(FormularioComprobante.textoDuplicado), findsNothing);

      pagos.errorAlSubir = errorApi(
        409,
        'CONFLICTO',
        'Este comprobante ya se subió antes. Si hiciste otra transferencia, '
            'sube el comprobante de esa transferencia.',
      );
      await tocar(tester, enviar());
      expect(find.text(FormularioComprobante.textoDuplicado), findsOneWidget);
    });

    testWidgets('409 en revisión: aviso de la pantalla y datos recargados', (
      tester,
    ) async {
      pagos.errorAlSubir = errorApi(
        409,
        'CONFLICTO',
        'Ya hay un comprobante del anticipo en revisión. Espera la '
            'verificación de la encargada.',
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await rellenar(tester);
      pagos.vista = pagoPedidoPrueba(
        resumen: resumenPrueba(anticipo: EstadoAnticipo.enRevision),
        pagos: [pagoRegistradoPrueba()],
      );
      await tocar(tester, enviar());

      expect(find.byKey(PagoPedidoPage.claveAviso), findsOneWidget);
      expect(find.textContaining('Ya hay un comprobante'), findsOneWidget);
      expect(find.byKey(FormularioComprobante.clave), findsNothing);
      expect(
        pagos.llamadas.where((l) => l.startsWith('obtener')),
        hasLength(2),
      );
    });

    testWidgets('400 en su campo y 413 en la imagen', (tester) async {
      pagos.errorAlSubir = errorApi(400, 'VALIDACION', 'Datos no válidos.', [
        {
          'campo': 'fechaPago',
          'ubicacion': 'body',
          'mensaje': 'La fecha del pago no puede ser futura',
        },
        {
          'campo': 'referencia',
          'ubicacion': 'body',
          'mensaje': 'La referencia debe tener entre 4 y 30 letras',
        },
      ]);
      await abrir(tester, Rutas.pagoPedido('ped-1'));
      await rellenar(tester);
      await tocar(tester, enviar());
      expect(
        find.text('La fecha del pago no puede ser futura'),
        findsOneWidget,
      );
      expect(
        find.text('La referencia debe tener entre 4 y 30 letras'),
        findsOneWidget,
      );
      await elegirFechaPago(tester, '11');
      expect(find.text('La fecha del pago no puede ser futura'), findsNothing);

      pagos.errorAlSubir = errorApi(
        413,
        'ARCHIVO_DEMASIADO_GRANDE',
        'El comprobante es demasiado grande.',
      );
      await tocar(tester, enviar());
      expect(find.text('El comprobante es demasiado grande.'), findsOneWidget);
      expect(find.byKey(FormularioComprobante.claveError), findsNothing);

      pagos.errorAlSubir = errorApi(500, 'ERROR_INTERNO', 'Error interno.');
      selector.siguientes = [imagenPrueba('otra.jpg')];
      await tocar(tester, find.byKey(FormularioComprobante.claveGaleria));
      expect(find.text('El comprobante es demasiado grande.'), findsNothing);
      await tocar(tester, enviar());
      expect(find.byKey(FormularioComprobante.claveError), findsOneWidget);
      expect(find.text('No se pudo enviar el comprobante'), findsOneWidget);
    });
  });

  group('historial y comprobante', () {
    testWidgets('rechazado con motivo permite subir otro; ver comprobante '
        'caducado y recargar', (tester) async {
      pagos.vista = pagoPedidoPrueba(
        pagos: [
          pagoRegistradoPrueba(
            estado: EstadoPago.rechazado,
            motivo: 'El comprobante no se lee.',
          ),
          pagoRegistradoPrueba(
            id: 'pago-2',
            estado: EstadoPago.confirmado,
            comprobante: false,
          ),
        ],
      );
      await abrir(tester, Rutas.pagoPedido('ped-1'));

      expect(find.text('Rechazado'), findsOneWidget);
      expect(find.text('Motivo del rechazo'), findsOneWidget);
      expect(find.text('El comprobante no se lee.'), findsOneWidget);
      expect(find.textContaining('Referencia AB1234'), findsNWidgets(2));
      expect(find.byKey(FormularioComprobante.clave), findsOneWidget);
      expect(
        find.byKey(HistorialPagos.claveVerComprobante('pago-2')),
        findsNothing,
      );

      await tocar(
        tester,
        find.byKey(HistorialPagos.claveVerComprobante('pago-1')),
      );
      // En las pruebas la imagen no carga: se ofrece pedir un enlace nuevo.
      expect(find.text(DialogoComprobante.textoNoDisponible), findsOneWidget);
      expect(pagos.llamadas.where((l) => l == 'enlace:pago-1'), hasLength(1));
      await tocar(tester, find.byKey(DialogoComprobante.claveRecargar));
      expect(pagos.llamadas.where((l) => l == 'enlace:pago-1'), hasLength(2));

      pagos.errorEnlace = errorApi(
        404,
        'NO_ENCONTRADO',
        'El comprobante no existe.',
      );
      await tocar(tester, find.byKey(DialogoComprobante.claveRecargar));
      expect(find.text('El comprobante no existe.'), findsOneWidget);

      // El servidor puede responder `url: null`: aviso claro, sin error.
      pagos
        ..errorEnlace = null
        ..enlaceSinUrl = true;
      await tocar(tester, find.byKey(DialogoComprobante.claveRecargar));
      expect(find.text(DialogoComprobante.textoNoDisponible), findsOneWidget);
      expect(find.byKey(DialogoComprobante.claveImagen), findsNothing);
      await tocar(tester, find.text('Cerrar'));
      expect(find.byType(DialogoComprobante), findsNothing);
    });
  });

  group('diseño adaptable [RNF-05]', () {
    for (final ancho in [375.0, 768.0, 1280.0]) {
      testWidgets('detalle y pago sin desbordes a $ancho px', (tester) async {
        pedidos.pedidos.add(pedidoPrueba(pagos: resumenPrueba()));
        pagos.vista = pagoPedidoPrueba(
          politica: 'Política de ejemplo.',
          pagos: [
            pagoRegistradoPrueba(
              estado: EstadoPago.rechazado,
              motivo: 'Motivo de ejemplo.',
            ),
          ],
        );
        final c = await abrir(tester, Rutas.miPedido('ped-1'), ancho: ancho);
        expect(tester.takeException(), isNull);
        c.read(appRouterProvider).go(Rutas.pagoPedido('ped-1'));
        await tester.pumpAndSettle();
        selector.siguientes = [imagenPrueba('comprobante.jpg')];
        await tocar(tester, find.byKey(FormularioComprobante.claveGaleria));
        expect(tester.takeException(), isNull);
        expect(find.byKey(FormularioComprobante.clavePrevia), findsOneWidget);
      });
    }
  });

  testWidgets('etiquetas de estado con severidades de la paleta', (
    tester,
  ) async {
    await montar(tester, const EtiquetaAnticipoPendiente());
    expect(
      tester.widget<CfTag>(find.byType(CfTag)).severity,
      CfTagSeverity.warning,
    );
    await montar(
      tester,
      const EtiquetaSaldoPendiente(saldo: Precio.centavos(500)),
    );
    expect(
      tester.widget<CfTag>(find.byType(CfTag)).severity,
      CfTagSeverity.info,
    );
    expect(find.text(r'Saldo pendiente $ 5,00'), findsOneWidget);
    expect(
      FormatoPagos.severidadPago(EstadoPago.rechazado),
      CfTagSeverity.danger,
    );
    expect(
      FormatoPagos.severidadAnticipo(EstadoAnticipo.noAplica),
      CfTagSeverity.neutral,
    );
    expect(
      FormatoPagos.severidadSaldo(EstadoSaldo.noAplica),
      CfTagSeverity.neutral,
    );
    expect(FormatoPagos.vencido(null), contains('ya venció'));
  });
}
