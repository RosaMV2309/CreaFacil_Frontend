import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/cf_components.dart';
import '../../../core/router/rutas.dart';

/// Marcador de la ficha del servicio (`/catalogo/servicios/:id`).
///
/// La ficha con la galería de fotos llega en la subfase 2.5b [RF-04]; esta
/// página reserva la ruta para que la navegación (y el botón «Atrás» de
/// Android y del navegador) ya funcione igual que funcionará entonces.
class FichaServicioPendientePage extends StatelessWidget {
  const FichaServicioPendientePage({required this.servicioId, super.key});

  final String servicioId;

  static const titulo = 'Ficha disponible en la subfase 2.5b';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ficha del servicio')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: CfEmptyState(
              icon: Icons.photo_library_outlined,
              title: titulo,
              message:
                  'Pronto podrás ver aquí las fotos, la descripción y los '
                  'materiales de este servicio.',
              action: CfButton(
                label: 'Volver al catálogo',
                icon: Icons.arrow_back_rounded,
                variant: CfButtonVariant.outlined,
                onPressed: () => context.go(Rutas.catalogo),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
