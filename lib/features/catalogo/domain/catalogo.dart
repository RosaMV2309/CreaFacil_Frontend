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
  String? get textoPrecio => textoPrecioReferencial(precioDesde);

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

/// «Desde $ 120,50 (referencial)» o `null` si no hay precio (RN-01).
String? textoPrecioReferencial(Precio? precio) =>
    precio == null ? null : 'Desde ${precio.formateado} (referencial)';

/// Ficha completa de un servicio del catálogo público [RF-04][RF-05].
///
/// Los campos opcionales son `null` (o listas vacías) cuando la
/// administradora no los ha rellenado: la ficha oculta esas secciones.
class FichaServicio {
  const FichaServicio({
    required this.id,
    required this.nombre,
    required this.categoriaId,
    required this.categoriaNombre,
    this.descripcion,
    this.dimensionesOrientativas,
    this.observaciones,
    this.materialesHabituales = const [],
    this.fotos = const [],
    this.precioDesde,
    this.cotizable = false,
    this.materialesCotizables,
  });

  final String id;
  final String nombre;
  final String categoriaId;
  final String categoriaNombre;
  final String? descripcion;
  final String? dimensionesOrientativas;
  final String? observaciones;

  /// Nombres de los materiales habituales (solo informativos).
  final List<String> materialesHabituales;

  /// URL absolutas de las fotos en su orden; la primera es la portada.
  final List<String> fotos;

  /// Precio referencial «desde» en céntimos o `null` si no existe.
  final Precio? precioDesde;

  /// `true` si el servidor dice que el servicio se puede cotizar en la app
  /// (tiene receta completa). Si falta en la respuesta, es `false` [RF-06].
  final bool cotizable;

  /// Materiales de la receta que la clienta puede elegir al cotizar [RF-06].
  ///
  /// `null` si el servidor no envía el campo (versión anterior de la API):
  /// entonces la app no envía `materialIds` y el servidor usa toda la receta.
  final List<MaterialCotizable>? materialesCotizables;

  String? get portadaUrl => fotos.isEmpty ? null : fotos.first;

  /// «Desde $ 120,50 (referencial)» o `null` (RN-01).
  String? get textoPrecio => textoPrecioReferencial(precioDesde);

  /// Se muestra «Pedir cotización» solo si el servidor lo permite y, con la
  /// API nueva, si hay al menos un material para elegir. Si no, «Este
  /// servicio se cotiza por WhatsApp».
  bool get sePuedeCotizar =>
      cotizable &&
      (materialesCotizables == null || materialesCotizables!.isNotEmpty);
}

/// Material que la clienta puede elegir al cotizar: solo id y nombre, sin
/// cantidades ni precios (RN-01, RF-07).
class MaterialCotizable {
  const MaterialCotizable({required this.id, required this.nombre});

  final String id;
  final String nombre;
}

/// Contrato del acceso al catálogo público (`GET /catalogo`).
abstract interface class CatalogoRepository {
  /// Categorías con sus servicios. La búsqueda y el filtro los aplica el
  /// servidor; una lista vacía significa que no hay nada que mostrar.
  Future<List<CategoriaCatalogo>> obtener({String q = '', String? categoriaId});

  /// Ficha de un servicio visible (`GET /catalogo/servicios/:id`).
  ///
  /// Lanza una `ApiException` de tipo `noEncontrado` (404) si el servicio no
  /// existe, está inactivo o su categoría está inactiva, y de tipo
  /// `validacion` (400) si el id no tiene el formato correcto.
  Future<FichaServicio> obtenerServicio(String id);
}
