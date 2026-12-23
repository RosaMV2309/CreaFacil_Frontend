import 'package:dio/dio.dart';

import '../../../core/network/red.dart';
import '../../pedidos/data/pedidos_repository_impl.dart';
import '../domain/pago.dart';

/// Pagos de la clienta (`/pedidos/:id/pago…`) [RN-02][RN-05].
class PagosRepositoryImpl implements PagosRepository {
  const PagosRepositoryImpl(this._api);

  final ApiClient _api;

  static const campoComprobante = 'comprobante';

  static String _ruta(String pedidoId) =>
      '/pedidos/${Uri.encodeComponent(pedidoId)}';

  /// Cuerpo multipart: `referencia`, `fechaPago`, `monto` («x.xx», si se
  /// indica) y la imagen en «comprobante». El servidor comprueba el tope.
  static FormData formulario(DatosComprobante datos) => FormData()
    ..fields.addAll([
      MapEntry('referencia', datos.referencia.trim()),
      MapEntry('fechaPago', datos.fechaApi),
      if (datos.monto case final monto?) MapEntry('monto', monto.textoApi),
    ])
    ..files.add(
      MapEntry(
        campoComprobante,
        MultipartFile.fromBytes(
          datos.comprobante.bytes,
          filename: datos.comprobante.nombre,
        ),
      ),
    );

  @override
  Future<PagoPedido> obtener(String pedidoId) async {
    final respuesta = await _api.get('${_ruta(pedidoId)}/pago');
    return leerRespuesta(() => PagosModelo.pagoPedido(respuesta.data));
  }

  @override
  Future<PagoPedido> subirComprobante(
    String pedidoId,
    DatosComprobante datos,
  ) async {
    final respuesta = await _api.post(
      '${_ruta(pedidoId)}/pagos',
      datos: formulario(datos),
    );
    return leerRespuesta(() => PagosModelo.pagoPedido(respuesta.data));
  }

  @override
  Future<EnlaceComprobante> enlaceComprobante(
    String pedidoId,
    String pagoId,
  ) async {
    final respuesta = await _api.get(
      '${_ruta(pedidoId)}/pagos/${Uri.encodeComponent(pagoId)}/comprobante',
    );
    return leerRespuesta(() => PagosModelo.enlace(respuesta.data));
  }
}

/// Lectura de las vistas de cliente de `pagos.service.ts`.
abstract final class PagosModelo {
  static int _entero(Object? v) =>
      v is int ? v : throw FormatException('Entero no válido: $v');

  static bool _booleano(Object? v) =>
      v is bool ? v : throw FormatException('Booleano no válido: $v');

  static String _textoObligatorio(Object? v) => v is String && v.isNotEmpty
      ? v
      : throw FormatException('Texto no válido: $v');

  static Precio? _precioOpcional(Object? v) =>
      v == null ? null : Precio.desdeApi(v);

  /// Bloque `pagos` (o `null` si no viene). Los campos de abonos (4.8a) se
  /// leen si vienen; con un servidor anterior quedan en `null` y el mínimo
  /// es el anticipo.
  static ResumenPagos? resumen(Object? json) {
    if (json is! Map) {
      return null;
    }
    return ResumenPagos(
      minimo: _precioOpcional(json['minimo']),
      totalEnRevision: _precioOpcional(json['totalEnRevision']),
      saldoPendiente: _precioOpcional(json['saldoPendiente']),
      maximoPermitido: _precioOpcional(json['maximoPermitido']),
      faltaParaMinimo: _precioOpcional(json['faltaParaMinimo']),
      porcentajeAnticipo: _entero(json['porcentajeAnticipo']),
      anticipo: Precio.desdeApi(json['anticipo']),
      saldo: Precio.desdeApi(json['saldo']),
      estadoAnticipo: EstadoAnticipo.desdeApi(json['estadoAnticipo']),
      estadoSaldo: EstadoSaldo.desdeApi(json['estadoSaldo']),
      anticipoConfirmado: _booleano(json['anticipoConfirmado']),
      saldoPagado: _booleano(json['saldoPagado']),
      totalPagado: Precio.desdeApi(json['totalPagado']),
    );
  }

  static PagoPedido pagoPedido(Object? json) {
    if (json is! Map) {
      throw const FormatException('Faltan los datos de pago.');
    }
    final cuenta = json['cuenta'];
    final pagos = json['pagosRegistrados'];
    final plazo = json['plazoAnticipoHoras'];
    return PagoPedido(
      pedidoId: _textoObligatorio(json['pedidoId']),
      estadoPedido: _textoObligatorio(json['estadoPedido']),
      precioAcordado: Precio.desdeApi(json['precioAcordado']),
      resumen: resumen(json)!,
      ocupaAgenda: json['ocupaAgenda'] == true,
      plazoAnticipoHoras: plazo is int ? plazo : null,
      anticipoVenceEn: PedidoModelo.instante(json['anticipoVenceEn']),
      anticipoVencido: json['anticipoVencido'] == true,
      politicaDevolucion: PedidoModelo.texto(json['politicaDevolucion']),
      puedeSubirComprobante: json['puedeSubirComprobante'] == true,
      cuenta: cuenta is Map ? _cuenta(cuenta) : null,
      mensajeCuenta: PedidoModelo.texto(json['mensajeCuenta']),
      pagos: pagos is List ? [for (final p in pagos) _pago(p)] : const [],
    );
  }

  static CuentaBancaria _cuenta(Map<dynamic, dynamic> json) => CuentaBancaria(
    banco: _textoObligatorio(json['banco']),
    tipoCuenta: TipoCuenta.desdeApi(json['tipoCuenta']),
    numeroCuenta: _textoObligatorio(json['numeroCuenta']),
    titular: _textoObligatorio(json['titular']),
    cedulaTitular: _textoObligatorio(json['cedulaTitular']),
  );

  static PagoRegistrado _pago(Object? json) {
    if (json is! Map || json['id'] is! String) {
      throw const FormatException('Pago no válido.');
    }
    return PagoRegistrado(
      id: json['id'] as String,
      tipo: TipoPago.desdeApi(json['tipo']),
      metodo: MetodoPago.desdeApi(json['metodo']),
      monto: Precio.desdeApi(json['monto']),
      estado: EstadoPago.desdeApi(json['estado']),
      referencia: PedidoModelo.texto(json['referencia']),
      fechaPago: PedidoModelo.dia(json['fechaPago']),
      motivoRechazo: PedidoModelo.texto(json['motivoRechazo']),
      tieneComprobante: json['tieneComprobante'] == true,
      creadoEn: PedidoModelo.instante(json['creadoEn']) ?? DateTime.now(),
      revisadoEn: PedidoModelo.instante(json['revisadoEn']),
    );
  }

  static EnlaceComprobante enlace(Object? json) {
    if (json is! Map) {
      throw const FormatException('Falta el enlace.');
    }
    return EnlaceComprobante(
      url: PedidoModelo.texto(json['url']),
      caducaEn: PedidoModelo.instante(json['caducaEn']),
    );
  }
}
