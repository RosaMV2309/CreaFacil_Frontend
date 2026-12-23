import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/avisos/domain/avisos.dart';
import 'package:creafacil_app/features/avisos/presentation/avisos_providers.dart';
import 'package:flutter_riverpod/misc.dart';

import 'sesion_falsa.dart';

/// Aviso de prueba (datos inventados).
Aviso avisoPrueba({
  String id = 'av-1',
  TipoAviso tipo = TipoAviso.cotizacionDisponible,
  String titulo = 'Tu cotización está lista',
  String mensaje = r'Valor estimado $ 25,00 (precio por confirmar).',
  bool leida = false,
  DestinoAviso? destino = const DestinoAviso(
    tipo: TipoDestinoAviso.cotizacion,
    id: 'cot-1',
  ),
  DateTime? creadaEn,
}) => Aviso(
  id: id,
  tipo: tipo,
  titulo: titulo,
  mensaje: mensaje,
  leida: leida,
  leidaEn: leida ? DateTime(2026, 12, 20, 10) : null,
  destino: destino,
  referenciaId: destino?.id,
  creadaEn: creadaEn ?? DateTime(2026, 12, 20, 9, 30),
);

/// Repositorio de avisos en memoria: filtra y pagina como el servidor.
class RepositorioAvisosFalso implements AvisosRepository {
  RepositorioAvisosFalso([List<Aviso>? iniciales]) : avisos = [...?iniciales];

  final List<Aviso> avisos;
  final llamadas = <String>[];

  /// Error de todas las llamadas (por ejemplo, 404 de un servidor anterior).
  ApiException? error;

  /// Error solo al marcar (uno o todos).
  ApiException? errorMarcar;
  int? paginaConError;

  int get _noLeidas => avisos.where((a) => !a.leida).length;

  void _fallar() {
    if (error != null) {
      throw error!;
    }
  }

  @override
  Future<PaginaAvisos> listar({
    required int pagina,
    int porPagina = 20,
    bool soloNoLeidas = false,
  }) async {
    llamadas.add('listar:$pagina:$soloNoLeidas');
    _fallar();
    if (paginaConError == pagina) {
      throw errorApi(500, 'ERROR_INTERNO', 'Error interno del servidor.');
    }
    final filtrados = avisos.where((a) => !soloNoLeidas || !a.leida).toList();
    return PaginaAvisos(
      datos: filtrados.skip((pagina - 1) * porPagina).take(porPagina).toList(),
      pagina: pagina,
      total: filtrados.length,
      totalPaginas: (filtrados.length / porPagina).ceil(),
      noLeidas: _noLeidas,
    );
  }

  @override
  Future<int> contador() async {
    llamadas.add('contador');
    _fallar();
    return _noLeidas;
  }

  @override
  Future<AvisoMarcado> marcarLeido(String id) async {
    llamadas.add('marcar:$id');
    _fallar();
    if (errorMarcar != null) {
      throw errorMarcar!;
    }
    final i = avisos.indexWhere((a) => a.id == id);
    if (i < 0) {
      throw errorApi(404, 'NO_ENCONTRADO', 'La notificación no existe.');
    }
    avisos[i] = avisos[i].comoLeido(DateTime(2026, 12, 21, 8));
    return AvisoMarcado(aviso: avisos[i], noLeidas: _noLeidas);
  }

  @override
  Future<int> marcarTodos() async {
    llamadas.add('marcarTodos');
    _fallar();
    if (errorMarcar != null) {
      throw errorMarcar!;
    }
    final marcadas = _noLeidas;
    for (var i = 0; i < avisos.length; i++) {
      avisos[i] = avisos[i].comoLeido();
    }
    return marcadas;
  }
}

List<Override> avisosSimulados(RepositorioAvisosFalso repositorio) => [
  avisosRepositoryProvider.overrideWithValue(repositorio),
];
