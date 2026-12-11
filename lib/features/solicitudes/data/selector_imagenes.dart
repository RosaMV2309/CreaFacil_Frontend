import 'package:image_picker/image_picker.dart';

import '../domain/solicitud.dart';

/// Origen de las imágenes de referencia.
enum OrigenImagen { galeria, camara }

/// Elige imágenes del dispositivo (galería o cámara) [RF-10].
///
/// Se define como contrato para poder sustituirlo en las pruebas.
abstract interface class SelectorImagenes {
  /// Devuelve las imágenes elegidas (vacía si se cancela). Desde la galería
  /// se pueden elegir varias, hasta [maximo].
  Future<List<ImagenReferencia>> elegir(OrigenImagen origen, {int maximo});
}

/// Implementación con `image_picker` (Android y web). La app no reduce ni
/// recorta las imágenes: lo hace el servidor (quita también la ubicación).
class SelectorImagenesPicker implements SelectorImagenes {
  SelectorImagenesPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<ImagenReferencia>> elegir(
    OrigenImagen origen, {
    int maximo = ValidacionesSolicitud.maximoImagenes,
  }) async {
    final archivos = switch (origen) {
      OrigenImagen.camara => [
        ?await _picker.pickImage(source: ImageSource.camera),
      ],
      OrigenImagen.galeria =>
        maximo <= 1
            ? [?await _picker.pickImage(source: ImageSource.gallery)]
            : await _picker.pickMultiImage(limit: maximo),
    };
    return [
      for (final archivo in archivos.take(maximo))
        ImagenReferencia(
          nombre: archivo.name,
          bytes: await archivo.readAsBytes(),
        ),
    ];
  }
}
