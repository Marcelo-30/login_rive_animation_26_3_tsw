# Mobile · Torneos de fútbol

## Hito 2 · Catálogo de torneos

El catálogo usa `football-tournament-management` y PostgreSQL. Cada tarjeta
muestra el nombre, la temporada, el número de partidos y la portada de
`imageUrl`. Se puede buscar por nombre y filtrar por temporada al mismo
tiempo. La edición de un torneo conserva sus equipos, jugadores y partidos.
Configuración muestra el perfil de Firebase y permite cerrar sesión.

### Preparar las portadas

1. Abre un proyecto en Supabase y crea el bucket público `productos` en **Storage**.
2. Sube `estadio-nocturno.png` y `cancha-al-atardecer.png` desde
   [docs/hito2/portadas](docs/hito2/portadas). Son imágenes de muestra generadas para los torneos.
3. Copia la URL pública de cada archivo. Desde Flutter, abre **Editar torneo**
   y pega la URL en **URL pública de la portada**. Guarda el cambio.

La API guarda la URL en `tournaments.image_url`. La tarjeta muestra un balón
si el torneo no tiene URL o si la descarga falla. Las portadas se descargan
directamente de Supabase y Flutter solo necesita su URL pública. [Documentación de Storage](https://supabase.com/docs/guides/storage/buckets/fundamentals)

### Configurar Google Sign-In en Android

1. Abre el proyecto Firebase que ya usa `lib/firebase_options.dart` y entra a
   **Configuración del proyecto → General → Tus apps**. Registra Android con
   el paquete `com.example.flutter_application_1` si aún no aparece.
2. Registra las huellas de la firma con la que se compila el APK. Para el
   emulador, ejecuta `cd android` y `./gradlew.bat :app:signingReport` en
   PowerShell y copia las huellas **SHA-1** y **SHA-256** de `debug`.
3. En **Authentication → Método de acceso**, habilita **Google** y selecciona
   el correo de asistencia del proyecto. En la ficha Android descarga la
   versión actualizada de `google-services.json`.
4. `FIREBASE_ANDROID_APP_ID` es el **ID de la app** de Firebase que contiene
   `:android:`. También aparece como `mobilesdk_app_id` en el JSON.
   `GOOGLE_WEB_CLIENT_ID` es el `client_id` bajo `oauth_client` cuya entrada
  tiene `client_type: 3`. `FIREBASE_ANDROID_API_KEY` es `api_key.current_key`
  del mismo registro Android. Usa los valores del mismo proyecto. [Configuración de Google en Firebase](https://firebase.google.com/docs/auth/android/google-signin) · [Integración de Google Sign-In para Android](https://pub.dev/packages/google_sign_in_android)

Arranca el backend de fútbol con PostgreSQL en la terminal de Spring Boot.
En otra terminal, desde la carpeta Flutter, ejecuta lo siguiente.

```powershell
flutter devices
flutter run -d emulator-5554 `
  --dart-define=FIREBASE_ANDROID_APP_ID=1:NUMERO:android:ID `
  --dart-define=FIREBASE_ANDROID_API_KEY=CLAVE_DEL_REGISTRO_ANDROID `
  --dart-define=GOOGLE_WEB_CLIENT_ID=CLIENTE.apps.googleusercontent.com
```

Sustituye `emulator-5554` por el ID de `flutter devices`. En un dispositivo
físico agrega `--dart-define=API_BASE_URL=http://IP_DEL_EQUIPO:8080` y conecta
ambos equipos a la misma red. Para iOS, registra su bundle ID en Firebase,
configura el esquema `REVERSED_CLIENT_ID` de `GoogleService-Info.plist` en el
proyecto de Xcode y pasa `FIREBASE_IOS_APP_ID` y `GOOGLE_IOS_CLIENT_ID`.
[Integración de Google Sign-In para iOS](https://pub.dev/packages/google_sign_in_ios)

### Configurar el inicio de sesión con X

Flutter abre el navegador y Spring Boot completa OAuth 2.0 con PKCE.
Spring Boot verifica la identidad en X y emite un token personalizado para
que Flutter abra la sesión en Firebase. El UID se basa en el ID de X y el
correo es opcional. [OAuth 2.0 de X](https://docs.x.com/fundamentals/authentication/oauth-2-0/authorization-code) · [Autenticación personalizada en Firebase](https://firebase.google.com/docs/auth/flutter/custom-auth)

1. En la consola de X, abre **Apps → Torneos de fútbol → Configuración**.
   Selecciona **Aplicación Web, Aplicación Automatizada o Bot** y registra
   `http://127.0.0.1:8080/auth/x/callback` como URL de devolución para pruebas.
   Deja apagada la opción de solicitar el correo. En **Claves y tokens** ubica
   **ID de Cliente** y **Client Secret** en el bloque **OAuth 2.0**.
   [Configuración de apps en X](https://docs.x.com/fundamentals/developer-apps)
2. En Firebase Console, abre el mismo proyecto que usa Flutter. Si aún no
   tienes credenciales de Firebase Admin para el servidor local, abre
   **Configuración del proyecto → Cuentas de servicio → Generar nueva clave
   privada**. Guarda el JSON fuera de ambos repositorios.
   [Credenciales de Firebase Admin](https://firebase.google.com/docs/auth/admin/create-custom-tokens)
3. Arranca PostgreSQL. En una terminal PowerShell, desde el repositorio de
   Spring Boot, ejecuta los siguientes comandos. Las credenciales se leen
   desde el entorno del proceso.

```powershell
$env:X_OAUTH_CLIENT_ID = Read-Host 'ID de Cliente OAuth 2.0 de X'
$xSecret = Read-Host 'Client Secret de X' -AsSecureString
$env:X_OAUTH_CLIENT_SECRET = [System.Net.NetworkCredential]::new('', $xSecret).Password
$env:X_OAUTH_REDIRECT_URI = 'http://127.0.0.1:8080/auth/x/callback'
$env:FIREBASE_PROJECT_ID = 'flutter-spring-marcelo'
$env:GOOGLE_APPLICATION_CREDENTIALS = (Read-Host 'Ruta completa al JSON de Firebase Admin').Trim().Trim('"')
if (!(Test-Path -LiteralPath $env:GOOGLE_APPLICATION_CREDENTIALS -PathType Leaf)) {
  throw 'Indica la ruta completa al archivo JSON de Firebase Admin.'
}
$env:SPRING_PROFILES_ACTIVE = 'dev'
.\mvnw.cmd spring-boot:run
```

Usa la configuración habitual de la base de datos. Spring Boot puede arrancar
sin la configuración de X para ejecutar el catálogo y los demás flujos.

**Chrome.** En una segunda terminal, desde el repositorio Flutter, ejecuta
`flutter run -d chrome --web-port=3000`. Permite ventanas emergentes si Chrome
bloquea la autorización.

**Android.** Conecta el teléfono por USB con la depuración habilitada o inicia
el emulador. Ejecuta `flutter devices` y usa su ID en los dos comandos
siguientes. ADB reenvía el puerto para que el navegador llegue al callback
local de Spring Boot. Repite el reenvío si vuelves a conectar el teléfono.
[Reenvío de puertos con ADB](https://developer.android.com/develop/ui/views/layout/webapps/access-local-server)

```powershell
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
& $adb -s ID_DEL_DISPOSITIVO reverse tcp:8080 tcp:8080
flutter run -d ID_DEL_DISPOSITIVO `
  --dart-define=API_BASE_URL=http://127.0.0.1:8080 `
  --dart-define=FIREBASE_ANDROID_APP_ID=ID_ANDROID_FIREBASE `
  --dart-define=FIREBASE_ANDROID_API_KEY=CLAVE_ANDROID_FIREBASE `
  --dart-define=GOOGLE_WEB_CLIENT_ID=CLIENTE.apps.googleusercontent.com
```

Pulsa **Continuar con X**, autoriza y vuelve a la app si el navegador queda
abierto. Comprueba que se abra **Torneos** y que **Configuración → Cerrar
sesión** regrese al formulario. Prueba también la opción **Cancelar** y repite
el intento. La ficha de una cuenta de X muestra **Sin correo registrado**.

Para desplegar el flujo, registra la URL HTTPS de Spring Boot en X y configura
`X_OAUTH_REDIRECT_URI` con esa URL de callback exacta. Flutter usa
`API_BASE_URL` para abrir el flujo. En Android de depuración, las URLs HTTP
abren el navegador en `127.0.0.1` para que coincida con el callback local.
Usa `X_AUTH_BROWSER_URL` si el navegador necesita un origen distinto. Los
intentos en curso duran hasta cinco minutos y se guardan en la memoria del
proceso de Spring Boot. Inicia y completa cada intento en la misma instancia.

El botón usa el logotipo negro del [kit oficial de marca de X](https://about.x.com/en/who-we-are/brand-toolkit).

### Demostración en Android

1. Entra con **Continuar con Google** y deja que el osito termine la celebración.
2. Muestra una portada de Supabase. Busca un torneo por nombre y filtra por temporada.
3. Crea un torneo temporal, cambia su nombre o portada y vuelve a consultarlo.
   Elimínalo después de confirmar el cambio.
4. Detén Spring Boot, vuelve a cargar el catálogo y muestra **Servidor no disponible**.
   Arranca Spring Boot y pulsa **Reintentar**.
5. Abre **Configuración**, muestra el gafete de perfil y cierra sesión.

Para ejecutar la prueba de integración del catálogo con Spring Boot local y un
emulador disponible, usa `flutter test integration_test/tournaments_android_test.dart -d emulator-5554`.

## Hito 1 e integración original

La aplicación existente conserva Firebase Authentication y el oso de Rive.
Después del login muestra datos de football-tournament-management en lugar de
productos de Market.

## Funcionalidades y arquitectura

- Consultar, buscar por nombre, crear y eliminar torneos.
- Consultar, registrar y eliminar equipos de un torneo y jugadores de un equipo.
- Consultar, programar y eliminar partidos entre equipos del mismo torneo.
- Carga, listas vacías, actualización manual, errores, reintentos y cierre de sesión.

La API ofrece `PUT` para editar los datos del torneo. Eliminar un torneo
elimina sus equipos, jugadores y partidos; la interfaz exige confirmación.
Para eliminar equipos con partidos hay que eliminar primero sus partidos.

Antes, ProductsScreen hacía http.get a localhost:8090/products y leía JSON
dinámico. Ahora se reutiliza el paquete http con estas responsabilidades:

```text
lib/config/api_config.dart       URL por plataforma o --dart-define
lib/models/                     Tournament, Team, Player, TournamentMatch
lib/services/football_api.dart   HTTP, JSON UTF-8, timeout y errores
lib/screens/login_screen.dart   Firebase Auth y Rive existentes
lib/screens/tournaments_screen.dart → tournament_screen.dart → team_screen.dart
lib/widgets/                    Listas asíncronas y formularios reutilizables
```

Spring Boot usa Controller → Service → repositorios de dominio → adaptadores
→ Spring Data JPA/PostgreSQL. MapStruct transforma entidades JPA a modelos de
dominio que también sirven como DTO HTTP. No hay un paquete DTO separado ni
Spring Security en este proyecto. No se envían tokens Firebase a la API ni se
cambió la autenticación del backend.

## Contrato utilizado

Spring Boot usa el puerto predeterminado 8080: no existe server.port en la
configuración original. Las rutas de torneos no llevan el prefijo /api.

| Método | Ruta | Uso |
|---|---|---|
| GET, POST | `/tournaments` | Listar / crear torneos |
| GET | `/tournaments/search?name=...` | Buscar torneos |
| PUT | `/tournaments/{id}` | Editar nombre, temporada y portada |
| DELETE | `/tournaments/{id}` | Eliminar torneo |
| GET, POST | `/api/teams/tournament/{tournamentId}` | Consultar / registrar equipos |
| DELETE | `/api/teams/{id}` | Eliminar equipo |
| GET, POST | `/api/players/team/{teamId}` | Consultar / registrar jugadores |
| DELETE | `/api/players/{id}` | Eliminar jugador |
| GET, POST | `/api/matches/tournament/{tournamentId}` | Consultar / programar partidos |
| DELETE | `/api/matches/{id}` | Eliminar partido |

También existen consultas individuales, listados globales de equipos/jugadores/
partidos, búsqueda de torneos por temporada y búsqueda de partidos por equipo.
Se documentan en el README del backend y no hacen falta para esta navegación.

| Modelo | Propiedades JSON reales |
|---|---|
| Tournament | `tournamentId`, `name`, `season`, `imageUrl`, `matches` |
| Team | `teamId`, `name`, `city` (nullable), `tournamentId`, `players` |
| Player | `playerId`, `name`, `number`, `position`, `teamId` |
| TournamentMatch | `matchId`, `homeTeamId`, `homeTeamName`, `awayTeamId`, `awayTeamName`, `scheduledAt` |

Los listados son arrays sin envoltorio. Los POST envían solo campos editables:
nombre/temporada, nombre/ciudad, nombre/dorsal/posición o IDs de equipos/fecha.
Devuelven el objeto con HTTP 201. DELETE responde HTTP 204 sin cuerpo.
`scheduledAt` es LocalDateTime (por ejemplo `2026-11-20T18:30:00`), sin zona
horaria; se conserva la hora suministrada y no se convierte a UTC.

Las consultas filtradas responden 404 sin cuerpo con X-Response-Message cuando
no hay registros. Solo ese caso se transforma en lista vacía. Otros errores
HTTP se muestran, junto con errores de JSON/contrato, conexión y timeout de 15
segundos. No se reintentan automáticamente las escrituras para evitar duplicados.

## Ejecutar ambos proyectos en PowerShell

Requisitos: Flutter compatible con pubspec.yaml, Java 21, PostgreSQL y el archivo
local existente `lib/firebase_options.dart` (ignorado por Git). Se conserva la
variable firebaseOptions que ya utiliza main.dart. Firebase necesita el proveedor
Email/Password habilitado y un usuario válido. No publiques credenciales ni
sustituyas ese archivo por valores inventados.

### Terminal 1: Spring Boot

PostgreSQL debe escuchar en localhost:5432. Si la base aún no existe, créala
con tu usuario PostgreSQL:

```sql
CREATE DATABASE football_tournament_db;
```

```powershell
Set-Location C:\Users\marce\Repos\Front-end\football-tournament-management
$env:DB_USERNAME = 'postgres'
$env:DB_PASSWORD = 'TU_PASSWORD_REAL'
$env:SPRING_PROFILES_ACTIVE = 'dev'
.\mvnw.cmd spring-boot:run
```

La configuración existente usa
`jdbc:postgresql://localhost:5432/football_tournament_db` y las variables
DB_USERNAME/DB_PASSWORD, con fallback postgres/postgres. Hibernate usa
`ddl-auto=update`. Puedes definir SPRING_DATASOURCE_URL para otra base y
SERVER_PORT para otro puerto, ajustando también API_BASE_URL en Flutter.

### Terminal 2: Flutter Web

```powershell
Set-Location C:\Users\marce\Repos\Front-end\Mobile\login_rive_animation
flutter pub get
flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://localhost:8080
```

El perfil dev permite exclusivamente http://localhost:3000 y
http://127.0.0.1:3000. Si usas otro origen, define en la terminal del backend:

```powershell
$env:CORS_ALLOWED_ORIGINS = 'http://localhost:4200,http://192.168.1.50:3000'
```

Reinicia Spring Boot. Se permiten GET/POST/PUT/DELETE/OPTIONS con JSON y se expone
X-Response-Message. No se habilitan credenciales ni comodines. Fuera de dev,
esta configuración CORS está inactiva.

### Android Emulator

```powershell
flutter devices
flutter run -d ID_DEL_EMULADOR --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

10.0.2.2:8080 también es el valor automático para Android. Se conserva INTERNET
y se habilita HTTP local en debug/profile. En release utiliza un backend HTTPS.
Se corrigió el atributo HTTP mal colocado del manifiesto main.

### Windows y teléfono físico

```powershell
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:8080
flutter run -d ID_DEL_DISPOSITIVO --dart-define=API_BASE_URL=http://192.168.1.50:8080
```

Sustituye 192.168.1.50 por la IP LAN del equipo con Spring Boot. Teléfono y equipo
deben compartir red y el firewall debe permitir el puerto 8080. CORS aplica al
navegador, no al cliente nativo. La URL automática Web/Windows es localhost.
Cambiar --dart-define requiere volver a ejecutar Flutter.
La compatibilidad Firebase de cada plataforma depende de tu configuración local
existente; esta integración no cambia los registros de aplicaciones Firebase.

### Comprobación manual

```powershell
Invoke-RestMethod http://localhost:8080/tournaments
```

Inicia sesión con tu usuario Firebase. Crea o abre un torneo, registra dos
equipos, abre uno para registrar jugadores y programa un encuentro desde
Partidos. Una base vacía debe mostrar el mensaje correspondiente.

## Pruebas

```powershell
flutter analyze
flutter test
flutter build web
```

Las pruebas normales usan MockClient para contratos, payloads, rutas, UTF-8,
timeout, errores, carga, listas vacías, reintentos, navegación, creación y
confirmación de eliminaciones. Sustituyen el test obsoleto del contador.

Con Spring Boot y una base de pruebas disponibles:

```powershell
flutter test test/live_api_test.dart --dart-define=RUN_LIVE_API_TESTS=true --dart-define=API_BASE_URL=http://localhost:8080
```

La prueba real crea registros con un identificador único y elimina exclusivamente
esos registros al terminar. Comprueba los cuatro recursos, relaciones anidadas,
ciudades nulas, búsquedas vacías y fechas locales con los modelos Dart reales.
Se omite en flutter test normal. No autentica usuarios en Firebase.

En el backend, configura las variables de la base de pruebas y ejecuta:

```powershell
.\mvnw.cmd -B -ntp test
.\mvnw.cmd -B -ntp -DskipTests package
```

Los tests originales cargan el contexto y necesitan PostgreSQL. Los nuevos tests
CORS verifican origen permitido, origen desconocido e inactividad sin perfil dev.

## Archivos

Rutas relativas a este proyecto Flutter:

| Estado | Archivos |
|---|---|
| Nuevos | `lib/config/api_config.dart`, `lib/services/football_api.dart` |
| Nuevos | `lib/models/tournament.dart`, `team.dart`, `player.dart`, `tournament_match.dart` |
| Nuevos | `lib/screens/tournaments_screen.dart`, `tournament_screen.dart`, `team_screen.dart` |
| Nuevos | `lib/widgets/resource_list.dart`, `action_form.dart` |
| Nuevos | `test/football_api_test.dart`, `football_screens_test.dart`, `live_api_test.dart` |
| Modificados | `lib/main.dart`, `lib/screens/login_screen.dart`, `README.md` |
| Modificados | `android/app/src/main/AndroidManifest.xml`, `android/app/src/debug/AndroidManifest.xml`, `android/app/src/profile/AndroidManifest.xml` |
| Eliminados | `lib/screens/products_screen.dart`, `test/widget_test.dart` |

En el backend se agregan:

- `src/main/java/com/footballtournament/management/web/config/DevelopmentCorsConfiguration.java`
- `src/main/resources/application-dev.properties`
- `src/test/java/com/footballtournament/management/web/config/DevelopmentCorsConfigurationTest.java`

También se modifica su README. No cambian controladores, servicios, entidades,
contratos ni repositorios. Se conservan las dependencias y versiones de ambos
proyectos, así como el archivo local Firebase y el recurso Rive.

## Resultado verificado · 18 de noviembre de 2026

- `flutter pub get`: correcto, sin cambios de dependencias.
- `flutter analyze`: sin incidencias.
- `flutter test`: 12 pruebas aprobadas; prueba HTTP real omitida por defecto.
- `flutter build web`: compilación JavaScript correcta. El dry run de WebAssembly
  informa incompatibilidades de la dependencia existente rive_common; no impide
  la compilación Web normal. No se actualizó Rive para conservar la animación.
- `mvnw.cmd -DskipTests package`: BUILD SUCCESS con Java 21.
- `mvnw.cmd -B -ntp test`: 4 pruebas Java aprobadas, incluidas las de CORS.
- Spring Boot arrancó en el puerto 8080. Su OpenAPI real confirmó las propiedades
  de los cuatro modelos. GET respondió 200, el preflight local 200 y el origen
  externo no configurado 403.
- `flutter test test/live_api_test.dart --dart-define=RUN_LIVE_API_TESTS=true --dart-define=API_BASE_URL=http://localhost:8080`:
  una prueba real aprobada, usando los modelos/servicio Dart contra Spring Boot
  y PostgreSQL. Se crearon, consultaron y eliminaron los cuatro tipos de recurso.
  Una consulta SQL final confirmó cero registros en las cuatro tablas de prueba.

La base local de localhost:5432 estaba activa, pero rechazó las credenciales
predeterminadas del proyecto. Las pruebas se ejecutaron con PostgreSQL 18 en una
instancia aislada, ligada a 127.0.0.1:55432, con datos bajo target (ignorado por
Git). Los procesos temporales Spring Boot/PostgreSQL se detuvieron al terminar.
No se modificó la base original. Debes configurar DB_PASSWORD con la
contraseña correcta para usar tu base habitual. No se ejecutó un login real de
Firebase ni una sesión en Android/Windows; se preservó su implementación y se
verificó la compilación Web junto con las nuevas pantallas.

## Propuestas de commit

```text
feat(mobile): integrate football tournaments teams players and matches
fix(android): correct manifest and allow local HTTP in development
test(mobile): cover football API contracts and resource navigation
feat(api): allow configured Flutter web origins in development
docs: document Flutter and Spring Boot integration setup
```

## Hito 1 · Identidad segura y torneos de fútbol (24 de noviembre de 2026)

Se conserva la navegación Login → Torneos y todas las funciones de fútbol.

- Login valida solo campos vacíos y muestra `Credenciales inválidas` para errores
  de autenticación. Conserva el indicador, los triggers y las esperas de Rive.
- Sign up abre `SignUpScreen` con correo institucional, reglas de contraseña y
  confirmación por campo. Crea la cuenta en Firebase, cierra la sesión automática
  y regresa al Login con confirmación. No guarda usuarios en PostgreSQL.
- Forgot password? abre un diálogo con el correo del Login, valida el formato y
  solicita el correo real a Firebase. La respuesta no revela si existe la cuenta.
- Cerrar sesión desde torneos ejecuta signOut y elimina las rutas
  anteriores con pushAndRemoveUntil.

Para ejecutar el backend de fútbol, utiliza las instrucciones anteriores.
Mantén disponible PostgreSQL y los archivos locales de configuración.
Para ejecutar Flutter:

```powershell
Set-Location C:\Users\marce\Repos\Front-end\Mobile\login_rive_animation
flutter pub get
flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://localhost:8080
```

Para Android Emulator, la API usa automáticamente `http://10.0.2.2:8080`.
En un teléfono físico define API_BASE_URL con la IP local de tu PC.

Comprobaciones de este hito:

```powershell
flutter analyze
flutter test
flutter build web
```

El análisis y la compilación Web pasan. La suite tiene 14 pruebas aprobadas y
3 omitidas: la integración real de fútbol es optativa y las dos pruebas del
Login necesitan la DLL de Rive en el runner Windows. En el navegador se
comprobaron Login vacío, indicador, mensaje genérico con credenciales ficticias,
animación de fallo, ocultación de ojos, visibilidad de contraseña, registro con
errores locales, regreso al Login y apertura del diálogo de recuperación.

Quedan como demostración manual con una cuenta propia: Login exitoso y su
animación, registro real, recepción de correo de recuperación y cierre de sesión.
No se crearon cuentas ni se enviaron correos durante esta implementación.
El dry run Wasm mantiene advertencias preexistentes de rive_common; la salida
JavaScript de Flutter Web compila correctamente. No se cambió la dependencia.

Fútbol pasó sus 4 pruebas con
`mvnw.cmd -B -ntp test` al permitir acceso a PostgreSQL local, y también compiló
con `mvnw.cmd -B -ntp -DskipTests package`. El primer intento de pruebas de
fútbol falló por la restricción de conexión del entorno, no por el código.

Los archivos locales de Firebase y las configuraciones Spring siguen presentes
y fuera del seguimiento de Git. En fútbol se retiró application-dev.properties
del índice con git rm --cached y se añadió su regla de exclusión. Ese cambio
aparece preparado en Git; no se realizó ningún commit ni push. .gitignore no
elimina información del historial: si se publicó una credencial privada,
es necesario reemplazarla en su proveedor.
