import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/autenticacion/presentation/acceso_page.dart';
import '../../features/autenticacion/presentation/autenticacion_providers.dart';
import '../../features/autenticacion/presentation/editar_perfil_page.dart';
import '../../features/autenticacion/presentation/perfil_page.dart';
import '../../features/autenticacion/presentation/proteccion_salida.dart';
import '../../features/autenticacion/presentation/registro_page.dart';
import '../../features/avisos/presentation/avisos_page.dart';
import '../../features/catalogo/presentation/catalogo_page.dart';
import '../../features/catalogo/presentation/ficha_servicio_page.dart';
import '../../features/cotizacion/presentation/mi_cotizacion_detalle_page.dart';
import '../../features/cotizacion/presentation/mis_cotizaciones_page.dart';
import '../../features/cotizacion/presentation/pedir_cotizacion_page.dart';
import '../../features/dev/presentation/componentes_page.dart';
import '../../features/inicio/presentation/inicio_page.dart';
import '../../features/pagos/presentation/pago_pedido_page.dart';
import '../../features/pedidos/presentation/mi_pedido_detalle_page.dart';
import '../../features/pedidos/presentation/mis_pedidos_page.dart';
import '../../features/solicitudes/presentation/enviar_solicitud_page.dart';
import '../../features/solicitudes/presentation/mi_solicitud_detalle_page.dart';
import '../../features/solicitudes/presentation/mis_solicitudes_page.dart';
import '../config/herramientas_dev.dart';
import 'guardia_sesion.dart';
import 'rutas.dart';

export 'rutas.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  // Avisa al router cada vez que cambia la sesión para reevaluar `redirect`.
  final refresco = ValueNotifier<int>(0);
  late final GoRouter router;

  ref.listen(sesionControllerProvider, (anterior, siguiente) {
    final teniaSesion = anterior?.value?.iniciada ?? false;
    final estado = siguiente.value;
    // Sesión caducada o 401: al inicio de sesión con el aviso, recordando
    // dónde estaba la usuaria. La ubicación se toma ANTES de refrescar el
    // router, porque el refresco ya puede redirigir.
    if (teniaSesion &&
        estado != null &&
        !estado.iniciada &&
        estado.aviso != null) {
      final actual = router.routerDelegate.currentConfiguration.uri;
      final desde = Rutas.soloSinSesion.contains(actual.path)
          ? null
          : actual.toString();
      router.go(Rutas.accesoDesde(desde));
    }
    refresco.value++;
  });

  router = GoRouter(
    initialLocation: Rutas.inicio,
    refreshListenable: refresco,
    redirect: (context, state) => redireccionPorSesion(
      estado: ref.read(sesionControllerProvider),
      uri: state.uri,
    ),
    routes: [
      GoRoute(
        path: Rutas.inicio,
        builder: (context, state) => const InicioPage(),
        routes: [
          // Catálogo público: no está en Rutas.protegidas, así que se abre
          // sin sesión [RF-03]. Es hijo del inicio y la ficha es hija del
          // catálogo: con `go` la URL del navegador es la real y «Atrás»
          // (Android o navegador) vuelve un nivel.
          GoRoute(
            path: Rutas.catalogo.substring(1),
            builder: (context, state) => const CatalogoPage(),
            routes: [
              GoRoute(
                path: 'servicios/:id',
                builder: (context, state) =>
                    FichaServicioPage(servicioId: state.pathParameters['id']!),
                routes: [
                  // Calcular es público; enviar pide sesión dentro de la
                  // pantalla y vuelve aquí conservando los datos [RF-06].
                  GoRoute(
                    path: 'cotizar',
                    builder: (context, state) => PedirCotizacionPage(
                      servicioId: state.pathParameters['id']!,
                    ),
                  ),
                  // Solicitud sin cotización (protegida: Rutas.esProtegida)
                  // [RF-10].
                  GoRoute(
                    path: Rutas.segmentoSolicitar,
                    builder: (context, state) => EnviarSolicitudPage(
                      servicioId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // «Mis cotizaciones» (protegida: sin sesión va a iniciar sesión y
          // vuelve). Hija del inicio: «Atrás» vuelve al inicio [RF-09].
          GoRoute(
            path: Rutas.misCotizaciones.substring(1),
            builder: (context, state) => const MisCotizacionesPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => MiCotizacionDetallePage(
                  cotizacionId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          // «Mis solicitudes» y «Mis pedidos» (protegidas) [RF-10][RF-14].
          GoRoute(
            path: Rutas.misSolicitudes.substring(1),
            builder: (context, state) => const MisSolicitudesPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => MiSolicitudDetallePage(
                  solicitudId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          // «Avisos» (protegida): hija del inicio para que «Atrás» vuelva
          // al inicio [RF-20].
          GoRoute(
            path: Rutas.avisos.substring(1),
            builder: (context, state) => const AvisosPage(),
          ),
          GoRoute(
            path: Rutas.misPedidos.substring(1),
            builder: (context, state) => const MisPedidosPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    MiPedidoDetallePage(pedidoId: state.pathParameters['id']!),
                routes: [
                  // Pago del anticipo con comprobante (protegida).
                  GoRoute(
                    path: Rutas.segmentoPago,
                    builder: (context, state) =>
                        PagoPedidoPage(pedidoId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Rutas.acceso,
        builder: (context, state) =>
            AccesoPage(desde: state.uri.queryParameters[Rutas.parametroDesde]),
      ),
      GoRoute(
        path: Rutas.registro,
        builder: (context, state) => RegistroPage(
          desde: state.uri.queryParameters[Rutas.parametroDesde],
        ),
      ),
      GoRoute(
        path: Rutas.perfil,
        builder: (context, state) => const PerfilPage(),
        routes: [
          // Ruta hija: «Atrás» (Android o navegador) vuelve a «Mi perfil».
          GoRoute(
            path: Rutas.perfilEditar.substring(Rutas.perfil.length + 1),
            builder: (context, state) => const EditarPerfilPage(),
            // Con cambios sin guardar, cualquier salida pide confirmación.
            // Si la sesión ya se cerró (401 o caducidad), se sale sin más.
            onExit: (context, state) {
              final iniciada =
                  ref.read(sesionControllerProvider).value?.iniciada ?? false;
              if (!iniciada ||
                  !ref.read(proteccionSalidaPerfilProvider).hayCambios) {
                return true;
              }
              return EditarPerfilPage.confirmarSalida(context);
            },
          ),
        ],
      ),
      // Catálogo de componentes para revisión visual: solo con las
      // herramientas de desarrollo activas (por defecto, en modo debug). No
      // existe en el APK de presentación ni en producción.
      if (ref.read(mostrarHerramientasDevProvider))
        GoRoute(
          path: Rutas.componentes,
          builder: (context, state) => const ComponentesPage(),
        ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresco.dispose();
  });
  return router;
});
