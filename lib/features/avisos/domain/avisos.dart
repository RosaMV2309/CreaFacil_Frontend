/// Avisos dentro de la app del cliente (`/notificaciones`) [RF-20][RN-05].
library;

/// Tipo de aviso. Los que la app no conoce se leen como [otro] para no
/// romper si el servidor añade tipos nuevos.
enum TipoAviso {
  cotizacionDisponible('COTIZACION_DISPONIBLE'),
  pedidoAceptado('PEDIDO_ACEPTADO'),
  cambioEstadoPedido('CAMBIO_ESTADO_PEDIDO'),
  entregaProxima('ENTREGA_PROXIMA'),
  abonoConfirmado('ABONO_CONFIRMADO'),
  abonoRechazado('ABONO_RECHAZADO'),
  otro('OTRO');

  const TipoAviso(this.valorApi);

  final String valorApi;

  static TipoAviso desdeApi(Object? valor) => TipoAviso.values.firstWhere(
    (t) => t.valorApi == valor && t != otro,
    orElse: () => otro,
  );
}

/// Pantalla a la que lleva un aviso.
enum TipoDestinoAviso { cotizacion, pedido }

class DestinoAviso {
  const DestinoAviso({required this.tipo, required this.id});

  final TipoDestinoAviso tipo;
  final String id;
}

class Aviso {
  const Aviso({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    required this.leida,
    required this.creadaEn,
    this.leidaEn,
    this.referenciaId,
    this.destino,
  });

  final String id;
  final TipoAviso tipo;
  final String titulo;
  final String mensaje;
  final bool leida;
  final DateTime? leidaEn;
  final String? referenciaId;

  /// `null`: el aviso no abre ninguna pantalla.
  final DestinoAviso? destino;
  final DateTime creadaEn;

  /// El mismo aviso marcado como leído.
  Aviso comoLeido([DateTime? cuando]) => Aviso(
    id: id,
    tipo: tipo,
    titulo: titulo,
    mensaje: mensaje,
    leida: true,
    leidaEn: leidaEn ?? cuando ?? DateTime.now(),
    referenciaId: referenciaId,
    destino: destino,
    creadaEn: creadaEn,
  );
}

class PaginaAvisos {
  const PaginaAvisos({
    required this.datos,
    required this.pagina,
    required this.totalPaginas,
    required this.total,
    required this.noLeidas,
  });

  final List<Aviso> datos;
  final int pagina;
  final int totalPaginas;
  final int total;
  final int noLeidas;

  bool get hayMas => pagina < totalPaginas;
}

/// Resultado de marcar un aviso como leído.
class AvisoMarcado {
  const AvisoMarcado({required this.aviso, required this.noLeidas});

  final Aviso aviso;
  final int noLeidas;
}

/// Contrato de los avisos del cliente (solo los suyos, RN-05).
abstract interface class AvisosRepository {
  /// `GET /notificaciones?soloNoLeidas&pagina&porPagina`.
  Future<PaginaAvisos> listar({
    required int pagina,
    int porPagina,
    bool soloNoLeidas,
  });

  /// `GET /notificaciones/contador` → número de no leídos.
  Future<int> contador();

  /// `PATCH /notificaciones/:id/leida`.
  Future<AvisoMarcado> marcarLeido(String id);

  /// `PATCH /notificaciones/leidas` → número de avisos marcados.
  Future<int> marcarTodos();
}
