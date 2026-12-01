import 'precio.dart';

export 'precio.dart';

/// Servicio tal como se muestra en el catálogo público [RF-03].
///
/// Solo contiene lo que expone la API pública: nunca datos internos como el
/// estado, los costes o la mano de obra.
class ServicioCatalogo {
  const ServicioCatalogo({
    required this.id,
    required this.nombre,
    this.portadaUrl,
    this.precioDesde,
  });

  final String id;
  final String nombre;

  /// URL absoluta de la portada (la primera foto) o `null` si no tiene fotos.
  final String? portadaUrl;

  /// Precio referencial «desde» exacto (en céntimos, nunca `double`) o `null`
  /// si la administradora no lo ha configurado.
  final Precio? precioDesde;

  /// «Desde $ 120,50 (referencial)» o `null` si no hay precio (RN-01: el
  /// precio del catálogo nunca es definitivo).
  String? get textoPrecio => precioDesde == null
      ? null
      : 'Desde ${precioDesde!.formateado} (referencial)';

  /// Lo que anuncia el lector de pantalla al llegar a la tarjeta.
  String get descripcionAccesible =>
      textoPrecio == null ? nombre : '$nombre. $textoPrecio';
}

/// Categoría activa del catálogo con sus servicios visibles [RF-03].
class CategoriaCatalogo {
  const CategoriaCatalogo({
    required this.id,
    required this.nombre,
    required this.servicios,
    this.descripcion,
  });

  final String id;
  final String nombre;
  final String? descripcion;
  final List<ServicioCatalogo> servicios;
}

/// Filtro del catálogo: texto de búsqueda (`q`) y categoría elegida.
class FiltroCatalogo {
  const FiltroCatalogo({this.q = '', this.categoriaId});

  /// Longitud máxima de la búsqueda que admite el servidor.
  static const maximoBusqueda = 100;

  final String q;
  final String? categoriaId;

  /// Sin búsqueda ni categoría: se ve el catálogo completo.
  bool get vacio => q.isEmpty && categoriaId == null;

  @override
  bool operator ==(Object other) =>
      other is FiltroCatalogo &&
      other.q == q &&
      other.categoriaId == categoriaId;

  @override
  int get hashCode => Object.hash(q, categoriaId);
}

/// Contrato del acceso al catálogo público (`GET /catalogo`).
abstract interface class CatalogoRepository {
  /// Categorías con sus servicios. La búsqueda y el filtro los aplica el
  /// servidor; una lista vacía significa que no hay nada que mostrar.
  Future<List<CategoriaCatalogo>> obtener({String q = '', String? categoriaId});
}
