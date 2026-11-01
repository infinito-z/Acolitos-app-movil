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
               profile · admin · notifications   (domain / data / presentation)
supabase/
  migrations/  esquema, RLS, RPC, storage, realtime (aplicar en orden)
  functions/   admin-users (invitar, reenviar, activar/desactivar cuentas)
  tests/       pruebas SQL (matriz RLS, admin_save_mass)
test/          unit, widget y golden tests
```

## Puesta en marcha

Requisitos: Flutter estable (3.38.x), JDK 17 para Android.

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

## Base de datos y funciones

```bash
supabase link --project-ref <ref>
supabase db push                                  # aplica supabase/migrations en orden
supabase secrets set INVITE_REDIRECT_URL=pe.sanjuanmacias.acolitos://auth-callback
supabase functions deploy admin-users             # verify_jwt activado
```

`admin-users` valida el JWT del llamador y exige rol administrador antes de usar `service_role`
(que solo existe como secret de la función).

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
