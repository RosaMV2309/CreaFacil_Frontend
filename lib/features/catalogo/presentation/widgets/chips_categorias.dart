import 'package:flutter/material.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../domain/catalogo.dart';

/// Filtro por categoría con chips al estilo de los segmentos de Ionic:
/// «Todas» y una por categoría, en una fila desplazable [RF-03].
class ChipsCategorias extends StatelessWidget {
  const ChipsCategorias({
    required this.categorias,
    required this.seleccionada,
    required this.onSeleccionar,
    super.key,
  });

  final List<CategoriaCatalogo> categorias;

  /// Id de la categoría elegida o `null` si son todas.
  final String? seleccionada;
  final ValueChanged<String?> onSeleccionar;

  static const textoTodas = 'Todas';

  static ValueKey<String> clave(String? id) =>
      ValueKey('chip-categoria-${id ?? 'todas'}');

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final opciones = <(String?, String)>[
      (null, textoTodas),
      for (final c in categorias) (c.id, c.nombre),
    ];
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: opciones.length,
        separatorBuilder: (context, i) => SizedBox(width: tokens.espacioSm),
        itemBuilder: (context, i) {
          final (id, nombre) = opciones[i];
          return _ChipCategoria(
            key: clave(id),
            etiqueta: nombre,
            seleccionado: id == seleccionada,
            onTap: () => onSeleccionar(id),
          );
        },
      ),
    );
  }
}

/// Chip pulsable hecho con [CfTag]: pastel si está elegido y neutro si no.
/// Área táctil de 48 px de alto.
class _ChipCategoria extends StatelessWidget {
  const _ChipCategoria({
    required this.etiqueta,
    required this.seleccionado,
    required this.onTap,
    super.key,
  });

  final String etiqueta;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Categoría $etiqueta',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: CfTag(
              label: etiqueta,
              rounded: true,
              icon: seleccionado ? Icons.check_rounded : null,
              severity: seleccionado
                  ? CfTagSeverity.primary
                  : CfTagSeverity.neutral,
            ),
          ),
        ),
      ),
    );
  }
}
