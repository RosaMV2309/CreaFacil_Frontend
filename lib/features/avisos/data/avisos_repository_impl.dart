import '../../../core/network/red.dart';
import '../../pedidos/data/pedidos_repository_impl.dart' show leerRespuesta;
import '../domain/avisos.dart';

/// Acceso a los avisos del cliente (`/notificaciones`, sesión de CLIENTE)
/// [RF-20][RN-05].
class AvisosRepositoryImpl implements AvisosRepository {
  const AvisosRepositoryImpl(this._api);

  final ApiClient _api;

  static const porPaginaDefecto = 20;

  @override
  Future<PaginaAvisos> listar({
    required int pagina,
    int porPagina = porPaginaDefecto,
    bool soloNoLeidas = false,
  }) async {
    final respuesta = await _api.get(
      '/notificaciones',
      consulta: {
        'soloNoLeidas': soloNoLeidas,
        'pagina': pagina,
        'porPagina': porPagina,
      },
    );
    return leerRespuesta(() => AvisosModelo.pagina(respuesta.data));
  }

  @override
  Future<int> contador() async {
    final respuesta = await _api.get('/notificaciones/contador');
    return leerRespuesta(() => AvisosModelo.noLeidas(respuesta.data));
  }

  @override
  Future<AvisoMarcado> marcarLeido(String id) async {
    final respuesta = await _api.patch(
      '/notificaciones/${Uri.encodeComponent(id)}/leida',
    );
    return leerRespuesta(() => AvisosModelo.marcado(respuesta.data));
  }

  @override
  Future<int> marcarTodos() async {
    final respuesta = await _api.patch('/notificaciones/leidas');
    return leerRespuesta(() {
      final json = respuesta.data;
      final marcadas = json is Map ? json['marcadas'] : null;
      if (marcadas is! int) {
        throw const FormatException('Falta «marcadas».');
      }
      return marcadas;
    });
  }
}

/// Lectura de las respuestas de `notificaciones.service.ts`.
abstract final class AvisosModelo {
  static PaginaAvisos pagina(Object? json) {
    if (json is! Map || json['datos'] is! List) {
      throw const FormatException('Falta la lista de avisos.');
    }
    final paginacion = json['paginacion'];
    final datos = (json['datos'] as List).map(aviso).toList();
    int entero(String clave, int defecto) {
      final valor = paginacion is Map ? paginacion[clave] : null;
      return valor is int ? valor : defecto;
    }

    final noLeidas = json['noLeidas'];
    return PaginaAvisos(
      datos: datos,
      pagina: entero('pagina', 1),
      totalPaginas: entero('totalPaginas', 1),
      total: entero('total', datos.length),
      noLeidas: noLeidas is int
          ? noLeidas
          : datos.where((a) => !a.leida).length,
    );
  }

  static int noLeidas(Object? json) {
    final valor = json is Map ? json['noLeidas'] : null;
    if (valor is! int || valor < 0) {
      throw const FormatException('Falta «noLeidas».');
    }
    return valor;
  }

  static AvisoMarcado marcado(Object? json) {
    if (json is! Map) {
      throw const FormatException('Falta la respuesta.');
    }
    return AvisoMarcado(
      aviso: aviso(json['notificacion']),
      noLeidas: noLeidas(json),
    );
  }

  static Aviso aviso(Object? json) {
    if (json is! Map) {
      throw const FormatException('Falta el aviso.');
    }
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Falta el id del aviso.');
    }
    final creada = _instante(json['creadaEn']);
    if (creada == null) {
      throw const FormatException('Falta la fecha del aviso.');
    }
    final titulo = json['titulo'];
    final mensaje = json['mensaje'];
    final referencia = json['referenciaId'];
    return Aviso(
      id: id,
      tipo: TipoAviso.desdeApi(json['tipo']),
      titulo: titulo is String && titulo.trim().isNotEmpty ? titulo : 'Aviso',
      mensaje: mensaje is String ? mensaje : '',
      leida: json['leida'] == true,
      leidaEn: _instante(json['leidaEn']),
      referenciaId: referencia is String ? referencia : null,
      destino: destino(json['destino']),
      creadaEn: creada,
    );
  }

  /// `{ tipo: 'COTIZACION' | 'PEDIDO', id }`; cualquier otra cosa → `null`.
  static DestinoAviso? destino(Object? json) {
    if (json is! Map) {
      return null;
    }
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      return null;
    }
    final tipo = switch (json['tipo']) {
      'COTIZACION' => TipoDestinoAviso.cotizacion,
      'PEDIDO' => TipoDestinoAviso.pedido,
      _ => null,
    };
    return tipo == null ? null : DestinoAviso(tipo: tipo, id: id);
  }

  static DateTime? _instante(Object? valor) =>
      valor is String ? DateTime.tryParse(valor)?.toLocal() : null;
}
