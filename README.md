# CreaFacil_Frontend

[![CI](https://github.com/RosaMV2309/CreaFacil_Frontend/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/RosaMV2309/CreaFacil_Frontend/actions/workflows/ci.yml)

Aplicación móvil del cliente de **CreaFácil**: aplicación multiplataforma para la gestión de pedidos,
cotizaciones y planificación de trabajos personalizados (manualidades, decoraciones y murales).

- Tecnología: Flutter 3.47 / Dart 3.13 (Android y web; iOS posible)
- Estado: Riverpod · Navegación: go_router · HTTP: Dio · Sesión: flutter_secure_storage
- Especificación: DERCAS v1.0 (Rosa Virginia Moreira Vidal, Sexto B)

## Requisitos

- Flutter 3.47 (canal stable)
- Android SDK 36, NDK 28.2.13676358, CMake 3.22.1 y un emulador o teléfono Android
- Java 17 o superior (sirve el JBR de Android Studio)
- Google Chrome para la versión web
- La API de `CreaFacil_Backend` en ejecución

## Ejecutar

```sh
flutter pub get

# Navegador (la API solo admite CORS desde http://localhost:5000 y :5001)
flutter run -d web-server --web-port 5000 --dart-define=API_URL=http://localhost:3000/api/v1

# Emulador Android (el emulador ve el PC en 10.0.2.2)
flutter emulators --launch CreaFacil_Pixel
flutter run -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:3000/api/v1
```

| Variable (`--dart-define`) | Por defecto | Descripción |
|---|---|---|
| `API_URL` | `http://localhost:3000/api/v1` | Dirección de la API |
| `WHATSAPP_NUMERO` | vacío (botón deshabilitado) | Número del negocio, solo dígitos con el prefijo del país (`593…`) |
| `MOSTRAR_HERRAMIENTAS_DEV` | `true` en debug (`flutter run`), `false` en release | Muestra el botón «Ver componentes» y la ruta `/dev/componentes` |

## Comandos

| Comando | Qué hace |
|---|---|
| `flutter analyze` | Análisis estático |
| `dart format lib test tool` | Formatea el código |
| `flutter test` | Pruebas |
| `flutter test --coverage` | Pruebas con informe de cobertura en `coverage/lcov.info` |
| `dart run tool/cobertura.dart` | Comprueba el umbral de cobertura (80 %) |
| `flutter build web --release` | Compila la versión web en `build/web` |
| `flutter build apk --debug` | Compila el APK de pruebas |
| `flutter build apk --release` | Compila el APK release |

## Pruebas y cobertura

```sh
flutter test --coverage
dart run tool/cobertura.dart            # falla (código 1) si la cobertura de lib/ es menor del 80 %
dart run tool/cobertura.dart --detalle  # además, la cobertura de cada archivo
```

- `tool/cobertura.dart` lee `coverage/lcov.info` sin dependencias externas (funciona igual en Windows y en la CI).
- Cuenta las líneas de `lib/` y solo excluye código generado (`*.g.dart`, `*.freezed.dart`, `generated/`…).
- Opciones: `--minimo=<porcentaje>` y `--lcov=<ruta>`.
- `coverage/` no se sube al repositorio.

## Integración continua (GitHub Actions)

`.github/workflows/ci.yml` se ejecuta en cada push a `develop` y `main` y en cada Pull Request:

| Job | Pasos |
|---|---|
| Análisis, pruebas y build web | `flutter pub get` · `dart format --set-exit-if-changed` · `flutter analyze` · `flutter test --coverage` · umbral del 80 % · paleta oficial (`git grep` de colores fuera de `app_colors.dart`) · `flutter build web --release` |
| APK de Android | Java 17 (Temurin) · `flutter build apk --debug` (con `API_URL=http://10.0.2.2:3000/api/v1`) · `flutter build apk --debug` para el teléfono por USB (con `API_URL=http://localhost:3000/api/v1`) · `flutter build apk --release` |

Artefactos de cada ejecución (pestaña **Actions** → la ejecución → **Artifacts**): `cobertura-lcov`,
`creafacil-web`, `creafacil-apk-debug` (emulador, `10.0.2.2`), `creafacil-apk-usb` (teléfono por cable,
`localhost` + `adb reverse`) y `creafacil-apk-release`. Se guardan 14 días.

El APK `creafacil-apk-usb` es el **APK de presentación**:

- Recibe el número de WhatsApp del negocio desde la **variable del repositorio** `WHATSAPP_NUMERO`
  (`--dart-define=WHATSAPP_NUMERO=${{ vars.WHATSAPP_NUMERO }}`). El número **no** está escrito en el código.
  Si la variable no existe o está vacía, el APK se compila igual y el botón de WhatsApp queda deshabilitado.
  El APK release también la recibe, porque es la configuración de producción.
- Se compila con `--dart-define=MOSTRAR_HERRAMIENTAS_DEV=false`: no muestra «Ver componentes» ni existe la ruta
  `/dev/componentes`. El APK del emulador (`creafacil-apk-debug`) y `flutter run` los siguen mostrando.

> El repositorio es público: cualquiera puede descargar los artefactos y el número queda dentro del APK.
> Es aceptable porque es el contacto público del negocio.

### Crear o cambiar el número de WhatsApp

Formato: código de país sin «+» ni espacios (por ejemplo, `5939XXXXXXXX`).

- **En la web:** repositorio → **Settings** → **Secrets and variables** → **Actions** → pestaña **Variables** →
  **New repository variable** (nombre `WHATSAPP_NUMERO`), o edita la existente con el lápiz.
- **Con GitHub CLI:**

  ```powershell
  gh variable set WHATSAPP_NUMERO -R RosaMV2309/CreaFacil_Frontend --body "<número>"
  ```

El cambio se aplica en la **siguiente ejecución** de la CI (un push, un PR o **Actions → CI → Run workflow**);
los APK ya descargados conservan el número anterior.

## Compilación

### Web

```sh
flutter build web --release --dart-define=API_URL=https://<api>/api/v1
```

### Android (APK)

- Identificador: `com.creafacil.creafacil_app` · Nombre visible: **CreaFácil** · `minSdk` 24 (Android 7.0) · `targetSdk` 36.
- Pantalla de carga (splash) nativa con `flutter_native_splash` (`flutter_native_splash.yaml`; regenerar con
  `dart run flutter_native_splash:create`): logotipo completo sobre crema `#FFF8F5` en Android ≤ 11 y en la web.
  **Android 12 o superior** recorta el icono del splash en un círculo, así que ahí se muestra la ilustración del
  icono de la app sobre rosa pastel `#F7B8CE`. Sin esperas: desaparece con el primer fotograma de Flutter.
- La URL de la API y el WhatsApp se fijan **al compilar** con `--dart-define`:

```sh
# Emulador con el backend local
flutter build apk --debug --dart-define=API_URL=http://10.0.2.2:3000/api/v1 --dart-define=WHATSAPP_NUMERO=593000000000

# Producción (API publicada con HTTPS)
flutter build apk --release --dart-define=API_URL=https://<api>/api/v1 --dart-define=WHATSAPP_NUMERO=593000000000
```

| Variante | HTTP sin cifrar | Uso |
|---|---|---|
| `debug` | Solo hacia `10.0.2.2`, `localhost` y `127.0.0.1` (`src/debug/res/xml/network_security_config.xml`) | Pruebas con el backend local |
| `release` | No: exige HTTPS [RNF-02] | Entrega; se firma con la clave de depuración hasta tener una propia |

El APK queda en `build/app/outputs/flutter-apk/` (`app-debug.apk` o `app-release.apk`). Para instalarlo:
`flutter install` o `adb install -r build/app/outputs/flutter-apk/app-debug.apk`.

**Teléfono real.** Con el cable USB, `adb reverse tcp:3000 tcp:3000` hace que el teléfono vea la API del PC
en `http://localhost:3000/api/v1` (permitido en debug). Por Wi-Fi con la IP del PC (`http://192.168.x.x:3000`)
el APK debug **no** puede conectar: esa IP no está en `network_security_config.xml` y el backend tendría que
escuchar en `0.0.0.0`.

**Antivirus en Windows.** Si `flutter build apk` falla en `:jni:configureCMake…` con
«está siendo utilizado por otro proceso», el antivirus está bloqueando los archivos temporales de CMake.
El plugin `jni` escribe en `%LOCALAPPDATA%\Pub\Cache\hosted\pub.dev\jni-*\android\.cxx`: añade
`%LOCALAPPDATA%\Pub` a las exclusiones del antivirus o usa una caché de Pub en una carpeta excluida
(`$env:PUB_CACHE="C:\Proyectos\CreaFacil\.trabajo\pub-cache"` antes de `flutter pub get` y `flutter build apk`).

## Instalar en mi teléfono (Android por cable USB) [RF-24]

Guía probada para un **Xiaomi Redmi Note 10S** (MIUI / HyperOS) con la **depuración USB activada y autorizada**.
Sirve para cualquier Android 7.0 o superior. Se usa el APK `creafacil-apk-usb` de la CI, que apunta a
`http://localhost:3000/api/v1`; con `adb reverse` ese `localhost` del teléfono es el backend de tu PC, por el cable.

> El APK es de **depuración**: no se publica en tiendas y solo sirve para pruebas y demostraciones.
> La versión firmada para entregar queda para la Fase 8.

Comandos para PowerShell (`adb` está en `%LOCALAPPDATA%\Android\Sdk\platform-tools`):

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
```

1. **Arranca el backend en el PC** (déjalo abierto en su ventana):

   ```powershell
   cd C:\Proyectos\CreaFacil\CreaFacil_Backend
   npm run dev          # escucha en http://localhost:3000
   ```

2. **Descarga el APK** de la última ejecución en verde de la CI (pestaña **Actions** → la ejecución →
   **Artifacts** → `creafacil-apk-usb`, y descomprime el zip en `apk\`), o con GitHub CLI:

   ```powershell
   cd C:\Proyectos\CreaFacil
   gh run list -R RosaMV2309/CreaFacil_Frontend -w CI -L 5          # copia el id de la ejecución
   gh run download <id> -R RosaMV2309/CreaFacil_Frontend -n creafacil-apk-usb -D apk
   ```

3. **Conecta el cable** (modo «Transferencia de archivos») y comprueba que el teléfono aparece como `device`:

   ```powershell
   & $adb devices
   ```

4. **Instala la app** (`-r` reinstala conservando los datos si ya estaba):

   ```powershell
   & $adb install -r apk\app-debug.apk       # debe terminar en «Success»
   ```

5. **Conecta el teléfono con la API del PC** (repítelo **cada vez** que desconectes el cable o reinicies `adb`):

   ```powershell
   & $adb reverse tcp:3000 tcp:3000
   ```

6. **Abre «CreaFácil»** en el teléfono (o `& $adb shell monkey -p com.creafacil.creafacil_app 1`). Verás la
   pantalla de carga con el logotipo y después el inicio con **«Conectado con la API»**.
   Las fotos del catálogo llegan como `http://localhost:3000/uploads/…`, así que también se cargan por el cable.
   En el inicio, el botón **WhatsApp** está activo y abre el chat del negocio (el número sale de la variable
   `WHATSAPP_NUMERO`; para cambiarlo, mira «Crear o cambiar el número de WhatsApp» en la sección de la CI).
   El botón «Ver componentes» **no** aparece: el APK de presentación tiene `MOSTRAR_HERRAMIENTAS_DEV=false`.

### Problemas frecuentes en Xiaomi

| Síntoma | Solución |
|---|---|
| `INSTALL_FAILED_USER_RESTRICTED` o «Instalación cancelada por el usuario» | Ajustes → Opciones de desarrollador → activa **«Instalar vía USB»** (MIUI pide iniciar sesión con la **cuenta Mi** y a veces tener una **SIM** insertada). También ayudan **«Depuración USB (ajustes de seguridad)»** y desactivar **«Optimización de MIUI»** (al final de la lista; reinicia el teléfono). Si durante la instalación aparece un aviso en el teléfono, pulsa **Instalar** antes de que pasen unos segundos. |
| `adb devices` muestra `unauthorized` | Desbloquea el teléfono y acepta «¿Permitir depuración USB?» (marca «Permitir siempre»). Si no aparece: Opciones de desarrollador → **Revocar autorizaciones de depuración USB**, desconecta y vuelve a conectar, o `& $adb kill-server; & $adb devices`. |
| `adb devices` sale vacío | Cambia el modo USB a «Transferencia de archivos», prueba otro cable o puerto (algunos cables solo cargan). |
| La app muestra **«Sin conexión con la API»** | Falta `adb reverse tcp:3000 tcp:3000` (se pierde al desconectar el cable) o el backend está apagado: comprueba que `npm run dev` sigue en marcha y vuelve a ejecutar el paso 5. Después pulsa reintentar o reabre la app. |

### Plan B: instalar copiando el APK

Si `adb install` sigue fallando:

1. Con el cable en modo **«Transferencia de archivos»**, copia `apk\app-debug.apk` a la carpeta `Download` del teléfono
   desde el Explorador de Windows.
2. En el teléfono, abre la app **«Archivos»** o **«Administrador de archivos»** y toca `app-debug.apk`.
3. Si lo pide, permite **«Instalar apps desconocidas»** para esa app y vuelve atrás.
4. Si aparece la protección de MIUI o **Google Play Protect**, elige **«Instalar de todas formas»**
   (es tu propio APK de depuración).
5. La app sigue necesitando el backend del PC: deja el cable conectado con la depuración USB activa y ejecuta
   igualmente `& $adb reverse tcp:3000 tcp:3000` (pasos 1 y 5).

## Estructura

```
lib/
├── main.dart
├── app.dart                    # MaterialApp.router, tema e idioma español
├── core/
│   ├── config/app_config.dart  # configuración por --dart-define
│   ├── router/app_router.dart  # rutas (go_router)
│   ├── theme/                  # paleta oficial (app_colors.dart) y tema
│   ├── network/                # cliente HTTP (subfase 0.8)
│   ├── design_system/          # componentes Cf* al estilo PrimeNG (subfase 0.7)
│   └── widgets/                # diseño adaptable
└── features/<funcionalidad>/
    ├── data/                   # modelos y repositorios que llaman a la API
    ├── domain/                 # entidades y contratos
    └── presentation/           # pantallas, widgets y providers
tool/
└── cobertura.dart              # umbral de cobertura (CI y local)
```

## Acceso de clientes (Fase 1 · RF-01, RF-02, RNF-01)

La app permite **crear una cuenta, iniciar sesión y ver «Mi perfil»**. Código en
`lib/features/autenticacion/` (domain / data / presentation).

**Flujo**

1. Inicio (público): logo, estado de la API, WhatsApp y la tarjeta «Tu cuenta» con
   «Iniciar sesión» y «Crear cuenta». Con sesión muestra «Hola, `nombre`» y «Mi perfil».
2. `/registro`: nombre (2 a 120), correo, teléfono opcional (`+` opcional y de 7 a 15 dígitos;
   se aceptan espacios, guiones y paréntesis), contraseña de 8 a 72 caracteres y su confirmación
   (solo en la app; no se envía). Al registrarse, la sesión queda iniciada.
3. `/acceso`: correo y contraseña (con botón para mostrarla). No hay «¿Olvidaste tu contraseña?» en la v1.
4. `/perfil` (protegida): nombre, correo, teléfono y rol «Cliente», con «Editar perfil» y
   «Cerrar sesión» (pide confirmación).
5. `/perfil/editar` (protegida, subfase 1.3b · RF-01, RN-05): nombre y teléfono precargados con
   las mismas validaciones que el registro; el correo es de solo lectura («El correo no se puede
   cambiar»). «Borrar teléfono» vacía el campo y al guardar envía `telefono: null`.
   - Solo se envían los campos que cambiaron (`CambiosPerfil`); sin cambios, «Guardar cambios»
     queda deshabilitado y no se llama a la API. Enter en el teléfono guarda.
   - Los errores por campo del 400 aparecen en su campo; el resto, con `CfMessage`.
   - Tras el 200 se actualiza la sesión en memoria y en el almacenamiento seguro (el token no
     cambia), se vuelve a «Mi perfil» con el aviso «Tus datos se guardaron correctamente.» y el
     saludo «Hola, `nombre`» del inicio muestra el nombre nuevo.
   - Con cambios sin guardar, cualquier salida («Cancelar», volver del encabezado o «Atrás» de
     Android y del navegador) pide confirmación con `CfConfirmDialog` (`onExit` de la ruta y
     `ProteccionSalida`). Un 401 cierra la sesión sin preguntar.

API consumida: `POST /auth/registro`, `POST /auth/login`, `GET /auth/perfil` y `PATCH /auth/perfil`.

**Sesión y token**

- El token JWT, `expiraEn` y el usuario se guardan con `flutter_secure_storage`
  (Android Keystore; en web, cifrado con WebCrypto en el almacenamiento local) detrás de la
  abstracción `AlmacenSesion`, que las pruebas sustituyen por un almacén en memoria.
- `ProveedorTokenSesion` entrega el token al `ApiClient`. El JWT dura 8 horas y **no se renueva**.
- Al arrancar se restaura la sesión: si `expiraEn` ya pasó, se borra; si no, se valida con
  `GET /auth/perfil` y se borra si la API responde 401. Sin conexión se conserva y la API la
  verificará en la siguiente petición.
- Si caduca mientras se usa la app o la API responde **401 a una petición autenticada**
  (lo detecta `InterceptorToken`), se cierra la sesión, se vuelve a `/acceso` (recordando el destino)
  y se muestra «Tu sesión expiró, vuelve a iniciar sesión.».
- Cerrar sesión borra todo lo guardado.

**Errores**: los del servidor se muestran con `CfMessage` y con el mensaje de la API:
401 «Correo o contraseña incorrectos.», 403 cuenta desactivada, 409 «Ya existe una cuenta con ese
correo.» (con enlace para iniciar sesión), 429 demasiados intentos (con el tiempo de espera) y los
detalles por campo del 400 en su campo.

**Solo clientes**: la app móvil es para clientes. Si inicia sesión la administradora, la sesión
**no se guarda** y se muestra «Esta app es para clientes. Usa el panel administrativo.». Es una
comprobación de navegación: los permisos reales los verifica siempre el servidor (RNF-03, RN-05).

**Código compartido con CreaFacil_AdminWeb**: `lib/core/` y, en `features/autenticacion/`, el dominio,
los modelos, el repositorio, `AlmacenSesion`, el controlador de sesión, los providers y el
formulario de acceso son idénticos. Solo cambian `presentation/configuracion_acceso.dart` (rol
permitido, mensaje de rechazo y almacén), el almacén concreto y las pantallas.

## Catálogo del cliente (Fase 2 · subfase 2.5a · RF-03, RN-01)

El catálogo es **público**: «Explorar el catálogo» del inicio abre `/catalogo` **sin iniciar
sesión**. Código en `lib/features/catalogo/` (domain / data / presentation).

**Qué se ve**

- Categorías activas como secciones, cada una con su nombre y su descripción. Solo aparecen
  las que tienen al menos un servicio activo (lo decide el servidor).
- Servicios en tarjetas: portada, nombre y, si la administradora configuró el precio,
  **«Desde $ 120,50 (referencial)»** (RN-01). Sin precio, no se muestra nada.
  Sin foto o si la foto no carga, aparece un marcador con la ilustración del logotipo.
- Cuadrícula adaptable: 2 columnas en móvil, 3 en tablet y 4 en escritorio (máximo 1200 px).
- Buscador por nombre del servicio, con una espera de 400 ms antes de consultar (o al pulsar
  Enter), y chips de categoría («Todas» y una por categoría) hechos con `CfTag` (48 px de alto).
- Estados: carga (`CfSpinner`), «Aún no hay servicios publicados» (con el botón de WhatsApp),
  «No encontramos servicios» con «Quitar filtros» y error (`CfErrorState`) con «Reintentar».
- «Tirar para actualizar» en el móvil y botón «Actualizar» en el encabezado.
- Al tocar una tarjeta se abre la ficha del servicio, `/catalogo/servicios/:id` (ver abajo).
- Accesibilidad: cada tarjeta se anuncia como un botón con el nombre y el precio.

### Ficha del servicio (subfase 2.5b · RF-04, RF-05, RN-01)

`/catalogo/servicios/:id` también es **pública**. «Atrás» (encabezado, Android o navegador)
vuelve al catálogo, también si la ficha se abrió directamente por su URL.

- **Galería de fotos** (`CfGaleriaFotos`, `lib/core/design_system/cf_galeria_fotos.dart`):
  foto grande con desplazamiento lateral e indicador «1 de N», miniaturas para saltar a cada
  foto y, al tocar la foto, un visor a pantalla completa con zoom (pellizcar o rueda) y botón
  «Cerrar» (también con Escape o «Atrás»). En web hay flechas en pantalla y las teclas ← → pasan
  de foto. Mientras carga se ve un indicador y, si no hay fotos o una no carga, la ilustración
  del logotipo. Cada foto se anuncia como «Foto 1 de 3 de &lt;servicio&gt;».
  Es un componente **de solo lectura**: la `CfGalleria` del panel es una cuadrícula para
  administrar (mover, portada y borrar) que depende de `CfDataTable`, así que no se copió.
- Nombre, chip con la categoría y, si existe, **«Desde $ X (referencial)»** con la nota
  «El precio final lo confirma la encargada.» (RN-01).
- Descripción, dimensiones orientativas, observaciones y materiales habituales (chips).
  Las secciones vacías no se muestran.
- Si el servicio se puede cotizar (`cotizable` y, con la API nueva, al menos un material en
  `materialesCotizables`), el botón principal coral es **«Pedir cotización»** y debajo queda
  **«Escríbenos por WhatsApp»** en azul. Si no, se lee **«Este servicio se cotiza por WhatsApp»**
  y WhatsApp es el botón principal. El mensaje de WhatsApp nombra el servicio
  (`https://wa.me/<número>?text=…`); sin `WHATSAPP_NUMERO`, queda deshabilitado.
- Estados: carga, **«Este servicio ya no está disponible»** con «Volver al catálogo» (404:
  no existe, está inactivo o su categoría está inactiva; también 400 si el id no es válido)
  y error con «Reintentar».
- Diseño: en móvil y tablet, la galería arriba y los datos debajo; desde 1024 px, dos columnas.

**API consumida (sin sesión):** `GET /catalogo/servicios/:id` →
`{servicio: {id, nombre, categoria: {id, nombre}, descripcion, dimensionesOrientativas,
observaciones, materialesHabituales: [nombres], fotos: [{url}], precioReferencial}}`.
Las URL de las fotos pasan por `normalizarUrlFoto` y el precio se guarda en céntimos.

**API consumida (sin sesión):** `GET /catalogo?q=&categoriaId=` →
`{categorias: [{id, nombre, descripcion, servicios: [{id, nombre, portadaUrl, precioReferencial}]}]}`.
La búsqueda y el filtro los aplica el servidor; la app no calcula nada. Sin filtros se hace
una sola petición, que también da las categorías de los chips. El `ApiClient` añade el token
si hay sesión y el servidor lo ignora en esta ruta: el catálogo se ve igual con sesión o sin ella.

**Precio exacto.** `precioReferencial.desde` llega como texto (`"120.50"`) y se guarda en
céntimos enteros con `Precio` (`domain/precio.dart`, **copia idéntica** del panel), nunca
como `double`. Se muestra con coma decimal y punto de miles: `$ 1.234,50`.

**Fotos en el emulador.** El servidor genera las URL con `PUBLIC_BASE_URL`
(`http://localhost:3000/uploads/…`). En el emulador, `localhost` es el propio emulador, así que
`normalizarUrlFoto` (`data/url_foto.dart`) cambia **solo el host** por el de `API_URL` cuando la
foto es de `localhost`/`127.0.0.1` y la API usa otro host (`10.0.2.2`). Con `adb reverse`
(APK `creafacil-apk-usb`, API en `localhost`) o con una API publicada, la URL no cambia.

> Para que un servicio aparezca, en el panel debe estar **activo** y su **categoría también**.

## Pedir cotización (Fase 3 · subfase 3.4a · RF-06, RF-07, RN-01, RN-05)

Ruta `/catalogo/servicios/:id/cotizar` (pública), desde «Pedir cotización» en la ficha.
La app **no calcula precios**: el valor estimado siempre lo devuelve el servidor.

- **Complejidad** baja, media o alta (`CfSelectButton`) con una explicación breve de cada una.
- **Cantidad** de 1 a 100.
- **Medidas** opcionales (ancho y alto en cm, punto decimal, hasta 99999.99): se guardan para
  la administradora, pero **no cambian el estimado** (así se indica en pantalla).
- **Materiales**: casillas (`CfCheckbox`) con los `materialesCotizables` de la ficha, todos
  marcados por defecto; hay que dejar al menos uno. Se envían en `materialIds`.
  Con un backend anterior que no envía la lista, se avisa de que se usan los materiales
  habituales y **no** se envía `materialIds` (el servidor usa toda la receta).
- **Detalles del diseño** (`CfTextarea`, hasta 2000 caracteres): opcionales para calcular (no
  se envían) y **obligatorios para enviar** (mínimo 10: «Este campo es obligatorio» o el
  mensaje de longitud mínima).
- **«Calcular estimado»** (sin sesión): muestra «Estimado: $ X» con la etiqueta «Estimada» y la
  nota de RN-01 «Es un valor aproximado. El precio final lo confirma la administradora.», sin
  desglose. Si cambia algún dato, el estimado anterior se oculta. Errores: 422 → «Este servicio
  se cotiza por WhatsApp.» con el botón de WhatsApp; 429 → «Hiciste muchos cálculos seguidos.
  Espera un minuto y vuelve a intentarlo.»; 400 → el mensaje en su campo (incluido
  `materialIds.<n>` bajo los materiales); sin conexión → mensaje claro.
- **«Enviar solicitud de cotización»** exige sesión. Sin ella, lo escrito se guarda en memoria
  (`borradoresCotizacionProvider`), se va a `/acceso?desde=…/cotizar` (o a crear una cuenta) y,
  al entrar, se vuelve al formulario con los mismos datos. Tras el 201 se ve «Tu cotización se
  envió. La administradora la revisará.» con el estado **«Pendiente»** y el estimado.
- Diseño: una columna de hasta 760 px; en móvil las opciones, las medidas y los botones se
  apilan; desde 600 px van en fila.

**API consumida:** `GET /catalogo/servicios/:id` (`cotizable`, `materialesCotizables?:
[{id, nombre}]`); `POST /cotizaciones/calcular` (público, 30 por minuto) `{servicioId,
complejidad, cantidad, anchoCm?, altoCm?, materialIds?}` → `{valorEstimado, esEstimada}`;
`POST /cotizaciones` (cliente) con `detallesDiseno` → 201 vista del cliente sin desglose.

Tras el envío, el botón **«Ver mis cotizaciones»** lleva a la lista de la subfase 3.4b.

## Mis cotizaciones (Fase 3 · subfase 3.4b · RF-09, RF-12, RN-01, RN-05)

- **Dónde está:** en el inicio, botón **«Mis cotizaciones»** (debajo de «Explorar el catálogo»)
  y el ícono de cotización del AppBar; también «Ver mis cotizaciones» tras enviar una cotización.
  Rutas: `/mis-cotizaciones` y `/mis-cotizaciones/:id` (hijas del inicio: «Atrás» vuelve un nivel).
- **Exige sesión:** sin ella, el router lleva a `/acceso?desde=/mis-cotizaciones…` y vuelve tras
  iniciar sesión (`Rutas.esProtegida`, que también cubre las rutas hijas).
- **Lista:** servicio, fecha de solicitud, valor («Precio final: $ X» si la administradora lo
  confirmó; si no, «Estimado: $ X») y estado con `CfTag`: Pendiente → «En revisión», Enviada →
  «Lista para responder», «Aceptada», «Rechazada». Botón «Recargar», deslizar para actualizar,
  «Cargar más» (10 por página), vacío («Aún no tienes cotizaciones» + «Ir al catálogo») y error
  con «Reintentar».
- **Detalle (sin desglose):** complejidad, cantidad, medidas, detalles del diseño, fechas y las
  observaciones de la administradora si existen. RN-01: si es estimada, «Es un valor aproximado.
  El precio final lo confirma la administradora.»; con precio final, «Precio confirmado por la
  administradora».
- **Responder (solo en «Lista para responder»):** «Aceptar» (principal) y «Rechazar» (secundario),
  cada uno con diálogo de confirmación. Éxito → mensaje y recarga; 409 → «La cotización cambió de
  estado» con el mensaje del servidor y recarga; 404 → «No encontramos esta cotización»; sin
  conexión → `CfMessage` de error y los botones siguen disponibles.
- La app no calcula precios ni decide qué estado admite cada acción: lo valida el servidor.

**API consumida:** `GET /cotizaciones?pagina&porPagina` → `{datos, paginacion}`;
`GET /cotizaciones/:id` (404 si es ajena); `PATCH /cotizaciones/:id/aceptar` y `/rechazar`
(solo desde ENVIADA; 409 si no). Todas con sesión de CLIENTE.

## Solicitudes (Fase 4 · subfase 4.3a · RF-10, RF-14, RN-01, RN-05)

- **Pedir cotización ahora envía una SOLICITUD:** además de lo anterior, pide la **fecha deseada**
  (calendario desde mañana y hasta dos años; el servidor la vuelve a comprobar con la hora de
  Ecuador) y admite **imágenes de referencia** opcionales: hasta 5, desde la **galería** o la
  **cámara** (`image_picker`, Android y web), con vista previa y botón para quitar cada una. Aviso:
  «Hasta 10 MB por imagen; se ajustan solas y se quita la ubicación.» Las de más de 10 MB se
  descartan con un aviso. El envío es `multipart/form-data` a `POST /solicitudes` con los datos de
  la cotización (complejidad, cantidad, medidas y `materialIds` repetidos); la descripción es el
  campo «Detalles del diseño». La fecha y las imágenes se conservan si hay que iniciar sesión.
- **Servicios no cotizables:** la ficha mantiene WhatsApp y añade **«Enviar solicitud»**
  (`/catalogo/servicios/:id/solicitar`, protegida): descripción, fecha e imágenes, sin cotización,
  con el aviso de que la administradora responderá con un precio.
- **Éxito:** «Tu solicitud se envió. La administradora la revisará y te responderá.» con el estado,
  el estimado (si lo hay) y el botón **«Ver mis solicitudes»**.
- **Errores:** 400 por campo (`descripcion`, `fechaDeseada`, `imagenes` / `imagenes.<n>`) bajo cada
  campo; 413 (imagen demasiado grande) en la sección de imágenes; 422 `NO_COTIZABLE` con WhatsApp.
- **Mis solicitudes** (`/mis-solicitudes` y `/mis-solicitudes/:id`, protegidas): lista paginada
  con servicio, fecha deseada, estado y valor («Sin precio todavía» si no hay cotización). El
  detalle muestra la descripción, las **imágenes** (enlaces temporales del servidor con
  `Image.network`; si una falla —por ejemplo, porque caducó— se pide otra vez el detalle una vez y
  queda el botón «Volver a cargar las imágenes»), la **cotización** con las notas de RN-01 y
  «Aceptar»/«Rechazar» si está enviada (los mismos de la 3.4b) y **«Ver pedido»** si ya hay pedido.

**API consumida:** `POST /solicitudes` (multipart: `servicioId`, `descripcion`, `fechaDeseada`,
`imagenes` ×5, y `complejidad`, `cantidad`, `anchoCm?`, `altoCm?`, `materialIds` si es cotizable);
`GET /solicitudes?pagina&porPagina`; `GET /solicitudes/:id` (con `imagenes [{id, orden, url,
caducaEn}]` y `pedido {id, estado} | null`); `PATCH /cotizaciones/:id/aceptar|rechazar`.

## Mis pedidos (Fase 4 · subfase 4.3a · RF-14, RN-02, RN-05)

- **Dónde está:** en el inicio, botones **«Mis solicitudes»**, **«Mis cotizaciones»** y
  **«Mis pedidos»** (los tres exigen sesión y vuelven tras iniciarla). Rutas `/mis-pedidos` y
  `/mis-pedidos/:id`.
- **Lista:** servicio, **precio acordado**, fecha de entrega prevista y estado con `CfTag`
  (Pendiente, En proceso, Listo, Entregado, Cancelado); filtro por estado con chips (el filtro lo
  aplica el servidor), «Cargar más» (10 por página), recargar y estados vacío y de error.
- **Detalle:** «Precio acordado» (RN-02: el que guardó el servidor; no cambia aunque cambien los
  costos), fechas de inicio y entrega previstas, duración, fecha de entrega real y la **línea de
  tiempo del historial** con los comentarios de cada cambio. Enlace «Ver la solicitud» si viene de
  una solicitud. 404 → «No encontramos este pedido».
- La app no calcula precios ni decide transiciones de estado: solo muestra lo que envía la API.

**API consumida:** `GET /pedidos?estado&pagina&porPagina` y `GET /pedidos/:id` (con
`historial [{estadoAnterior, estadoNuevo, comentario, fecha}]`), con sesión de CLIENTE.

## Pagar con abonos (Fase 4 · subfases 4.7 y 4.8b · borrador DERCAS v1.1 §6 · RN-01, RN-02, RN-05, RN-06, RNF-01, RNF-05, RF-24)

La app **no cobra ni mueve dinero**: la clienta transfiere desde su banco (o paga en efectivo coordinando
con el negocio), sube el comprobante y la administradora lo revisa en el panel. Se puede pagar en **varios
abonos**, el mínimo o el total. El «anticipo» es el **mínimo** para asegurar el pedido: la fecha se reserva
cuando la suma de abonos **confirmados** lo alcanza (RN-06 ajustada). **Depende de los Backend PR #20** (pagos) y
**#24** (abonos, migración `20261219120000_abonos`: tras integrarlo, `npm run db:deploy`).

- **Mis pedidos:** en la lista, `CfTag` **«Anticipo pendiente»** solo si no se alcanzó el mínimo confirmado
  (`anticipoConfirmado` del servidor) y el pedido no está cancelado; si ya está asegurado y queda saldo,
  **«Saldo pendiente $ X»** (`saldoPendiente`). En el detalle, tarjeta **«Pagos»**: mínimo para asegurar (con su
  porcentaje y «Pedido asegurado» al confirmarse), saldo pendiente, total confirmado y lo que está en revisión;
  plazo o aviso **informativo** si venció; botón **«Pagar anticipo»**, **«Abonar al saldo»** si ya está asegurado
  (solo si el servidor admite otro abono) o «Ver pagos del pedido».
- **Pantalla «Pago del pedido»** (`/mis-pedidos/:id/pago`, exige sesión): «Mínimo para asegurar tu pedido (50 %):
  $ X» destacado, precio acordado, **total confirmado**, **en revisión**, **saldo pendiente**, «Te faltan $ X
  confirmados…» y **«Puedes abonar hasta $ X ahora.»** (`maximoPermitido`); mensaje «Pedido asegurado» al
  confirmarse el mínimo; **datos de la cuenta** (banco, tipo, número con **«Copiar»**, titular y cédula) o el
  mensaje del servidor con WhatsApp; política de devolución e instrucciones.
- **Subir comprobante** (mientras `puedeSubirComprobante`, es decir, quede algo por abonar): **«Monto a
  transferir»** obligatorio (> 0, punto decimal, hasta 2 decimales y ≤ el máximo del servidor) con el mínimo y el
  tope a la vista; **«Pagar el mínimo»** rellena lo que falta para el mínimo sin contar lo que ya está en revisión
  (no aparece si ya se cubrió o si coincide con el total) y **«Pagar el total»** rellena `maximoPermitido`; si el
  monto no completa el mínimo: «Se registrará como abono parcial: tu pedido se asegura al completar $ X
  confirmados». Además, imagen de la galería o la cámara (hasta 10 MB), referencia (4–30 letras o números) y fecha
  del pago (no futura ni de hace más de un año). Se envía `monto` («x.xx») en el multipart; **el servidor manda**:
  400 en `monto` (tope) bajo su campo; 409 por duplicado → «Este comprobante o esta referencia ya se
  registraron.»; otros 409 («ya está pagado», «los abonos en revisión ya cubren todo lo que falta», carrera con el
  tope) → aviso y datos recargados; 413 en la imagen. Tras cada abono el formulario se vacía para subir otro.
- **Pagos registrados:** cada abono (o los anteriores «Anticipo»/«Saldo») con su monto, método, fecha, referencia y
  estado (En revisión, Confirmado, Rechazado con su motivo). «Ver comprobante» pide un **enlace temporal**; si
  caduca o falla, «Recargar imagen» pide otro.
- **Sin cálculos de negocio en la app:** mínimo, saldo, máximo y estados vienen del servidor; la app solo da
  formato y compara el monto con el máximo. Con un servidor anterior (sin los campos nuevos) la app sigue
  funcionando: el mínimo es el anticipo, no muestra el campo de monto y no lo envía.
- Los datos bancarios **nunca** están en el código: los configura la administradora en el panel. Las pruebas usan
  solo datos ficticios (cuenta `0000000000`, cédula `1700000001`, titular «[newman] …»).

**API consumida:** `GET /pedidos/:id/pago`, `POST /pedidos/:id/pagos` (multipart `referencia`, `fechaPago`,
`monto`, `comprobante`) y `GET /pedidos/:id/pagos/:pagoId/comprobante`; además, el bloque `pagos`, `ocupaAgenda`,
`anticipoVenceEn` y `anticipoVencido` de las vistas de pedido. Código en `lib/features/pagos/`.

## Avisos (Fase 6 · subfase 6.3 · RF-20, RN-05, RNF-05, RF-24)

Avisos dentro de la app para la clienta (sin notificaciones push todavía). Depende del
Backend PR #26 (`/api/v1/notificaciones`).

- **Campana** en la barra superior de las pantallas con sesión de cliente (junto a «Mi perfil»),
  con insignia dorada de no leídos (hasta «99+»). Sin sesión no aparece. El contador
  (`GET /notificaciones/contador`) se consulta al abrir cada pantalla, al volver a la app y cada
  60 s con un único temporizador que se cancela al cerrar la pantalla.
- **Pantalla «Avisos»** (`/avisos`, protegida): lista paginada con «Cargar más»
  (`GET /notificaciones?soloNoLeidas&pagina&porPagina`), casilla «Solo no leídos», icono por tipo,
  fecha y avisos sin leer destacados en rosa pastel con la etiqueta «Nuevo».
- Al tocar un aviso se marca como leído (`PATCH /notificaciones/:id/leida`) y se abre su destino:
  `COTIZACION` → «Mis cotizaciones» (detalle), `PEDIDO` → «Mis pedidos» (detalle); sin destino no
  navega. Si falla el marcado, igualmente se abre el destino.
- «Marcar todos como leídos» (`PATCH /notificaciones/leidas`).
- Lectura tolerante: un tipo desconocido se muestra como aviso genérico; con un servidor anterior
  (404) no hay insignia ni error y la lista aparece vacía.
- Código: `lib/features/avisos/` (data / domain / presentation). Contrato:
  `test/fixtures/api/notificaciones_*.json` y `notificacion_leida.json` (datos inventados);
  pruebas en `test/features/avisos/avisos_test.dart`.

## Identidad visual

Solo se usan los colores de la paleta oficial, definidos en `lib/core/theme/app_colors.dart`:
primario `#E95778`, secundario `#F7B8CE`, terciario `#E8B94F`, complementario `#244A68`,
fondo `#FFF8F5`, texto `#51434A`, blanco `#FFFFFF` y bordes `#EADCE1`.

## Ramas

- `main`: versiones estables.
- `develop`: integración. Todo cambio entra por Pull Request desde `feature/*`, `fix/*` o `refactor/*`.
