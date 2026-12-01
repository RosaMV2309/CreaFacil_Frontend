/// Nombres con los que un equipo se refiere a sí mismo.
const _hostsLocales = {'localhost', '127.0.0.1', '::1'};

/// Adapta la URL de una foto del servidor al host con el que la app ve la API.
///
/// El backend construye las URL con `PUBLIC_BASE_URL` (en desarrollo,
/// `http://localhost:3000/uploads/...`). En el emulador de Android la API se
/// alcanza en `10.0.2.2`, y `localhost` sería el propio emulador, así que la
/// foto no cargaría. Por eso, si la foto apunta a `localhost`/`127.0.0.1` y
/// [apiUrl] usa otro host, se sustituye **solo el host** (se conservan el
/// esquema, el puerto y la ruta).
///
/// En cualquier otro caso la URL no cambia: con `adb reverse` (API en
/// `localhost`) o con una API publicada, la foto ya es accesible.
String normalizarUrlFoto(String url, String apiUrl) {
  final foto = Uri.tryParse(url);
  final api = Uri.tryParse(apiUrl);
  if (foto == null || api == null || !foto.hasAuthority || api.host.isEmpty) {
    return url;
  }
  if (!_hostsLocales.contains(foto.host) || _hostsLocales.contains(api.host)) {
    return url;
  }
  return foto.replace(host: api.host).toString();
}
