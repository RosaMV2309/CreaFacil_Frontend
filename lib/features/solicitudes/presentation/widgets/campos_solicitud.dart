import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/network/red.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/selector_imagenes.dart';
import '../../domain/solicitud.dart';
import '../solicitudes_providers.dart';

/// Texto de error bajo un campo (ícono coral y texto en color de texto, AA).
class TextoErrorCampo extends StatelessWidget {
  const TextoErrorCampo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(top: tokens.espacioXs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.primario,
          ),
          SizedBox(width: tokens.espacioXs),
          Expanded(
            child: Text(
              texto,
              style: textos.bodySmall?.copyWith(
                color: AppColors.texto,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fecha deseada con selector de calendario: desde mañana y hasta dos años
/// [RF-10]. Es un `FormField`, así que se valida con el formulario.
class CampoFechaDeseada extends FormField<DateTime> {
  CampoFechaDeseada({
    required DateTime ahora,
    required ValueChanged<DateTime> alCambiar,
    super.initialValue,
    String? errorServidor,
    bool habilitado = true,
    bool Function()? obligatoria,
    super.key,
  }) : super(
         // Se lee al validar: «Calcular estimado» no exige la fecha.
         validator: (valor) => (obligatoria?.call() ?? true)
             ? ValidacionesSolicitud.fecha(valor, ahora)
             : null,
         builder: (estado) {
           final context = estado.context;
           final tokens = CfTokens.of(context);
           final textos = Theme.of(context).textTheme;
           final valor = estado.value;
           final error = estado.errorText ?? errorServidor;
           Future<void> elegir() async {
             final minima = ValidacionesSolicitud.fechaMinima(ahora);
             final inicial = valor == null || valor.isBefore(minima)
                 ? minima
                 : valor;
             final elegida = await showDatePicker(
               context: context,
               initialDate: inicial,
               firstDate: minima,
               lastDate: ValidacionesSolicitud.fechaMaxima(ahora),
               helpText: 'Fecha deseada',
             );
             if (elegida != null) {
               estado.didChange(elegida);
               alCambiar(elegida);
             }
           }

           return Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Semantics(
                 header: true,
                 child: Text('Fecha deseada', style: textos.titleSmall),
               ),
               SizedBox(height: tokens.espacioXs),
               Text(
                 'Desde mañana. La administradora confirmará si es posible.',
                 style: textos.bodySmall,
               ),
               SizedBox(height: tokens.espacioSm),
               Wrap(
                 spacing: tokens.espacioMd,
                 runSpacing: tokens.espacioSm,
                 crossAxisAlignment: WrapCrossAlignment.center,
                 children: [
                   Text(
                     valor == null
                         ? 'Sin elegir'
                         : ValidacionesSolicitud.fechaVisible(valor),
                     key: claveTexto,
                     style: textos.titleMedium,
                   ),
                   CfButton(
                     key: claveBoton,
                     label: valor == null ? 'Elegir fecha' : 'Cambiar fecha',
                     icon: Icons.event_outlined,
                     variant: CfButtonVariant.outlined,
                     onPressed: habilitado ? elegir : null,
                   ),
                 ],
               ),
               if (error != null) TextoErrorCampo(error),
             ],
           );
         },
       );

  static const claveBoton = ValueKey('solicitud-fecha');
  static const claveTexto = ValueKey('solicitud-fecha-texto');
}

/// Imágenes de referencia opcionales: hasta 5, de la galería o la cámara,
/// con vista previa y opción de quitarlas [RF-10]. Funciona en Android y web.
class CampoImagenesReferencia extends ConsumerStatefulWidget {
  const CampoImagenesReferencia({
    required this.imagenes,
    required this.alCambiar,
    this.errorServidor,
    this.habilitado = true,
    super.key,
  });

  final List<ImagenReferencia> imagenes;
  final ValueChanged<List<ImagenReferencia>> alCambiar;
  final String? errorServidor;
  final bool habilitado;

  static const claveGaleria = ValueKey('solicitud-imagenes-galeria');
  static const claveCamara = ValueKey('solicitud-imagenes-camara');
  static ValueKey<String> claveQuitar(int i) =>
      ValueKey('solicitud-imagen-quitar-$i');

  @override
  ConsumerState<CampoImagenesReferencia> createState() =>
      _CampoImagenesReferenciaState();
}

class _CampoImagenesReferenciaState
    extends ConsumerState<CampoImagenesReferencia> {
  String? _aviso;
  bool _eligiendo = false;

  int get _restantes =>
      ValidacionesSolicitud.maximoImagenes - widget.imagenes.length;

  Future<void> _anadir(OrigenImagen origen) async {
    if (_restantes <= 0 || _eligiendo) {
      return;
    }
    setState(() {
      _eligiendo = true;
      _aviso = null;
    });
    String? aviso;
    try {
      final elegidas = await ref
          .read(selectorImagenesProvider)
          .elegir(origen, maximo: _restantes);
      final grandes = elegidas
          .where((i) => i.tamano > ValidacionesSolicitud.maximoBytes)
          .toList();
      final validas = elegidas
          .where((i) => i.tamano <= ValidacionesSolicitud.maximoBytes)
          .toList();
      if (grandes.isNotEmpty) {
        aviso = grandes
            .map((i) => ValidacionesSolicitud.mensajeTamano(i.nombre))
            .join('\n');
      }
      if (validas.length > _restantes) {
        aviso = [?aviso, ValidacionesSolicitud.mensajeLimite].join('\n');
      }
      final nuevas = validas.take(_restantes).toList();
      if (nuevas.isNotEmpty) {
        widget.alCambiar([...widget.imagenes, ...nuevas]);
      }
    } on Object {
      aviso = 'No se pudo abrir la galería o la cámara.';
    }
    if (mounted) {
      setState(() {
        _eligiendo = false;
        _aviso = aviso;
      });
    }
  }

  void _quitar(int indice) {
    setState(() => _aviso = null);
    widget.alCambiar([...widget.imagenes]..removeAt(indice));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final lleno = _restantes <= 0;
    final activo = widget.habilitado && !lleno && !_eligiendo;
    final error = _aviso ?? widget.errorServidor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Imágenes de referencia (opcional)',
            style: textos.titleSmall,
          ),
        ),
        SizedBox(height: tokens.espacioXs),
        Text(
          '${widget.imagenes.length} de ${ValidacionesSolicitud.maximoImagenes}'
          '. ${ValidacionesSolicitud.avisoImagenes}',
          style: textos.bodySmall,
        ),
        SizedBox(height: tokens.espacioSm),
        Wrap(
          spacing: tokens.espacioSm,
          runSpacing: tokens.espacioSm,
          children: [
            CfButton(
              key: CampoImagenesReferencia.claveGaleria,
              label: 'Galería',
              icon: Icons.photo_library_outlined,
              variant: CfButtonVariant.outlined,
              loading: _eligiendo,
              onPressed: activo ? () => _anadir(OrigenImagen.galeria) : null,
            ),
            CfButton(
              key: CampoImagenesReferencia.claveCamara,
              label: 'Cámara',
              icon: Icons.photo_camera_outlined,
              variant: CfButtonVariant.outlined,
              onPressed: activo ? () => _anadir(OrigenImagen.camara) : null,
            ),
          ],
        ),
        if (widget.imagenes.isNotEmpty) ...[
          SizedBox(height: tokens.espacioMd),
          Wrap(
            spacing: tokens.espacioSm,
            runSpacing: tokens.espacioSm,
            children: [
              for (var i = 0; i < widget.imagenes.length; i++)
                _Miniatura(
                  imagen: widget.imagenes[i],
                  indice: i,
                  alQuitar: widget.habilitado ? () => _quitar(i) : null,
                ),
            ],
          ),
        ],
        if (error != null) TextoErrorCampo(error),
      ],
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({
    required this.imagen,
    required this.indice,
    required this.alQuitar,
  });

  final ImagenReferencia imagen;
  final int indice;
  final VoidCallback? alQuitar;

  static const lado = 96.0;

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    return Semantics(
      label: 'Imagen ${indice + 1}: ${imagen.nombre}',
      child: SizedBox(
        width: lado,
        height: lado,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.fondo,
                border: Border.all(color: AppColors.borde),
                borderRadius: BorderRadius.circular(tokens.radioMd),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(tokens.radioMd),
                child: Image.memory(
                  imagen.bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.image_outlined,
                    color: AppColors.complementario,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: Material(
                color: AppColors.blanco,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.borde),
                ),
                child: IconButton(
                  key: CampoImagenesReferencia.claveQuitar(indice),
                  tooltip: 'Quitar imagen ${indice + 1}',
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, color: AppColors.texto),
                  onPressed: alQuitar,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Error del servidor para las imágenes: campo «imagenes» o «imagenes.N»,
/// o el 413 (imagen demasiado grande).
String? errorImagenesServidor(ApiException error) {
  if (error.estadoHttp == 413) {
    return error.mensaje;
  }
  for (final entrada in error.erroresPorCampo.entries) {
    if (entrada.key == 'imagenes' || entrada.key.startsWith('imagenes.')) {
      return entrada.value;
    }
  }
  return null;
}
