import 'dart:typed_data';

import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/pagos/data/pagos_repository_impl.dart';
import 'package:creafacil_app/features/pagos/domain/pago.dart';
import 'package:creafacil_app/features/pedidos/data/pedidos_repository_impl.dart';
import 'package:creafacil_app/features/pedidos/domain/pedido.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_falsa.dart';

Map<String, Object?> _resumen({String estadoAnticipo = 'PENDIENTE'}) => {
  'porcentajeAnticipo': 50,
  'anticipo': '5.16',
  'saldo': '5.15',
  'estadoAnticipo': estadoAnticipo,
  'estadoSaldo': 'PENDIENTE',
  'anticipoConfirmado': false,
  'saldoPagado': false,
  'totalPagado': '0.00',
};

/// Vista real de `GET /pedidos/:id/pago` con datos FICTICIOS.
Map<String, Object?> _vista({Object? cuenta, Object? pagos}) => {
  'pedidoId': 'ped-1',
  'estadoPedido': 'PENDIENTE',
  'precioAcordado': '10.31',
  ..._resumen(),
  'ocupaAgenda': false,
  'plazoAnticipoHoras': 48,
  'anticipoVenceEn': '2026-12-16T17:00:00.000Z',
  'anticipoVencido': false,
  'politicaDevolucion': 'Devolución del anticipo hasta 48 horas antes.',
  'puedeSubirComprobante': true,
  'cuenta': cuenta,
  'mensajeCuenta': cuenta == null
      ? 'Los datos de pago aún no están disponibles; contacta por WhatsApp.'
      : null,
  'pagosRegistrados': ?pagos,
};

const _cuenta = {
  'banco': 'Banco Pichincha',
  'tipoCuenta': 'AHORROS',
  'numeroCuenta': '0000000000',
  'titular': '[newman] Titular de ejemplo',
  'cedulaTitular': '1700000001',
};

const _pago = {
  'id': 'pago-1',
  'tipo': 'ANTICIPO',
  'metodo': 'TRANSFERENCIA',
  'monto': '5.16',
  'estado': 'RECHAZADO',
  'referencia': 'AB1234',
  'fechaPago': '2026-12-12',
  'motivoRechazo': 'El comprobante no se lee.',
  'tieneComprobante': true,
  'creadoEn': '2026-12-12T15:00:00.000Z',
  'revisadoEn': '2026-12-12T16:00:00.000Z',
};

void main() {
  late AdaptadorHttpFalso adaptador;

  PagosRepositoryImpl repo(Object cuerpo, {int estado = 200}) {
    adaptador = AdaptadorHttpFalso((_) async => respuestaJson(estado, cuerpo));
    return PagosRepositoryImpl(
      ApiClient(
        baseUrl: 'http://localhost:3000/api/v1',
        proveedorToken: const ProveedorTokenSinSesion(),
        dio: Dio()..httpClientAdapter = adaptador,
      ),
    );
  }

  group('repositorio de pagos [RN-02][RN-05]', () {
    test('obtener: cuenta, plazo, política y pagos registrados', () async {
      final v = await repo(_vista(cuenta: _cuenta, pagos: [_pago]))
          .obtener('ped-1');

      expect(adaptador.peticiones.single.path, endsWith('/pedidos/ped-1/pago'));
      expect(v.resumen.anticipo.formateado, r'$ 5,16');
      expect(v.resumen.saldo.formateado, r'$ 5,15');
      expect(v.resumen.porcentajeAnticipo, 50);
      expect(v.resumen.estadoAnticipo, EstadoAnticipo.pendiente);
      expect(v.cuenta!.tipoCuenta, TipoCuenta.ahorros);
      expect(v.cuenta!.numeroCuenta, '0000000000');
      expect(v.mensajeCuenta, isNull);
      expect(v.plazoAnticipoHoras, 48);
      expect(v.anticipoVenceEn, isNotNull);
      expect(v.politicaDevolucion, contains('48 horas'));
      expect(v.puedeSubirComprobante, isTrue);
      final p = v.pagos.single;
      expect(p.estado, EstadoPago.rechazado);
      expect(p.tipo, TipoPago.anticipo);
      expect(p.metodo, MetodoPago.transferencia);
      expect(p.motivoRechazo, 'El comprobante no se lee.');
      expect(p.fechaPago, DateTime(2026, 12, 12));
      expect(p.tieneComprobante, isTrue);
      expect(p.revisadoEn, isNotNull);
    });

    test('obtener sin cuenta: mensaje de WhatsApp y sin pagos', () async {
      final v = await repo(_vista()).obtener('ped-1');
      expect(v.cuenta, isNull);
      expect(v.mensajeCuenta, contains('WhatsApp'));
      expect(v.pagos, isEmpty);
    });

    test('subir: multipart con referencia, fecha y «comprobante», sin '
        'monto', () async {
      final r = repo(_vista(cuenta: _cuenta), estado: 201);
      await r.subirComprobante(
        'ped-1',
        DatosComprobante(
          referencia: '  ab-12 34 ',
          fechaPago: DateTime(2026, 12, 2),
          comprobante: ImagenReferencia(
            nombre: 'comprobante.jpg',
            bytes: Uint8List(8),
          ),
        ),
      );
      final peticion = adaptador.peticiones.single;
      expect(peticion.method, 'POST');
      expect(peticion.path, endsWith('/pedidos/ped-1/pagos'));
      final datos = peticion.data as FormData;
      expect(Map.fromEntries(datos.fields), {
        'referencia': 'ab-12 34',
        'fechaPago': '2026-12-02',
      });
      expect(datos.files.single.key, 'comprobante');
      expect(datos.files.single.value.filename, 'comprobante.jpg');
    });

    test('subir un abono: envía «monto» como «x.xx»', () async {
      final r = repo(_vista(cuenta: _cuenta), estado: 201);
      await r.subirComprobante(
        'ped-1',
        DatosComprobante(
          referencia: 'AB1234',
          fechaPago: DateTime(2026, 12, 2),
          comprobante: ImagenReferencia(nombre: 'c.jpg', bytes: Uint8List(8)),
          monto: const Precio.centavos(750),
        ),
      );
      final datos = adaptador.peticiones.single.data as FormData;
      expect(Map.fromEntries(datos.fields)['monto'], '7.50');
    });

    test('servidor anterior: sin campos de abonos, el mínimo es el '
        'anticipo y lo demás queda en null', () async {
      final v = await repo(_vista()).obtener('ped-1');
      final r = v.resumen;
      expect(r.minimo, r.anticipo);
      expect(r.totalEnRevision, isNull);
      expect(r.saldoPendiente, isNull);
      expect(r.maximoPermitido, isNull);
      expect(r.faltaParaMinimo, isNull);
      expect(r.montoParaMinimo, isNull);
      expect(r.esParcial(const Precio.centavos(1)), isFalse);
      expect(r.quedaPorAbonar, isFalse);
    });

    test('abonos: lee los campos nuevos y el tipo ABONO', () async {
      final v = await repo({
        ..._vista(
          pagos: [
            {..._pago, 'tipo': 'ABONO', 'estado': 'PENDIENTE_REVISION'},
          ],
        ),
        'minimo': '5.16',
        'totalEnRevision': '2.00',
        'saldoPendiente': '10.31',
        'maximoPermitido': '8.31',
        'faltaParaMinimo': '5.16',
      }).obtener('ped-1');
      final r = v.resumen;
      expect(r.minimo, const Precio.centavos(516));
      expect(r.totalEnRevision, const Precio.centavos(200));
      expect(r.saldoPendiente, const Precio.centavos(1031));
      expect(r.maximoPermitido, const Precio.centavos(831));
      expect(r.faltaParaMinimo, const Precio.centavos(516));
      expect(v.pagos.single.tipo, TipoPago.abono);
      expect(TipoPago.abono.etiqueta, 'Abono');
      // Falta para el mínimo sin contar lo en revisión: 5.16 − 2.00.
      expect(r.montoParaMinimo, const Precio.centavos(316));
      expect(r.esParcial(const Precio.centavos(315)), isTrue);
      expect(r.esParcial(const Precio.centavos(316)), isFalse);
      expect(r.quedaPorAbonar, isTrue);
      await expectLater(
        repo({..._vista(), 'maximoPermitido': 8}).obtener('ped-1'),
        throwsA(isA<ApiException>()),
      );
    });

    test('mínimo cubierto o igual al máximo: sin botón «Pagar el mínimo»', () {
      ResumenPagos r({
        required int falta,
        int revision = 0,
        int maximo = 900,
      }) => ResumenPagos(
        porcentajeAnticipo: 100,
        anticipo: const Precio.centavos(900),
        saldo: const Precio.centavos(0),
        estadoAnticipo: EstadoAnticipo.pendiente,
        estadoSaldo: EstadoSaldo.noAplica,
        anticipoConfirmado: false,
        saldoPagado: true,
        totalPagado: const Precio.centavos(0),
        totalEnRevision: Precio.centavos(revision),
        maximoPermitido: Precio.centavos(maximo),
        faltaParaMinimo: Precio.centavos(falta),
      );
      // Mínimo del 100 %: coincide con el máximo, pero menos es parcial.
      expect(r(falta: 900).montoParaMinimo, isNull);
      expect(r(falta: 900).esParcial(const Precio.centavos(500)), isTrue);
      // Lo en revisión ya cubre el mínimo.
      final cubierto = r(falta: 400, revision: 400, maximo: 500);
      expect(cubierto.montoParaMinimo, isNull);
      expect(cubierto.esParcial(const Precio.centavos(1)), isFalse);
      expect(r(falta: 0, maximo: 0).quedaPorAbonar, isFalse);
    });

    test('enlace temporal del comprobante', () async {
      final e = await repo({
        'url': 'https://archivos.ejemplo.invalid/c/pago-1',
        'caducaEn': '2026-12-12T16:10:00.000Z',
      }).enlaceComprobante('ped-1', 'pago-1');
      expect(
        adaptador.peticiones.single.path,
        endsWith('/pedidos/ped-1/pagos/pago-1/comprobante'),
      );
      expect(e.url, contains('pago-1'));
      expect(e.caducaEn, isNotNull);
    });

    test('respuesta ilegible → error claro', () async {
      for (final cuerpo in <Object>[
        [1],
        {..._vista(), 'estadoAnticipo': 'OTRO'},
        {
          ..._vista(),
          'cuenta': {..._cuenta, 'numeroCuenta': ''},
        },
        {
          ..._vista(),
          'pagosRegistrados': [1],
        },
      ]) {
        await expectLater(
          repo(cuerpo).obtener('ped-1'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.codigo,
              'codigo',
              'RESPUESTA_INVALIDA',
            ),
          ),
        );
      }
      await expectLater(
        repo([1]).enlaceComprobante('ped-1', 'p'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        repo({'porcentajeAnticipo': '50'}).obtener('ped-1'),
        throwsA(isA<ApiException>()),
      );
    });

    test('las vistas de pedido leen pagos, ocupaAgenda y el plazo', () {
      final p = PedidoModelo.pedido({
        'id': 'ped-1',
        'estado': 'PENDIENTE',
        'servicio': {'nombre': 'Mural'},
        'precioAcordado': '10.31',
        'fechaInicio': '2027-01-10',
        'fechaEntregaPrevista': '2027-01-14',
        'creadoEn': '2026-12-10T17:00:00.000Z',
        'pagos': _resumen(),
        'ocupaAgenda': false,
        'anticipoVenceEn': '2026-12-12T17:00:00.000Z',
        'anticipoVencido': true,
      });
      expect(p.pagos!.anticipo.formateado, r'$ 5,16');
      expect(p.anticipoPendiente, isTrue);
      expect(p.anticipoVencido, isTrue);
      expect(p.anticipoVenceEn, isNotNull);

      final sinPagos = PedidoModelo.pedido({
        'id': 'ped-2',
        'estado': 'CANCELADO',
        'precioAcordado': '10.31',
        'fechaInicio': '2027-01-10',
        'fechaEntregaPrevista': '2027-01-14',
      });
      expect(sinPagos.pagos, isNull);
      expect(sinPagos.anticipoPendiente, isFalse);
      expect(sinPagos.saldoPorPagar, isNull);
      expect(sinPagos.puedeAbonar, isFalse);
      expect(sinPagos.ocupaAgenda, isFalse);
      // Servidor anterior: se puede abonar si el anticipo está pendiente.
      expect(p.puedeAbonar, isTrue);
      expect(p.saldoPorPagar, isNull);
    });

    test('pedido asegurado con saldo: «Saldo pendiente», no «Anticipo '
        'pendiente»; en revisión sigue pendiente', () {
      PedidoCliente pedido(Map<String, Object?> pagos, {String? estado}) =>
          PedidoModelo.pedido({
            'id': 'ped-1',
            'estado': estado ?? 'EN_PROCESO',
            'precioAcordado': '10.31',
            'fechaInicio': '2027-01-10',
            'fechaEntregaPrevista': '2027-01-14',
            'pagos': {..._resumen(), ...pagos},
          });
      final asegurado = pedido({
        'estadoAnticipo': 'CONFIRMADO',
        'anticipoConfirmado': true,
        'saldoPendiente': '5.15',
        'maximoPermitido': '5.15',
      });
      expect(asegurado.anticipoPendiente, isFalse);
      expect(asegurado.saldoPorPagar, const Precio.centavos(515));
      expect(asegurado.puedeAbonar, isTrue);

      final enRevision = pedido({
        'estadoAnticipo': 'EN_REVISION',
        'totalEnRevision': '2.00',
        'maximoPermitido': '8.31',
      });
      expect(enRevision.anticipoPendiente, isTrue);
      expect(enRevision.saldoPorPagar, isNull);

      final pagado = pedido({
        'anticipoConfirmado': true,
        'saldoPendiente': '0.00',
        'maximoPermitido': '0.00',
      });
      expect(pagado.saldoPorPagar, isNull);
      expect(pagado.puedeAbonar, isFalse);

      final cancelado = pedido({
        'anticipoConfirmado': true,
        'saldoPendiente': '5.15',
        'maximoPermitido': '5.15',
      }, estado: 'CANCELADO');
      expect(cancelado.saldoPorPagar, isNull);
      expect(cancelado.puedeAbonar, isFalse);
    });
  });

  group('validaciones del formulario', () {
    final ahora = DateTime(2026, 12, 14, 10);

    test('referencia obligatoria con 4–30 letras o números', () {
      expect(
        ValidacionesPago.referencia(''),
        ValidacionesPago.mensajeSinReferencia,
      );
      expect(
        ValidacionesPago.referencia('a-1'),
        ValidacionesPago.mensajeReferencia,
      );
      expect(
        ValidacionesPago.referencia('12#45'),
        ValidacionesPago.mensajeReferencia,
      );
      expect(ValidacionesPago.referencia('ab-12 34'), isNull);
    });

    test('fecha obligatoria, no futura y de hasta un año atrás', () {
      expect(
        ValidacionesPago.fecha(null, ahora),
        ValidacionesPago.mensajeSinFecha,
      );
      expect(
        ValidacionesPago.fecha(DateTime(2026, 12, 15), ahora),
        ValidacionesPago.mensajeFechaFutura,
      );
      expect(
        ValidacionesPago.fecha(DateTime(2025, 12, 13), ahora),
        ValidacionesPago.mensajeFechaAntigua,
      );
      expect(ValidacionesPago.fecha(DateTime(2026, 12, 14, 23), ahora), isNull);
      expect(ValidacionesPago.fecha(DateTime(2025, 12, 14), ahora), isNull);
    });

    test('monto: obligatorio, punto decimal, 2 decimales, > 0 y ≤ máximo', () {
      const maximo = Precio.centavos(2480);
      expect(
        ValidacionesPago.monto(' ', maximo),
        ValidacionesPago.mensajeSinMonto,
      );
      expect(
        ValidacionesPago.monto('12,50', maximo),
        ValidacionesPago.mensajeComaMonto,
      );
      expect(
        ValidacionesPago.monto('1.234', maximo),
        ValidacionesPago.mensajeFormatoMonto,
      );
      expect(
        ValidacionesPago.monto('-1', maximo),
        ValidacionesPago.mensajeFormatoMonto,
      );
      expect(
        ValidacionesPago.monto('0.00', maximo),
        ValidacionesPago.mensajeMontoCero,
      );
      expect(
        ValidacionesPago.monto('24.81', maximo),
        ValidacionesPago.mensajeTope(maximo),
      );
      expect(ValidacionesPago.mensajeTope(maximo), contains(r'$ 24,80'));
      expect(ValidacionesPago.monto('24.80', maximo), isNull);
      expect(ValidacionesPago.monto('5', maximo), isNull);
      expect(
        ValidacionesPago.textoParcial(maximo),
        'Se registrará como abono parcial: tu pedido se asegura al completar '
        r'$ 24,80 confirmados.',
      );
    });

    test('tamaño máximo y valores de los enums', () {
      expect(ValidacionesPago.maximoBytes, 10 * 1024 * 1024);
      expect(ValidacionesPago.mensajeTamano('a.jpg'), contains('10 MB'));
      expect(EstadoSaldo.desdeApi('PAGADO'), EstadoSaldo.pagado);
      expect(TipoCuenta.desdeApi('CORRIENTE').etiqueta, 'Corriente');
      expect(TipoPago.desdeApi('SALDO').etiqueta, 'Saldo');
      expect(MetodoPago.desdeApi('EFECTIVO').etiqueta, 'Efectivo');
      expect(() => EstadoPago.desdeApi('X'), throwsFormatException);
    });
  });
}
