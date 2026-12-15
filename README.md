<p align="center"><img src="docs/icon.png" width="128" alt="Icono de Redmine Time Widget"></p>

# Redmine Time Widget

App nativa de macOS (SwiftUI + WidgetKit) que muestra tus estadísticas de Redmine de un vistazo, con un widget de escritorio translúcido de anillos al estilo del widget de Baterías de Apple.

<p align="center">
  <img src="docs/widget-small.png" width="200" alt="Widget pequeño">
  <img src="docs/widget-medium.png" width="380" alt="Widget mediano">
</p>
<p align="center"><img src="docs/dashboard.png" width="620" alt="Dashboard"></p>

## Qué hace (v1)

**Dashboard** (ventana translúcida, SF Symbols y tarjetas al estilo de Ajustes del Sistema):

| Estadística | Cómo se calcula |
| --- | --- |
| Horas registradas hoy | Suma de tus `time_entries` con `spent_on` = hoy |
| Horas registradas esta semana | Suma de tus `time_entries` de lunes a hoy |
| Tickets resueltos hoy / esta semana | Tickets que **tú** moviste a un estado "resuelto" (p. ej. DONE) hoy / desde el lunes, según el historial del ticket |
| En progreso | Tickets asignados a ti en estados "en progreso" |
| Por hacer | Tickets asignados a ti en estados "por hacer" (p. ej. NEW / To Do) |

Los anillos de horas llegan al 100 % con **6 h al día** y **30 h a la semana**, y se ponen en verde al cumplir la meta.

**Widget de escritorio** (pequeño y mediano): dos anillos, horas de hoy (meta 6 h) y horas de la semana (meta 30 h). Se actualiza cada 15 minutos, a medianoche, y cada vez que la app refresca.

**Primer arranque:** la app pide la URL de tu Redmine y tu clave de acceso API (Redmine › *Mi cuenta* › *Clave de acceso API*). La clave se guarda en el **Llavero** de macOS, nunca en texto plano.

**Ajustes (⌘,):** cuenta, cerrar sesión y qué estados cuentan como *En progreso*, *Por hacer* y *Resuelto*. Se detectan solos por nombre (IN PROGRESS, NEW, To Do, DONE, RELEASE READY, CLOSED…), pero se pueden ajustar si tu Redmine usa otros nombres.

## Descargar (sin compilar)

Descarga el `.zip` de la última versión en **[Releases](https://github.com/dnielpy/redmine-time-widget/releases/latest)**, descomprímelo y arrastra **Redmine Time Widget.app** a `/Aplicaciones`.

Hay dos tipos de build, según cómo se haya firmado:

| Archivo | Firma | Qué funciona |
| --- | --- | --- |
| `RedmineTimeWidget-X.Y.Z.zip` | Developer ID + notarizada por Apple | App y widget. Se abre sin avisos. |
| `RedmineTimeWidget-X.Y.Z-adhoc.zip` | Ad-hoc (sin cuenta de Apple de pago) | Solo la app (dashboard). macOS **no muestra el widget** de apps sin firma de Apple. |

### Abrir un build ad-hoc

macOS bloqueará la app la primera vez ("no se puede verificar el desarrollador"). Para abrirla:

1. Haz doble clic en la app y pulsa **OK** en el aviso.
2. Ve a **Ajustes del Sistema › Privacidad y seguridad**, baja hasta *Seguridad* y pulsa **Abrir igualmente** junto a "Redmine Time Widget". Confirma con tu contraseña.

> En macOS 15 Sequoia y posteriores ya no basta con clic derecho › Abrir: hay que usar *Abrir igualmente*. En macOS 14 sí sirve **clic derecho › Abrir › Abrir**.

O, desde Terminal, quita la cuarentena y ábrela:

```bash
xattr -dr com.apple.quarantine "/Applications/Redmine Time Widget.app"
open "/Applications/Redmine Time Widget.app"
```

¿Quieres también el widget sin build notarizado? Compílala tú con tu Apple ID gratuito (abajo): tarda unos minutos.

## Compilar tú mismo

### Requisitos

- macOS 14 Sonoma o superior
- Xcode 15 o superior (recomendado Xcode 26)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Un Apple ID en Xcode (sirve el gratuito) para firmar: **macOS no muestra widgets de apps sin firmar**

### Compilar e instalar

```bash
git clone https://github.com/dnielpy/redmine-time-widget.git
cd redmine-time-widget

# 1. Tu Team ID (Xcode › Settings › Accounts › tu equipo)
cp Config/Local.xcconfig.example Config/Local.xcconfig
open -e Config/Local.xcconfig       # cambia ABCDE12345 por tu Team ID

# 2. Generar el proyecto y abrirlo
make open                            # = xcodegen generate && open RedmineTimeWidget.xcodeproj
```

En Xcode, elige el esquema **RedmineTimeWidget** y pulsa **⌘R**. La primera vez Xcode puede pedirte permiso para crear los perfiles de firma: acepta.

Para tenerla instalada de verdad: **Product › Archive › Distribute App › Custom › Copy App** y arrastra `Redmine Time Widget.app` a `/Aplicaciones`. (O `make build` y copia la app de `build/Build/Products/Release/`.)

## Añadir el widget

1. Abre la app una vez y conéctate a Redmine.
2. Clic derecho en el escritorio › **Editar widgets…**
3. Busca **Redmine Time Widget**, elige pequeño o mediano y arrástralo al escritorio.

> El efecto transparente lo aplica macOS: WidgetKit no permite desenfoques propios, así que el widget usa el fondo estándar del sistema, que se vuelve translúcido/vibrante sobre el escritorio (y de vidrio en macOS 26). El estilo de los widgets se ajusta en Ajustes del Sistema › Escritorio y Dock.

## Tests

```bash
make test
```

## Publicar una versión

El workflow [`.github/workflows/release.yml`](.github/workflows/release.yml) compila, empaqueta y sube el `.zip` a GitHub Releases:

```bash
git tag v1.0.0 && git push origin v1.0.0
```

(o **Actions › Release › Run workflow** con la etiqueta). La versión de la app se toma de la etiqueta.

- **Sin secretos** publica el build ad-hoc (solo la app).
- **Con cuenta de Apple Developer (99 USD/año)** firma con Developer ID y notariza, y el widget funciona en cualquier Mac. Añade en *Settings › Secrets and variables › Actions*:

  | Secreto | Qué es |
  | --- | --- |
  | `APPLE_TEAM_ID` | Tu Team ID (developer.apple.com › Membership) |
  | `ASC_KEY_ID`, `ASC_ISSUER_ID` | Clave API de App Store Connect (*Users and Access › Integrations › Keys*), con rol **Admin** para que Xcode cree los certificados y perfiles |
  | `ASC_KEY_P8` | Contenido del archivo `AuthKey_XXXX.p8` |
  | `DEVELOPER_ID_P12_BASE64`, `DEVELOPER_ID_P12_PASSWORD` | Opcional: tu certificado *Developer ID Application* exportado (`base64 -i cert.p12`). Sin él, Xcode usa la firma gestionada en la nube |

También puedes generar el `.zip` en tu Mac y subirlo a mano:

```bash
scripts/build-release.sh 1.0.0                        # ad-hoc
SIGNING=developer-id APPLE_TEAM_ID=ABCDE12345 NOTARY_PROFILE=rtw \
  scripts/build-release.sh 1.0.0                      # Developer ID + notarización
gh release create v1.0.0 build/release/*.zip --generate-notes
```

(`NOTARY_PROFILE` se crea una vez con `xcrun notarytool store-credentials rtw`.)

## Arquitectura

```
App/      Ventana principal: onboarding, dashboard, ajustes (SwiftUI)
Widget/   Extensión WidgetKit (anillos pequeño y mediano)
Shared/   Cliente Redmine, cálculo de estadísticas, Llavero, App Group, anillo
Tests/    Tests unitarios de la lógica (mapeo de estados, fechas, resueltos)
project.yml  Definición del proyecto para XcodeGen
```

- La app y el widget comparten un **App Group** (`<TeamID>.com.dnielpy.redminetimewidget`): ahí van la URL, el mapeo de estados y la última foto de las estadísticas. La API key se comparte por el Llavero usando ese mismo grupo.
- El widget pide las horas a Redmine directamente. Si no hay red, enseña la última foto que guardó la app.

### ¿Y el MCP de Redmine?

El "motor" se basa en [mcp-server-redmine](https://github.com/jesusr00/mcp-server-redmine): la app usa **exactamente las mismas llamadas a la API REST** que ese servidor (`/users/current.json`, `/time_entries.json`, `/issues.json`, `/issues/:id.json?include=journals`, `/issue_statuses.json`, con la cabecera `X-Redmine-API-Key`), reescritas en Swift en `Shared/RedmineClient.swift`.

No se lanza el MCP como proceso porque:

1. El MCP es un servidor Node.js que habla por stdio. Un widget de macOS corre en sandbox y **no puede lanzar procesos** (ni `npx`), así que el widget no podría usarlo.
2. Obligaría a tener Node instalado y a empaquetar un runtime dentro de la app.
3. Para "tickets resueltos" hacen falta filtros que la herramienta `redmine_list_issues` del MCP no expone (`assigned_to_id=me`, `updated_on>=fecha`, historial de estados), y la API REST sí.

Si en el futuro el MCP ofrece un transporte HTTP, se podría añadir como fuente de datos alternativa detrás de la misma interfaz (`StatsService`).

## Notas

- "Resuelto" = transición de un estado no resuelto a uno resuelto hecha por ti. Si otra persona cierra después el ticket, no se cuenta dos veces.
- La semana empieza el lunes y usa la zona horaria del Mac.
- Las metas (6 h / 30 h) están en `Shared/Models.swift` (`Goals`).
