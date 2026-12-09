import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/cf_tokens.dart';

/// Opción de [CfSelectButton].
class CfSelectOption<T> {
  const CfSelectOption({
    required this.value,
    required this.label,
    this.description,
  });

  final T value;
  final String label;

  /// Explicación breve bajo la etiqueta (opcional).
  final String? description;
}

/// Grupo de opciones excluyentes al estilo del SelectButton de PrimeNG.
///
/// Las opciones van en fila desde [anchoFila] px y apiladas en pantallas
/// más estrechas (RNF-05). La elegida se marca en pastel con borde coral e
/// ícono de verificación; el lector de pantalla la anuncia como
/// seleccionada.
class CfSelectButton<T> extends StatelessWidget {
  const CfSelectButton({
    required this.options,
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  static const anchoFila = 520.0;

  final List<CfSelectOption<T>> options;
  final T? value;
  final ValueChanged<T>? onChanged;

  /// Título del grupo (opcional).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) ...[
          Semantics(
            header: true,
            child: Text(label!, style: Theme.of(context).textTheme.titleSmall),
          ),
          SizedBox(height: tokens.espacioSm),
        ],
        LayoutBuilder(
          builder: (context, restricciones) {
            final enFila = restricciones.maxWidth >= anchoFila;
            final botones = [
              for (final o in options)
                _Opcion<T>(
                  opcion: o,
                  elegida: o.value == value,
                  onTap: onChanged == null ? null : () => onChanged!(o.value),
                ),
            ];
            if (!enFila) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < botones.length; i++) ...[
                    if (i > 0) SizedBox(height: tokens.espacioSm),
                    botones[i],
                  ],
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < botones.length; i++) ...[
                    if (i > 0) SizedBox(width: tokens.espacioSm),
                    Expanded(child: botones[i]),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Opcion<T> extends StatelessWidget {
  const _Opcion({
    required this.opcion,
    required this.elegida,
    required this.onTap,
  });

  final CfSelectOption<T> opcion;
  final bool elegida;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final radio = BorderRadius.circular(tokens.radioMd);
    return Semantics(
      button: true,
      selected: elegida,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: elegida
            ? AppColors.secundario.withValues(alpha: 0.35)
            : AppColors.blanco,
        shape: RoundedRectangleBorder(
          borderRadius: radio,
          side: BorderSide(
            color: elegida ? AppColors.primario : AppColors.borde,
            width: elegida ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radio,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.all(tokens.espacioMd),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    elegida
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: elegida ? AppColors.primario : AppColors.texto,
                  ),
                  SizedBox(width: tokens.espacioSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opcion.label,
                          style: textos.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (opcion.description != null) ...[
                          SizedBox(height: tokens.espacioXs),
                          Text(opcion.description!, style: textos.bodySmall),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
