import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/pagos/domain/pago.dart';
import 'package:creafacil_app/features/pagos/presentation/pagos_providers.dart';
import 'package:flutter_riverpod/misc.dart';

import 'sesion_falsa.dart';

/// Resumen `pagos` de prueba (montos como los daría el servidor).
ResumenPagos resumenPrueba({
  EstadoAnticipo anticipo = EstadoAnticipo.pendiente,
  EstadoSaldo saldo = EstadoSaldo.pendiente,
  int porcentaje = 50,
  int anticipoCentavos = 2480,
  int saldoCentavos = 2480,
  int totalCentavos = 0,
  int? enRevisionCentavos,
  int? maximoCentavos,
  int precioCentavos = 4960,

  /// Simula un servidor anterior a los abonos (sin los campos nuevos).
  bool servidorAnterior = false,
}) => ResumenPagos(
  minimo: servidorAnterior ? null : Precio.centavos(anticipoCentavos),
  totalEnRevision: servidorAnterior
      ? null
      : Precio.centavos(
          enRevisionCentavos ??
              (anticipo == EstadoAnticipo.enRevision ? anticipoCentavos : 0),
        ),
  saldoPendiente: servidorAnterior
      ? null
      : Precio.centavos(
          precioCentavos - totalCentavos < 0
              ? 0
              : precioCentavos - totalCentavos,
        ),
  maximoPermitido: servidorAnterior
      ? null
      : Precio.centavos(
          maximoCentavos ??
              _noNegativo(
                precioCentavos -
                    totalCentavos -
                    (enRevisionCentavos ??
                        (anticipo == EstadoAnticipo.enRevision
                            ? anticipoCentavos
                            : 0)),
              ),
        ),
  faltaParaMinimo: servidorAnterior
      ? null
      : Precio.centavos(_noNegativo(anticipoCentavos - totalCentavos)),
  porcentajeAnticipo: porcentaje,
  anticipo: Precio.centavos(anticipoCentavos),
  saldo: Precio.centavos(saldoCentavos),
  estadoAnticipo: anticipo,
  estadoSaldo: saldo,
  anticipoConfirmado:
      anticipo == EstadoAnticipo.confirmado ||
      anticipo == EstadoAnticipo.noAplica,
  saldoPagado: saldo == EstadoSaldo.pagado || saldo == EstadoSaldo.noAplica,
  totalPagado: Precio.centavos(totalCentavos),
);

int _noNegativo(int v) => v < 0 ? 0 : v;

/// Cuenta FICTICIA (nunca datos reales).
const cuentaFicticia = CuentaBancaria(
  banco: 'Banco Pichincha',
  tipoCuenta: TipoCuenta.ahorros,
  numeroCuenta: '0000000000',
  titular: '[newman] Titular de ejemplo',
  cedulaTitular: '1700000001',
);

PagoRegistrado pagoRegistradoPrueba({
  String id = 'pago-1',
  EstadoPago estado = EstadoPago.pendienteRevision,
  String? motivo,
  bool comprobante = true,
  TipoPago tipo = TipoPago.anticipo,
  int montoCentavos = 2480,
}) => PagoRegistrado(
  id: id,
  tipo: tipo,
  metodo: MetodoPago.transferencia,
  monto: Precio.centavos(montoCentavos),
  estado: estado,
  referencia: 'AB1234',
  fechaPago: DateTime(2026, 12, 12),
  motivoRechazo: motivo,
  tieneComprobante: comprobante,
  creadoEn: DateTime(2026, 12, 12, 10),
);

PagoPedido pagoPedidoPrueba({
  String pedidoId = 'ped-1',
  ResumenPagos? resumen,
  CuentaBancaria? cuenta = cuentaFicticia,
  String? mensajeCuenta,
  bool? puedeSubir,
  DateTime? venceEn,
  bool vencido = false,
  String? politica,
  List<PagoRegistrado> pagos = const [],
}) {
  final r = resumen ?? resumenPrueba();
  return PagoPedido(
    pedidoId: pedidoId,
    estadoPedido: 'PENDIENTE',
    precioAcordado: const Precio.centavos(4960),
    resumen: r,
    ocupaAgenda: r.estadoAnticipo == EstadoAnticipo.confirmado,
    anticipoVencido: vencido,
    anticipoVenceEn: venceEn,
    plazoAnticipoHoras: venceEn == null ? null : 48,
    politicaDevolucion: politica,
    puedeSubirComprobante:
        puedeSubir ?? r.estadoAnticipo == EstadoAnticipo.pendiente,
    cuenta: cuenta,
    mensajeCuenta: mensajeCuenta,
    pagos: pagos,
  );
}

/// Repositorio de pagos en memoria.
class RepositorioPagosFalso implements PagosRepository {
  RepositorioPagosFalso([this.vista]);

  PagoPedido? vista;
  final enviados = <DatosComprobante>[];
  final llamadas = <String>[];
  ApiException? error;
  ApiException? errorAlSubir;
  ApiException? errorEnlace;

  /// Simula `{ url: null, caducaEn: null }` (enlace no disponible).
  bool enlaceSinUrl = false;

  /// Vista que devolverá el servidor tras subir (por defecto, en revisión).
  PagoPedido? vistaTrasSubir;

  @override
  Future<PagoPedido> obtener(String pedidoId) async {
    llamadas.add('obtener:$pedidoId');
    if (error != null) {
      throw error!;
    }
    final v = vista;
    if (v == null || v.pedidoId != pedidoId) {
      throw errorApi(404, 'NO_ENCONTRADO', 'El pedido no existe.');
    }
    return v;
  }

  @override
  Future<PagoPedido> subirComprobante(
    String pedidoId,
    DatosComprobante datos,
  ) async {
    llamadas.add('subir:$pedidoId');
    enviados.add(datos);
    if (errorAlSubir != null) {
      throw errorAlSubir!;
    }
    vista =
        vistaTrasSubir ??
        pagoPedidoPrueba(
          pedidoId: pedidoId,
          resumen: resumenPrueba(anticipo: EstadoAnticipo.enRevision),
          pagos: [pagoRegistradoPrueba()],
        );
    return vista!;
  }

  @override
  Future<EnlaceComprobante> enlaceComprobante(
    String pedidoId,
    String pagoId,
  ) async {
    llamadas.add('enlace:$pagoId');
    if (errorEnlace != null) {
      throw errorEnlace!;
    }
    if (enlaceSinUrl) {
      return const EnlaceComprobante();
    }
    return EnlaceComprobante(
      url: 'https://archivos.ejemplo.invalid/comprobantes/$pagoId?firma=x',
      caducaEn: DateTime(2026, 12, 14, 10, 15),
    );
  }
}

List<Override> pagosSimulados(RepositorioPagosFalso repositorio) => [
  pagosRepositoryProvider.overrideWithValue(repositorio),
];
