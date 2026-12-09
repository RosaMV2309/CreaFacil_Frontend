import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/catalogo/domain/catalogo.dart';
import 'package:creafacil_app/features/catalogo/presentation/catalogo_providers.dart';
import 'package:flutter_riverpod/misc.dart';

/// Llamada registrada al repositorio falso.
typedef ConsultaCatalogo = ({String q, String? categoriaId});

/// Repositorio del catálogo sin red: responde con [respuesta] y registra
/// los filtros con los que se le llamó.
class RepositorioCatalogoFalso implements CatalogoRepository {
  RepositorioCatalogoFalso([
    Future<List<CategoriaCatalogo>> Function(ConsultaCatalogo consulta)?
    respuesta,
    Future<FichaServicio> Function(String id)? ficha,
  ]) : respuesta = respuesta ?? filtrarLocalmente(catalogoDePrueba),
       ficha = ficha ?? fichaLocal(fichasDePrueba);

  /// Se puede cambiar entre llamadas (por ejemplo, para «Reintentar»).
  Future<List<CategoriaCatalogo>> Function(ConsultaCatalogo consulta) respuesta;
  Future<FichaServicio> Function(String id) ficha;
  final consultas = <ConsultaCatalogo>[];
  final fichasPedidas = <String>[];

  @override
  Future<List<CategoriaCatalogo>> obtener({
    String q = '',
    String? categoriaId,
  }) {
    final consulta = (q: q, categoriaId: categoriaId);
    consultas.add(consulta);
    return respuesta(consulta);
  }

  @override
  Future<FichaServicio> obtenerServicio(String id) {
    fichasPedidas.add(id);
    return ficha(id);
  }
}

/// El 404 real del servidor para un servicio que no se puede ver.
const errorServicioNoEncontrado = ApiException(
  tipo: TipoErrorApi.noEncontrado,
  codigo: 'NO_ENCONTRADO',
  mensaje: 'El servicio no existe o no está disponible.',
  estadoHttp: 404,
);

/// Imita `GET /catalogo/servicios/:id`: la ficha si existe y, si no, 404.
Future<FichaServicio> Function(String id) fichaLocal(
  Map<String, FichaServicio> fichas,
) =>
    (id) async => fichas[id] ?? (throw errorServicioNoEncontrado);

/// Ficha completa: 3 fotos, precio y todas las secciones.
const fichaMural = FichaServicio(
  id: 'srv-mural',
  nombre: 'Mural infantil',
  categoriaId: 'cat-murales',
  categoriaNombre: 'Murales',
  descripcion: 'Mural pintado a mano con los personajes favoritos.',
  dimensionesOrientativas: 'Desde 2 x 1,5 m hasta 4 x 3 m',
  observaciones: 'Incluye un boceto previo para aprobar el diseño.',
  materialesHabituales: ['Barniz', 'Pintura acrílica'],
  fotos: [
    'http://localhost:3000/uploads/1.png',
    'http://localhost:3000/uploads/2.png',
    'http://localhost:3000/uploads/3.png',
  ],
  precioDesde: Precio.centavos(12050),
);

/// Una ficha por cada servicio del catálogo de prueba; todas mínimas (sin
/// fotos, sin precio y sin secciones) salvo [fichaMural].
final fichasDePrueba = <String, FichaServicio>{
  for (final c in catalogoDePrueba)
    for (final s in c.servicios)
      s.id: FichaServicio(
        id: s.id,
        nombre: s.nombre,
        categoriaId: c.id,
        categoriaNombre: c.nombre,
      ),
  fichaMural.id: fichaMural,
  fichaCotizable.id: fichaCotizable,
  fichaApiAntigua.id: fichaApiAntigua,
  fichaCotizableSinMateriales.id: fichaCotizableSinMateriales,
};

const materialSilicona = MaterialCotizable(
  id: 'mat-silicona',
  nombre: 'Silicona',
);
const materialFomix = MaterialCotizable(id: 'mat-fomix', nombre: 'Fomix');
const materialCrepe = MaterialCotizable(id: 'mat-crepe', nombre: 'Papel crepé');

/// Servicio con receta (API nueva): se puede cotizar y elegir materiales.
const fichaCotizable = FichaServicio(
  id: 'srv-pinata-numeros',
  nombre: 'Piñata de números',
  categoriaId: 'cat-pinatas',
  categoriaNombre: 'Piñatas',
  cotizable: true,
  materialesCotizables: [materialFomix, materialCrepe, materialSilicona],
);

/// API anterior: `cotizable` llega, pero falta `materialesCotizables`.
const fichaApiAntigua = FichaServicio(
  id: 'srv-antiguo',
  nombre: 'Piñata clásica',
  categoriaId: 'cat-pinatas',
  categoriaNombre: 'Piñatas',
  cotizable: true,
);

/// API nueva con `cotizable` true pero sin materiales: se cotiza por WhatsApp.
const fichaCotizableSinMateriales = FichaServicio(
  id: 'srv-sin-materiales',
  nombre: 'Mural sin receta',
  categoriaId: 'cat-murales',
  categoriaNombre: 'Murales',
  cotizable: true,
  materialesCotizables: [],
);

/// Imita al servidor: filtra por nombre del servicio y por categoría y
/// quita las categorías que se quedan vacías.
Future<List<CategoriaCatalogo>> Function(ConsultaCatalogo consulta)
filtrarLocalmente(List<CategoriaCatalogo> datos) =>
    (consulta) async => [
      for (final c in datos)
        if (consulta.categoriaId == null || consulta.categoriaId == c.id)
          if (c.servicios.any(
            (s) => s.nombre.toLowerCase().contains(consulta.q.toLowerCase()),
          ))
            CategoriaCatalogo(
              id: c.id,
              nombre: c.nombre,
              descripcion: c.descripcion,
              servicios: [
                for (final s in c.servicios)
                  if (s.nombre.toLowerCase().contains(consulta.q.toLowerCase()))
                    s,
              ],
            ),
    ];

const murales = CategoriaCatalogo(
  id: 'cat-murales',
  nombre: 'Murales',
  descripcion: 'Murales pintados a mano para paredes interiores.',
  servicios: [
    ServicioCatalogo(
      id: 'srv-mural',
      nombre: 'Mural infantil',
      precioDesde: Precio.centavos(12050),
    ),
    ServicioCatalogo(id: 'srv-mural-2', nombre: 'Mural de jardín'),
    ServicioCatalogo(
      id: 'srv-mural-3',
      nombre: 'Mural corporativo',
      precioDesde: Precio.centavos(123450),
    ),
  ],
);

const pinatas = CategoriaCatalogo(
  id: 'cat-pinatas',
  nombre: 'Piñatas',
  servicios: [ServicioCatalogo(id: 'srv-pinata', nombre: 'Piñata de estrella')],
);

const catalogoDePrueba = [murales, pinatas];

/// Overrides para montar la app con el catálogo falso.
List<Override> catalogoSimulado(RepositorioCatalogoFalso repositorio) => [
  catalogoRepositoryProvider.overrideWithValue(repositorio),
];
