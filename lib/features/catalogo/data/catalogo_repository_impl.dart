import '../../../core/network/red.dart';
import '../domain/catalogo.dart';
import 'catalogo_modelo.dart';

/// Catálogo público a través del [ApiClient] [RF-03][RNF-04].
///
/// La ruta es pública: no exige sesión. El [ApiClient] añade el token si la
/// clienta ha iniciado sesión y el servidor lo ignora en esta ruta, así que
/// el catálogo se ve igual con sesión y sin ella.
class CatalogoRepositoryImpl implements CatalogoRepository {
  CatalogoRepositoryImpl(this._api, {required this.apiUrl});

  static const ruta = '/catalogo';

  final ApiClient _api;

  /// URL de la API, para adaptar las URL de las fotos (ver `url_foto.dart`).
  final String apiUrl;

  @override
  Future<List<CategoriaCatalogo>> obtener({
    String q = '',
    String? categoriaId,
  }) async {
    final busqueda = q.trim();
    final consulta = <String, dynamic>{
      if (busqueda.isNotEmpty) 'q': busqueda,
      if (categoriaId != null && categoriaId.isNotEmpty)
        'categoriaId': categoriaId,
    };
    final respuesta = await _api.get(
      ruta,
      consulta: consulta.isEmpty ? null : consulta,
    );
    try {
      return CatalogoModelo.categorias(respuesta.data, apiUrl: apiUrl);
    } on FormatException {
      throw ApiException(
        tipo: TipoErrorApi.desconocido,
        codigo: 'RESPUESTA_INVALIDA',
        mensaje: 'La API respondió con un formato inesperado.',
        estadoHttp: respuesta.statusCode,
      );
    }
  }
}
