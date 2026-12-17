# Fixtures de contrato de la API

Copia de la forma real de la API (capturada el 16 dic 2026); si cambia el backend, actualizar aquí.

- Los nombres, tipos, nulos y valores de enum son los que envía `CreaFacil_Backend`
  (vistas de cliente de `pedidos`, `pagos`, `solicitudes` y `cotizaciones`).
- **Todos los datos son inventados** (ids `*-ejemplo-*`, textos `[newman] …`,
  cuenta `0000000000`, cédula `1700000001`). Nunca copiar datos reales.
- Cada archivo es el cuerpo JSON de una respuesta:

| Archivo | Respuesta |
|---|---|
| `pedidos_lista.json` | `GET /pedidos` |
| `pedido_detalle.json` | `GET /pedidos/:id` (historial con varios cambios) |
| `pedido_pago.json` | `GET /pedidos/:id/pago` con cuenta y pagos en revisión, confirmado y rechazado |
| `pedido_pago_sin_cuenta.json` | `GET /pedidos/:id/pago` sin cuenta (`cuenta: null` y `mensajeCuenta`) |
| `pedido_pago_no_aplica.json` | `GET /pedidos/:id/pago` con anticipo y saldo `NO_APLICA` |
| `comprobante_enlace.json` | `GET /pedidos/:id/pagos/:pagoId/comprobante` |
| `comprobante_enlace_sin_url.json` | El mismo, cuando el servidor no puede generar el enlace |
| `solicitudes_lista.json` | `GET /solicitudes` |
| `solicitud_detalle.json` | `GET /solicitudes/:id` (imágenes y cotización) |
| `cotizaciones_lista.json` | `GET /cotizaciones` |
| `cotizacion_detalle.json` | `GET /cotizaciones/:id` |

Las pruebas `test/contrato/contrato_api_test.dart` leen cada archivo con los
modelos reales de la app.
