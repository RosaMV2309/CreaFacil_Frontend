// Pruebas de contrato: leen con los modelos reales de la app los JSON de
// `test/fixtures/api/`, que copian la forma real de la API (datos inventados).
import 'dart:convert';
import 'dart:io';

import 'package:creafacil_app/features/cotizacion/data/mis_cotizaciones_repository_impl.dart';
import 'package:creafacil_app/features/pagos/data/pagos_repository_impl.dart';
import 'package:creafacil_app/features/pagos/domain/pago.dart';
import 'package:creafacil_app/features/pedidos/data/pedidos_repository_impl.dart';
import 'package:creafacil_app/features/pedidos/domain/pedido.dart';
import 'package:creafacil_app/features/solicitudes/data/solicitudes_repository_impl.dart';
import 'package:creafacil_app/features/solicitudes/domain/solicitud.dart';
import 'package:flutter_test/flutter_test.dart';

Object? fixture(String nombre) => jsonDecode(
  File('test/fixtures/api/$nombre').readAsStringSync(encoding: utf8),
);

Precio precio(String texto) => Precio.desdeApi(texto);

void main() {
  group('pedidos', () {
    test('GET /pedidos: lista con el bloque «pagos» de booleanos', () {
      final pagina = PedidoModelo.pagina(fixture('pedidos_lista.json'));
      expect(pagina.total, 2);
      expect(pagina.hayMas, isFalse);
      final [primero, segundo] = pagina.datos;
      expect(primero.id, 'ped-ejemplo-1');
      expect(primero.estado, EstadoPedido.pendiente);
      expect(primero.precioAcordado, precio('25.00'));
      expect(primero.fechaInicio, DateTime(2027, 1, 10));
      expect(primero.fechaEntregaPrevista, DateTime(2027, 1, 15));
      expect(primero.duracionEstimadaDias, 6);
      expect(primero.solicitudId, isNull);
      expect(primero.entregadoEn, isNull);
      expect(primero.anticipoVenceEn, isNull);
      expect(primero.anticipoPendiente, isTrue);
      final pagos = primero.pagos!;
      expect(pagos.porcentajeAnticipo, 50);
      expect(pagos.anticipo, precio('12.50'));
      expect(pagos.saldo, precio('12.50'));
      expect(pagos.totalPagado, precio('0.00'));
      expect(pagos.anticipoConfirmado, isFalse);
      expect(pagos.saldoPagado, isFalse);
      expect(pagos.estadoSaldo, EstadoSaldo.pendiente);
      expect(pagos.minimo, precio('12.50'));
      expect(pagos.totalEnRevision, precio('0.00'));
      expect(pagos.saldoPendiente, precio('25.00'));
      expect(pagos.maximoPermitido, precio('25.00'));
      expect(pagos.faltaParaMinimo, precio('12.50'));
      expect(primero.saldoPorPagar, isNull);

      expect(segundo.estado, EstadoPedido.enProceso);
      expect(segundo.saldoPorPagar, precio('12.50'));
      expect(segundo.puedeAbonar, isTrue);
      expect(segundo.duracionEstimadaDias, isNull);
      expect(segundo.cotizacionId, isNull);
      expect(segundo.solicitudId, 'sol-ejemplo-2');
      expect(segundo.ocupaAgenda, isTrue);
      expect(segundo.anticipoVenceEn, isNotNull);
      expect(segundo.pagos!.estadoAnticipo, EstadoAnticipo.confirmado);
      expect(segundo.pagos!.anticipoConfirmado, isTrue);
      expect(segundo.anticipoPendiente, isFalse);
    });

    test('GET /pedidos/:id: historial con varios cambios', () {
      final pedido = PedidoModelo.pedido(fixture('pedido_detalle.json'));
      expect(pedido.estado, EstadoPedido.listo);
      expect(pedido.servicioNombre, '[newman] Servicio 1');
      expect(pedido.historial, hasLength(3));
      final [inicial, enProceso, listo] = pedido.historial;
      expect(inicial.estadoAnterior, isNull);
      expect(inicial.estadoNuevo, EstadoPedido.pendiente);
      expect(inicial.comentario, isNull);
      expect(enProceso.estadoAnterior, EstadoPedido.pendiente);
      expect(enProceso.estadoNuevo, EstadoPedido.enProceso);
      expect(enProceso.comentario, '[newman] Comenzamos');
      expect(enProceso.fecha, DateTime.utc(2026, 12, 17, 10).toLocal());
      expect(listo.estadoNuevo, EstadoPedido.listo);
      final pagos = pedido.pagos!;
      expect(pagos.totalPagado, precio('15.00'));
      expect(pagos.totalEnRevision, precio('4.00'));
      expect(pagos.saldoPendiente, precio('10.00'));
      expect(pagos.maximoPermitido, precio('6.00'));
      expect(pagos.faltaParaMinimo, precio('0.00'));
      expect(pedido.saldoPorPagar, precio('10.00'));
    });

    test('servidor anterior: bloque «pagos» sin los campos de abonos', () {
      final json = fixture('pedido_detalle.json')! as Map<String, Object?>;
      final pagos = {...json['pagos']! as Map<String, Object?>}
        ..removeWhere(
          (clave, _) => const {
            'minimo',
            'totalEnRevision',
            'saldoPendiente',
            'maximoPermitido',
            'faltaParaMinimo',
          }.contains(clave),
        );
      final pedido = PedidoModelo.pedido({...json, 'pagos': pagos});
      expect(pedido.pagos!.minimo, precio('12.50'));
      expect(pedido.pagos!.maximoPermitido, isNull);
      expect(pedido.saldoPorPagar, isNull);
      expect(pedido.anticipoPendiente, isFalse);
    });
  });

  group('pagos', () {
    test('GET /pedidos/:id/pago con cuenta y pagos de cada estado', () {
      final pago = PagosModelo.pagoPedido(fixture('pedido_pago.json'));
      expect(pago.pedidoId, 'ped-ejemplo-1');
      expect(pago.estadoPedido, 'PENDIENTE');
      expect(pago.precioAcordado, precio('25.00'));
      expect(pago.resumen.estadoAnticipo, EstadoAnticipo.enRevision);
      expect(pago.resumen.anticipoConfirmado, isFalse);
      expect(pago.resumen.totalPagado, precio('5.00'));
      expect(pago.resumen.minimo, precio('12.50'));
      expect(pago.resumen.totalEnRevision, precio('12.50'));
      expect(pago.resumen.saldoPendiente, precio('20.00'));
      expect(pago.resumen.maximoPermitido, precio('7.50'));
      expect(pago.resumen.faltaParaMinimo, precio('7.50'));
      // Lo en revisión ya cubre lo que falta para el mínimo.
      expect(pago.resumen.montoParaMinimo, isNull);
      expect(pago.puedeSubirComprobante, isTrue);
      expect(pago.plazoAnticipoHoras, 48);
      expect(pago.anticipoVenceEn, isNotNull);
      expect(pago.politicaDevolucion, '[newman] Política de ejemplo');
      expect(pago.mensajeCuenta, isNull);
      final cuenta = pago.cuenta!;
      expect(cuenta.tipoCuenta, TipoCuenta.ahorros);
      expect(cuenta.numeroCuenta, '0000000000');
      expect(cuenta.cedulaTitular, '1700000001');

      final [rechazado, enRevision, confirmado, abono] = pago.pagos;
      expect(abono.tipo, TipoPago.abono);
      expect(abono.monto, precio('3.00'));
      expect(abono.estado, EstadoPago.confirmado);
      expect(abono.tieneComprobante, isTrue);
      expect(rechazado.estado, EstadoPago.rechazado);
      expect(rechazado.motivoRechazo, '[newman] El comprobante no se lee.');
      expect(rechazado.revisadoEn, isNotNull);
      expect(rechazado.fechaPago, DateTime(2026, 12, 14));
      expect(rechazado.monto, precio('12.50'));
      expect(enRevision.estado, EstadoPago.pendienteRevision);
      expect(enRevision.tipo, TipoPago.anticipo);
      expect(enRevision.metodo, MetodoPago.transferencia);
      expect(enRevision.referencia, 'REF0002');
      expect(enRevision.tieneComprobante, isTrue);
      expect(enRevision.revisadoEn, isNull);
      expect(confirmado.estado, EstadoPago.confirmado);
      expect(confirmado.tipo, TipoPago.saldo);
      expect(confirmado.metodo, MetodoPago.efectivo);
      expect(confirmado.referencia, isNull);
      expect(confirmado.tieneComprobante, isFalse);
    });

    test('sin cuenta configurada: cuenta null y mensajeCuenta', () {
      final pago = PagosModelo.pagoPedido(
        fixture('pedido_pago_sin_cuenta.json'),
      );
      expect(pago.cuenta, isNull);
      expect(pago.mensajeCuenta, contains('no están disponibles'));
      expect(pago.puedeSubirComprobante, isTrue);
      expect(pago.resumen.montoParaMinimo, precio('12.50'));
      expect(pago.plazoAnticipoHoras, isNull);
      expect(pago.politicaDevolucion, isNull);
      expect(pago.pagos, isEmpty);
    });

    test('anticipo y saldo NO_APLICA: booleanos en true', () {
      final pago = PagosModelo.pagoPedido(
        fixture('pedido_pago_no_aplica.json'),
      );
      expect(pago.resumen.estadoAnticipo, EstadoAnticipo.noAplica);
      expect(pago.resumen.estadoSaldo, EstadoSaldo.noAplica);
      expect(pago.resumen.anticipoConfirmado, isTrue);
      expect(pago.resumen.saldoPagado, isTrue);
      expect(pago.resumen.anticipo, precio('0.00'));
      expect(pago.resumen.maximoPermitido, precio('0.00'));
      expect(pago.resumen.quedaPorAbonar, isFalse);
      expect(pago.cuenta, isNull);
      expect(pago.mensajeCuenta, isNull);
    });

    test('enlace del comprobante, con y sin url', () {
      final enlace = PagosModelo.enlace(fixture('comprobante_enlace.json'));
      expect(enlace.url, startsWith('https://archivos.ejemplo.invalid/'));
      expect(enlace.caducaEn, isNotNull);
      final sinUrl = PagosModelo.enlace(
        fixture('comprobante_enlace_sin_url.json'),
      );
      expect(sinUrl.url, isNull);
      expect(sinUrl.caducaEn, isNull);
    });
  });

  group('solicitudes', () {
    test('GET /solicitudes: cotización y pedido anidados', () {
      final pagina = SolicitudModelo.pagina(fixture('solicitudes_lista.json'));
      expect(pagina.total, 2);
      final [primera, segunda] = pagina.datos;
      expect(primera.estado, EstadoCotizacion.pendiente);
      expect(primera.fechaDeseada, DateTime(2027, 1, 20));
      expect(primera.origenCotizacion, OrigenCotizacion.calculada);
      expect(primera.pedido, isNull);
      expect(primera.cotizacion!.esEstimada, isTrue);
      expect(primera.cotizacion!.precioFinal, isNull);
      expect(segunda.origenCotizacion, OrigenCotizacion.manual);
      expect(segunda.totalImagenes, 2);
      expect(segunda.pedido!.id, 'ped-ejemplo-2');
      expect(segunda.pedido!.estado, EstadoPedido.enProceso);
      expect(segunda.cotizacion!.precioFinal, precio('16.00'));
    });

    test('GET /solicitudes/:id: imágenes ordenadas, con url o sin ella', () {
      final solicitud = SolicitudModelo.solicitud(
        fixture('solicitud_detalle.json'),
      );
      expect(solicitud.servicioId, 'srv-ejemplo-1');
      expect(solicitud.totalImagenes, 2);
      final [primera, segunda] = solicitud.imagenes;
      expect(primera.id, 'img-ejemplo-1');
      expect(primera.orden, 0);
      expect(primera.url, isNotNull);
      expect(primera.caducaEn, isNotNull);
      expect(segunda.url, isNull);
      expect(segunda.caducaEn, isNull);
      expect(solicitud.cotizacion!.id, 'cot-ejemplo-1');
    });
  });

  group('cotizaciones', () {
    test('GET /cotizaciones: medidas como texto y nulos', () {
      final pagina = MisCotizacionesModelo.pagina(
        fixture('cotizaciones_lista.json'),
      );
      expect(pagina.total, 2);
      final [pendiente, aceptada] = pagina.datos;
      expect(pendiente.estado, EstadoCotizacion.pendiente);
      expect(pendiente.esEstimada, isTrue);
      expect(pendiente.valorEstimado, precio('15.71'));
      expect(pendiente.precioFinal, isNull);
      expect(pendiente.anchoCm, isNull);
      expect(pendiente.enviadaEn, isNull);
      expect(aceptada.estado, EstadoCotizacion.aceptada);
      expect(aceptada.complejidad, Complejidad.media);
      expect(aceptada.cantidad, 1);
      expect(aceptada.anchoCm, '50.00');
      expect(aceptada.altoCm, '40.00');
      expect(aceptada.esEstimada, isFalse);
      expect(aceptada.precioFinal, precio('19.88'));
      expect(aceptada.observacionesAdmin, '[newman] Observación');
      expect(aceptada.respondidaEn, isNotNull);
    });

    test('GET /cotizaciones/:id', () {
      final cotizacion = MisCotizacionesModelo.cotizacion(
        fixture('cotizacion_detalle.json'),
      );
      expect(cotizacion.id, 'cot-ejemplo-1');
      expect(cotizacion.servicioNombre, '[newman] Servicio 1');
      expect(cotizacion.complejidad, Complejidad.baja);
      expect(cotizacion.cantidad, 5);
      expect(
        cotizacion.creadaEn,
        DateTime.utc(2026, 12, 15, 13, 51, 55, 463).toLocal(),
      );
    });
  });
}
