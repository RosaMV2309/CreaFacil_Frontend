import '../domain/catalogo.dart';
import 'url_foto.dart';

/// Lectura del JSON de `GET /catalogo` [RF-03].
///
/// Formato del backend:
/// `{categorias: [{id, nombre, descripcion|null, servicios: [{id, nombre,
/// portadaUrl|null, precioReferencial: {desde: "120.50", esReferencial: true}
/// | null}]}]}`.
///
/// Lanza [FormatException] si la respuesta no tiene ese formato.
abstract final class CatalogoModelo {
  static List<CategoriaCatalogo> categorias(
    Object? json, {
    required String apiUrl,
  }) {
    final lista = json is Map ? json['categorias'] : null;
    if (lista is! List) {
      throw const FormatException('Falta la lista de categorías.');
    }
    return [for (final c in lista) categoria(c, apiUrl: apiUrl)];
  }

  static CategoriaCatalogo categoria(Object? json, {required String apiUrl}) {
    if (json is! Map) {
      throw const FormatException('Categoría no válida.');
    }
    final servicios = json['servicios'];
    if (servicios is! List) {
      throw const FormatException('Faltan los servicios de la categoría.');
    }
    return CategoriaCatalogo(
      id: _texto(json, 'id'),
      nombre: _texto(json, 'nombre'),
      descripcion: _textoOpcional(json, 'descripcion'),
      servicios: [for (final s in servicios) servicio(s, apiUrl: apiUrl)],
    );
  }

  static ServicioCatalogo servicio(Object? json, {required String apiUrl}) {
    if (json is! Map) {
      throw const FormatException('Servicio no válido.');
    }
    final portada = _textoOpcional(json, 'portadaUrl');
    final precio = json['precioReferencial'];
    return ServicioCatalogo(
      id: _texto(json, 'id'),
      nombre: _texto(json, 'nombre'),
      portadaUrl: portada == null ? null : normalizarUrlFoto(portada, apiUrl),
      precioDesde: precio == null
          ? null
          : Precio.desdeApi(precio is Map ? precio['desde'] : precio),
    );
  }

  static String _texto(Map<dynamic, dynamic> json, String clave) {
    final valor = json[clave];
    if (valor is! String || valor.isEmpty) {
      throw FormatException('Falta el campo $clave.');
    }
    return valor;
  }

  static String? _textoOpcional(Map<dynamic, dynamic> json, String clave) {
    final valor = json[clave];
    return valor is String && valor.trim().isNotEmpty ? valor : null;
  }
}
