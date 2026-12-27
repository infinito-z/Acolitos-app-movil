# Distribución: descarga para Android e iPhone

Página de descarga: **https://infinito-z.github.io/Acolitos-app-movil/** (código en `site/`).

Vive en este mismo repositorio: es público, así que GitHub Pages es gratis, y el release, la página y el
aviso dentro de la app comparten la misma versión. `pages.yml` la publica con cada cambio de `site/` en
`main` y después de cada release. Hasta el primer release, el botón de Android dice "Próximamente".

## Android (APK desde la página)

### Configuración única

1. **Keystore de release** (guárdalo fuera del repo y con copia de seguridad; si lo pierdes,
   nadie podrá actualizar sin desinstalar):
   ```bash
   keytool -genkey -v -keystore acolitos-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias acolitos
   ```
2. **Secrets** en GitHub → Settings → Secrets and variables → Actions:

   | Secret | Valor |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | `base64 -w0 acolitos-release.jks` (en Windows: `certutil -encode` o `[Convert]::ToBase64String([IO.File]::ReadAllBytes("acolitos-release.jks"))`) |
   | `ANDROID_STORE_PASSWORD` | contraseña del keystore |
   | `ANDROID_KEY_ALIAS` | `acolitos` |
   | `ANDROID_KEY_PASSWORD` | contraseña de la clave |
   | `SUPABASE_URL` | URL del proyecto |
   | `SUPABASE_ANON_KEY` | clave publishable (nunca la service_role) |
3. **GitHub Pages**: Settings → Pages → Source: **GitHub Actions**.

### Publicar una versión

1. Sube `version:` en `pubspec.yaml` (p. ej. `1.0.1+2`). El número tras `+` **siempre debe aumentar**:
   la app compara ese número para saber si hay actualización.
2. Anota los cambios en `CHANGELOG.md` y lleva todo a `main`.
3. `git tag v1.0.1 && git push origin v1.0.1` (la etiqueta debe coincidir con la versión).
4. El workflow `Release Android` compila el APK firmado, crea el release con `acolitos.apk` y
   `version.json`, y lanza `pages.yml` para actualizar la página.

### Cómo se actualizan los usuarios

Al abrir Inicio, la app descarga `version.json`. Si el `build` publicado es mayor que el instalado,
muestra "Nueva versión" con un botón que abre el APK. El usuario lo instala encima y conserva sus datos.
Solo funciona si todas las versiones se firman con el mismo keystore. Los fallos de red se ignoran en silencio.

## iPhone (en pausa)

Apple no permite instalar un archivo suelto desde una web. Opciones reales:

| Opción | Requisitos | Notas |
|---|---|---|
| **TestFlight** (recomendada) | Apple Developer Program (US$99/año), una Mac o CI con macOS | Link público para hasta 10 000 testers; cada build dura 90 días |
| App Store | Lo mismo + revisión de Apple | Publicación normal |
| Ad Hoc | Registrar UDID de cada iPhone (máx. 100) | Poco práctico |

### Pasos para TestFlight

1. Inscribirse en el Apple Developer Program.
2. En App Store Connect, crear la app con el bundle id `pe.sanjuanmacias.acolitos`.
3. Compilar y subir (necesita macOS; el proyecto en `ios/` aún no se ha verificado):
   ```bash
   flutter build ipa --release --dart-define-from-file=env/prod.json
   ```
   Subir el `.ipa` con Transporter, o automatizarlo con Codemagic / GitHub Actions (runner `macos-latest`)
   usando una clave de API de App Store Connect.
4. En TestFlight, crear un grupo externo y activar **Enlace público**.
5. Pegar ese enlace en `site/version.json` → `testflightUrl` y llevarlo a `main`: el botón "Próximamente" de la
   página pasa a "Abrir en TestFlight". Las actualizaciones llegan solas por TestFlight.

Alternativa sin pagar: ninguna con la app nativa. Una versión web (PWA) exigiría añadir el destino web
a Flutter y adaptar los recordatorios locales, que no existen en web.
