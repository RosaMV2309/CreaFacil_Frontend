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
    final elegidos = archivos.take(maximo).toList();
    return [
      for (var i = 0; i < elegidos.length; i++)
        ImagenReferencia(
          nombre: nombreDe(elegidos[i], i),
          bytes: await elegidos[i].readAsBytes(),
        ),
    ];
  }

  /// Nombre del archivo; si la plataforma no lo da, el de la ruta o uno
  /// genérico (el servidor identifica la imagen por su contenido).
  static String nombreDe(XFile archivo, int indice) {
    final origen = archivo.name.isNotEmpty ? archivo.name : archivo.path;
    final nombre = origen.split(RegExp(r'[\\/]')).last;
    return nombre.isNotEmpty ? nombre : 'imagen-${indice + 1}.jpg';
  }
}
