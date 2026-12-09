import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/cf_tokens.dart';

/// Casilla de verificación al estilo del Checkbox de PrimeNG.
///
/// Toda la fila (casilla y etiqueta) es pulsable, con un área táctil de
/// 48 px como mínimo. Marcada en coral; el borde sin marcar usa el texto
/// principal para tener contraste suficiente.
class CfCheckbox extends StatelessWidget {
  const CfCheckbox({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final bool value;

  /// Si es `null`, la casilla queda deshabilitada.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final habilitada = onChanged != null;
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.radioSm),
        onTap: habilitada ? () => onChanged!(!value) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: value,
                onChanged: habilitada ? (v) => onChanged!(v ?? false) : null,
                activeColor: AppColors.primario,
                checkColor: AppColors.blanco,
                side: BorderSide(
                  color: habilitada
                      ? AppColors.texto
                      : AppColors.texto.withValues(alpha: 0.4),
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Flexible(
                child: Padding(
                  padding: EdgeInsets.only(right: tokens.espacioSm),
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
