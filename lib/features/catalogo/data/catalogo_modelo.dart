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

  /// Lectura de `GET /catalogo/servicios/:id` [RF-04]:
  /// `{servicio: {id, nombre, categoria: {id, nombre}, descripcion|null,
  /// dimensionesOrientativas|null, observaciones|null,
  /// materialesHabituales: [string], fotos: [{url}],
  /// precioReferencial: {desde, esReferencial} | null, cotizable: bool,
  /// materialesCotizables?: [{id, nombre}]}}`.
  static FichaServicio ficha(Object? json, {required String apiUrl}) {
    final servicio = json is Map ? json['servicio'] : null;
    if (servicio is! Map) {
      throw const FormatException('Falta el servicio.');
    }
    final categoria = servicio['categoria'];
    if (categoria is! Map) {
      throw const FormatException('Falta la categoría del servicio.');
    }
    final materiales = servicio['materialesHabituales'] ?? const <Object?>[];
    final fotos = servicio['fotos'] ?? const <Object?>[];
    if (materiales is! List || fotos is! List) {
      throw const FormatException('Materiales o fotos no válidos.');
    }
    final precio = servicio['precioReferencial'];
    return FichaServicio(
      id: _texto(servicio, 'id'),
      nombre: _texto(servicio, 'nombre'),
      categoriaId: _texto(categoria, 'id'),
      categoriaNombre: _texto(categoria, 'nombre'),
      descripcion: _textoOpcional(servicio, 'descripcion'),
      dimensionesOrientativas: _textoOpcional(
        servicio,
        'dimensionesOrientativas',
      ),
      observaciones: _textoOpcional(servicio, 'observaciones'),
      materialesHabituales: [
        for (final m in materiales)
          if (m is String && m.trim().isNotEmpty) m,
      ],
      fotos: [
        for (final f in fotos)
          normalizarUrlFoto(
            f is Map ? _texto(f, 'url') : throw const FormatException('Foto.'),
            apiUrl,
          ),
      ],
      precioDesde: precio == null
          ? null
          : Precio.desdeApi(precio is Map ? precio['desde'] : precio),
      cotizable: servicio['cotizable'] == true,
      materialesCotizables: _materialesCotizables(
        servicio['materialesCotizables'],
      ),
    );
  }

  /// `materialesCotizables: [{id, nombre}]` (opcional: `null` si falta).
  static List<MaterialCotizable>? _materialesCotizables(Object? json) {
    if (json == null) {
      return null;
    }
    if (json is! List) {
      throw const FormatException('Materiales cotizables no válidos.');
    }
    return [
      for (final m in json)
        m is Map
            ? MaterialCotizable(
                id: _texto(m, 'id'),
                nombre: _texto(m, 'nombre'),
              )
            : throw const FormatException('Material cotizable no válido.'),
    ];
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
