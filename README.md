# Acólitos San Juan Macías

App móvil (Flutter) para la gestión del grupo de acólitos de la parroquia San Juan Macías:
calendario de misas, avisos, asistencias, calendario personal, perfil y panel de administración.

## Stack

- **Flutter / Dart** (Riverpod, go_router).
- **Supabase**: Auth, PostgreSQL con RLS, Storage (fotos), Realtime y una Edge Function.
- No hay backend propio: toda la autorización vive en RLS y en funciones SQL.

## Estructura

```
lib/
  core/        tema, router, widgets compartidos, utilidades (hora de Lima), errores
  features/    auth · masses · announcements · attendance · personal_events
               schedule (horario semanal y disponibilidad) · liturgy (calendario litúrgico)
               profile · admin · notifications   (domain / data / presentation)
supabase/
  migrations/  esquema, RLS, RPC, storage, realtime (aplicar en orden)
  functions/   admin-users (invitar, reenviar, activar/desactivar cuentas)
  tests/       pruebas SQL (matriz RLS, admin_save_mass)
test/          unit, widget y golden tests
```

## Puesta en marcha

Requisitos: Flutter estable 3.50.x (el `pubspec.lock` exige ≥ 3.47), JDK 17 para Android.

```bash
cp env/dev.json.example env/dev.json   # completa URL y clave publishable
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

`env/*.json` y `.env` están ignorados por git. En la app **solo** va la clave
*publishable/anon*; la `service_role` nunca debe incluirse.

## Pruebas

```bash
flutter analyze
flutter test                          # todo, incluidos los golden (generados en Windows)
flutter test --exclude-tags golden    # lo que corre en CI
deno test supabase/functions/admin-users/validate_test.ts
```

Pruebas SQL (cada una termina con una excepción que revierte todo; el informe va en el
mensaje y "fallos" debe venir vacío). Ejecutar con `supabase db query -f <archivo>` o desde el
SQL editor:

- `supabase/tests/rls_matrix.sql`: roles, RLS, ventana de asistencia, storage, notificaciones.
- `supabase/tests/admin_save_mass.sql`: guardado transaccional de misas y sus notificaciones.
- `supabase/tests/weekly_schedule.sql`: disponibilidad, borradores, mínimo un acólito al publicar y descarte.

### Pruebas E2E (app real + Supabase local)

`integration_test/app_e2e_test.dart` maneja la app como un usuario, contra un Supabase local
con las migraciones del repo:

- **Admin**: programa una misa y asigna acólitos, publica un aviso fijado y corrige una asistencia.
- **Acólito**: ve el aviso y las notificaciones, crea un evento personal con recordatorio, registra su
  asistencia (no puede en una misa futura) y edita su contacto.
- **Horario semanal**: sin disponibilidad suficiente no se puede publicar; el acólito marca sus horarios,
  el admin genera el borrador y lo publica.
- **Invitación**: canjea el código, crea la contraseña y la sesión se mantiene al reabrir la app.

Requisitos: Docker, [Supabase CLI](https://supabase.com/docs/guides/local-development) 3.x, `psql` y
`python3`. En escritorio Linux, además, `clang cmake ninja-build pkg-config libgtk-3-dev xvfb`.

```bash
supabase start          # usa supabase/config.jsonc (solo invitaciones, plantillas con código)
scripts/e2e/run.sh      # siembra datos (scripts/e2e/seed.sh) y ejecuta el test en escritorio Linux
```

Es lo que corre el job `e2e` del CI, que sube una captura por paso como artefacto (`e2e-capturas`).
`seed.sh` solo acepta un Supabase local y solo toca usuarios `@acolitos-e2e.pe` y filas con "E2E"
en el título. Con `E2E_SHOTS_DIR=/ruta` se guardan capturas también en local.

En el **emulador de Android** (sin verificar: el manifiesto bloquea HTTP en claro, así que puede
hacer falta una configuración de red de depuración para llegar a `http://10.0.2.2`):

```bash
E2E_DEVICE=emulator-5554 E2E_API_HOST=10.0.2.2 scripts/e2e/run.sh
```

## Horario semanal

1. **Horario base** (Admin → Horario semanal → Horario base): de lunes a sábado 19:00 y los domingos
   08:00, 10:00, 12:00, 18:00 y 19:30. El admin puede agregar o quitar horarios.
2. **Disponibilidad**: cada acólito marca en *Perfil → Mi disponibilidad* los horarios exactos en los que
   puede. El admin también puede editarla desde la ficha del acólito (*Acólitos → Disponibilidad*).
3. **Generar borrador**: por defecto, la semana que empieza el próximo lunes (las flechas cambian de
   semana). Cada acólito queda en una de las misas que marcó ese día; primero se busca cubrir todas las
   misas y, si no alcanzan los acólitos, alguien que la marcó cubre más de una. Sin máximo.
4. **Revisar**: cada misa se abre y se edita como siempre (asignar o quitar acólitos). Mientras es
   borrador los acólitos no la ven y nadie recibe notificaciones.
5. **Publicar**: solo si todas las misas tienen al menos un acólito; si no, se indica cuáles faltan.
   Al publicar, cada asignado recibe "Nueva misa asignada". *Descartar borrador* borra solo los borradores.

Cada día muestra su nombre litúrgico (`lib/features/liturgy/liturgical_calendar.dart`): domingos y
tiempos, solemnidades y fiestas, incluidas Santa Rosa de Lima, San Martín de Porres y San Juan Macías
(patrono de la parroquia). Las memorias del santoral no se incluyen. La Ascensión y Corpus Christi se
celebran en domingo (constantes `ascensionOnSunday` y `corpusChristiOnSunday`).

## Base de datos y funciones

```bash
supabase link --project-ref <ref>
supabase db push                                  # aplica supabase/migrations en orden
supabase secrets set INVITE_REDIRECT_URL=pe.sanjuanmacias.acolitos://auth-callback
supabase functions deploy admin-users             # verify_jwt activado
```

`admin-users` valida el JWT del llamador y exige rol administrador antes de usar `service_role`
(que solo existe como secret de la función).

> **Historial de migraciones en producción.** Producción registró las migraciones con versiones
> distintas a los nombres de archivo (p. ej. `20261101145616_core_profiles` frente a
> `20261101000001_core_profiles.sql`). Antes de usar `supabase db push`, compara con
> `supabase migration list` y alinea el historial con `supabase migration repair`; si no,
> intentará reaplicar las ya aplicadas. Las 0008 y 0009 se aplicaron el 30/11/2026.
>
> Cada función nueva necesita `revoke execute ... from public, anon` explícito: el
> `alter default privileges` de la 0006 no quita el permiso que Postgres da a `PUBLIC`.
> `supabase/tests/weekly_schedule.sql` lo comprueba.

### Primer administrador

Las cuentas se crean por invitación, así que el primer admin se promueve desde el SQL editor
(contexto de servidor, el trigger de protección lo permite):

```sql
update public.profiles set role = 'admin' where id = '<uuid del usuario>';
```

## Checklist de despliegue

Pasos manuales en el panel de Supabase (no se pueden versionar):

- [ ] **Auth → Email Templates**: pegar `supabase/email-templates/recovery.html` ("Reset Password") e
      `invite.html` ("Invite user"). La app usa **códigos** (`{{ .Token }}`), no enlaces: los escáneres de
      correo (Gmail) abren los enlaces de un solo uso antes que el usuario y los dejan inválidos.
- [ ] **Auth → Sign In / Providers → Email**: "Email OTP Expiration" en 86400 s para que las invitaciones no venzan
      el mismo día; la longitud por defecto (6) es la que espera la app (acepta 6–10).
- [ ] **Auth → Sign In / Providers**: desactivar "Allow new users to sign up" (solo invitaciones).
- [ ] **Auth → URL Configuration**: `Site URL` real (no `localhost:3000`) y `pe.sanjuanmacias.acolitos://auth-callback` en Redirect URLs.
- [ ] **Auth → Password security**: activar *Leaked password protection* (requiere plan Pro).
- [ ] **Auth → SMTP**: configurar un SMTP propio (el de Supabase tiene límite bajo de correos).
- [ ] **Storage**: confirmar que `avatars` es privado (límite 2 MB, JPG/PNG/WebP).
- [ ] Ejecutar la matriz RLS y revisar `get_advisors` (security / performance) tras cada cambio de esquema.
- [ ] Hacer backup / activar PITR antes de cargar datos reales.

### Firma y build de Android

1. Crear el keystore (una sola vez, **guardarlo fuera del repo** y con copia de seguridad):
   ```bash
   keytool -genkey -v -keystore acolitos-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias acolitos
   ```
2. Crear `android/key.properties` (ignorado por git):
   ```
   storeFile=C:/ruta/segura/acolitos-release.jks
   storePassword=...
   keyAlias=acolitos
   keyPassword=...
   ```
3. Compilar con la configuración de producción:
   ```bash
   flutter build appbundle --release --dart-define-from-file=env/prod.json
   ```
   Sin `key.properties`, Gradle firma con la clave de debug y avisa: **ese build no sirve para publicar**.

`android/gradle.properties` fija `org.gradle.java.home` a una ruta de Windows; ajústala (o muévela a
`~/.gradle/gradle.properties`) si compilas en otra máquina.

### Descarga e instalación para el grupo

Ver [`docs/DISTRIBUCION.md`](docs/DISTRIBUCION.md): APK desde la página de descarga con aviso de
actualización (Android) y TestFlight (iPhone, en pausa). Cambios por versión en
[`CHANGELOG.md`](CHANGELOG.md).

### iOS

Configurado (permiso de galería, esquema de enlace de invitación) pero no verificado desde Windows.
Hace falta una Mac para compilar, firmar y comprobar notificaciones locales y el enlace de invitación.

## Seguridad: decisiones y límites

- **RLS en todas las tablas**; `anon` sin acceso. Las columnas sensibles de `profiles` y
  `profile_private` las protege un trigger (el acólito solo edita teléfono, dirección y foto).
- **Ventana de asistencia** (día de la misa → +7 días, hora de Lima) se aplica en la base; la UI solo la refleja.
- **Notificaciones** las crean triggers `SECURITY DEFINER`; el cliente solo puede marcarlas leídas o borrarlas.
- `is_admin()` e `is_active_member()` son ejecutables por `authenticated` a propósito: las políticas RLS las
  necesitan y solo devuelven un booleano sobre el propio usuario (aviso `0029` del linter, aceptado).
- Android: `allowBackup=false` (los tokens de sesión no entran en copias de seguridad) y tráfico en claro desactivado.
- Notificaciones: solo locales (recordatorios) e in-app con Realtime. No hay push (FCM/APNs) con la app cerrada.
