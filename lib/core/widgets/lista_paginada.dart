import 'package:flutter/material.dart';

import '../design_system/cf_components.dart';
import '../network/red.dart';

/// Páginas ya cargadas de una lista de la API con «Cargar más».
class ListaPaginada<T> {
  const ListaPaginada({
    required this.elementos,
    required this.pagina,
    required this.hayMas,
    required this.total,
    this.cargandoMas = false,
    this.errorMas,
  });

  final List<T> elementos;
  final int pagina;
  final bool hayMas;
  final int total;
  final bool cargandoMas;

  /// Error al cargar la página siguiente (lo ya cargado se conserva).
  final ApiException? errorMas;

  ListaPaginada<T> copiar({
    List<T>? elementos,
    int? pagina,
    bool? hayMas,
    int? total,
    bool cargandoMas = false,
    ApiException? errorMas,
  }) => ListaPaginada(
    elementos: elementos ?? this.elementos,
    pagina: pagina ?? this.pagina,
    hayMas: hayMas ?? this.hayMas,
    total: total ?? this.total,
    cargandoMas: cargandoMas,
    errorMas: errorMas,
  );
}

/// Pie de una lista paginada: «Cargar más» o «Mostrando X de Y».
class PieListaPaginada extends StatelessWidget {
  const PieListaPaginada({
    required this.lista,
    required this.alCargarMas,
    required this.textoError,
    this.claveCargarMas,
    super.key,
  });

  final ListaPaginada<Object?> lista;
  final VoidCallback alCargarMas;
  final String textoError;
  final Key? claveCargarMas;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lista.errorMas != null) ...[
          CfMessage(
            severity: CfMessageSeverity.error,
            title: textoError,
            text: lista.errorMas!.mensaje,
          ),
          SizedBox(height: tokens.espacioSm),
        ],
        if (lista.hayMas)
          Center(
            child: CfButton(
              key: claveCargarMas,
              label: 'Cargar más',
              icon: Icons.expand_more_rounded,
              variant: CfButtonVariant.outlined,
              loading: lista.cargandoMas,
              onPressed: alCargarMas,
            ),
          )
        else
          Text(
            'Mostrando ${lista.elementos.length} de ${lista.total}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
