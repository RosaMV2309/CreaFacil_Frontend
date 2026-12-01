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
  ]) : respuesta = respuesta ?? filtrarLocalmente(catalogoDePrueba);

  /// Se puede cambiar entre llamadas (por ejemplo, para «Reintentar»).
  Future<List<CategoriaCatalogo>> Function(ConsultaCatalogo consulta) respuesta;
  final consultas = <ConsultaCatalogo>[];

  @override
  Future<List<CategoriaCatalogo>> obtener({
    String q = '',
    String? categoriaId,
  }) {
    final consulta = (q: q, categoriaId: categoriaId);
    consultas.add(consulta);
    return respuesta(consulta);
  }
}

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
