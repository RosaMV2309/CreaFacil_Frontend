/// Rutas de la aplicación (go_router).
abstract final class Rutas {
  static const inicio = '/';

  /// Inicio de sesión del cliente (RF-01).
  static const acceso = '/acceso';

  /// Crear cuenta de cliente (RF-01).
  static const registro = '/registro';

  /// Perfil del cliente. Exige sesión (RF-01, RF-02).
  static const perfil = '/perfil';

  /// Editar el nombre y el teléfono. Exige sesión (RF-01, RN-05).
  static const perfilEditar = '/perfil/editar';

  /// Catálogo de servicios por categorías. Público: no exige sesión (RF-03).
  static const catalogo = '/catalogo';

  /// Ficha de un servicio del catálogo. Pública (RF-04, subfase 2.5b).
  static String servicioCatalogo(String id) =>
      '$catalogo/servicios/${Uri.encodeComponent(id)}';

  /// «Pedir cotización» de un servicio. Pública para calcular; enviar la
  /// solicitud exige sesión (RF-06, RF-07).
  static String cotizarServicio(String id) => '${servicioCatalogo(id)}/cotizar';

  /// «Mis cotizaciones» de la clienta. Exige sesión (RF-09, RN-05).
  static const misCotizaciones = '/mis-cotizaciones';

  /// Detalle de una cotización propia. Exige sesión (RF-09, RF-12, RN-05).
  static String miCotizacion(String id) =>
      '$misCotizaciones/${Uri.encodeComponent(id)}';

  /// «Enviar solicitud» de un servicio sin cotización en la app. Exige
  /// sesión (RF-10, RN-05).
  static String solicitarServicio(String id) =>
      '${servicioCatalogo(id)}/$segmentoSolicitar';

  static const segmentoSolicitar = 'solicitar';

  /// «Mis solicitudes». Exige sesión (RF-10, RF-14, RN-05).
  static const misSolicitudes = '/mis-solicitudes';

  /// Detalle de una solicitud propia. Exige sesión.
  static String miSolicitud(String id) =>
      '$misSolicitudes/${Uri.encodeComponent(id)}';

  /// «Mis pedidos». Exige sesión (RF-14, RN-05).
  static const misPedidos = '/mis-pedidos';

  /// Detalle de un pedido propio. Exige sesión.
  static String miPedido(String id) => '$misPedidos/${Uri.encodeComponent(id)}';

  /// «Pago del pedido»: anticipo, cuenta y comprobante. Exige sesión
  /// (prefijo de «Mis pedidos», RN-05).
  static String pagoPedido(String id) => '${miPedido(id)}/$segmentoPago';

  static const segmentoPago = 'pago';

  /// «Avisos» de la clienta. Exige sesión (RF-20, RN-05).
  static const avisos = '/avisos';

  /// Catálogo de componentes Cf*. Solo existe en modo debug.
  static const componentes = '/dev/componentes';

  /// Rutas que exigen la sesión iniciada.
  static const protegidas = {
    perfil,
    perfilEditar,
    misCotizaciones,
    misSolicitudes,
    misPedidos,
    avisos,
  };

  /// Prefijos cuyas rutas hijas también exigen sesión.
  static const prefijosProtegidos = {
    '$misCotizaciones/',
    '$misSolicitudes/',
    '$misPedidos/',
  };

  /// `true` si [ruta] exige la sesión iniciada.
  static bool esProtegida(String ruta) =>
      protegidas.contains(ruta) ||
      prefijosProtegidos.any((prefijo) => ruta.startsWith(prefijo)) ||
      (ruta.startsWith('$catalogo/servicios/') &&
          ruta.endsWith('/$segmentoSolicitar'));

  /// Rutas que no tienen sentido con la sesión iniciada.
  static const soloSinSesion = {acceso, registro};

  /// Parámetro de consulta con el destino al que volver tras iniciar sesión.
  static const parametroDesde = 'desde';

  /// `/acceso?desde=<destino>` (o `/acceso` si no hay destino).
  static String accesoDesde(String? destino) => destino == null
      ? acceso
      : Uri(
          path: acceso,
          queryParameters: {parametroDesde: destino},
        ).toString();
}
