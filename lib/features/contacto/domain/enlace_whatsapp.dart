/// Construye el enlace externo de WhatsApp `https://wa.me/<numero>`.
///
/// CreaFácil no tiene chat propio (fuera del alcance del DERCAS): el contacto
/// directo con el negocio se hace por WhatsApp.
///
/// Se quedan solo los dígitos del número (se admiten `+`, espacios o guiones
/// al configurarlo). Devuelve `null` si no hay número.
///
/// Si se indica [mensaje], se añade como texto prellenado (`?text=`),
/// codificado con `%20` para los espacios, que es lo que espera wa.me.
Uri? enlaceWhatsApp(String numero, {String? mensaje}) {
  final digitos = numero.replaceAll(RegExp(r'\D'), '');
  if (digitos.isEmpty) {
    return null;
  }
  final texto = mensaje?.trim() ?? '';
  if (texto.isEmpty) {
    return Uri.https('wa.me', '/$digitos');
  }
  return Uri.parse('https://wa.me/$digitos?text=${Uri.encodeComponent(texto)}');
}
