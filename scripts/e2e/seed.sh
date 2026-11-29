#!/usr/bin/env bash
# Siembra datos de prueba en el Supabase LOCAL para integration_test/app_e2e_test.dart
# y escribe env/e2e.json (URL, clave publishable y datos del test).
#
# Requisitos: `supabase start` corriendo en este repo, curl, psql y python3.
# Es idempotente: borra y recrea solo lo suyo (usuarios @acolitos-e2e.pe y
# filas cuyo título empieza por "E2E").
#
# Variables opcionales:
#   SUPABASE      comando del CLI (por defecto: supabase)
#   E2E_API_HOST  host que verá la app (por defecto 127.0.0.1; en el emulador
#                 de Android el host de la PC es 10.0.2.2)
set -euo pipefail
cd "$(dirname "$0")/../.."

SUPABASE=${SUPABASE:-supabase}
PASSWORD='E2e-Prueba-2026'
DOMAIN='acolitos-e2e.pe'
INVITE_EMAIL="ana@$DOMAIN"

status=$($SUPABASE status -o json 2>/dev/null | sed -n '/^{/,$p')
field() { python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get(sys.argv[2], ""))' "$status" "$1"; }
API=$(field API_URL)
DB=$(field DB_URL)
SERVICE=$(field SERVICE_ROLE_KEY)
PUBLISHABLE=$(field PUBLISHABLE_KEY)
[ -n "$PUBLISHABLE" ] || PUBLISHABLE=$(field ANON_KEY)

# Nunca contra un proyecto remoto: este script borra usuarios.
case "$API" in
  http://127.0.0.1:*|http://localhost:*) ;;
  *) echo "Se esperaba un Supabase local (supabase start); API_URL='$API'" >&2; exit 1 ;;
esac

sql() { psql "$DB" -v ON_ERROR_STOP=1 -qAt "$@"; }

echo "→ Limpiando datos E2E anteriores"
sql <<SQL
delete from public.announcements where title like '%E2E%';
delete from public.masses where title like 'E2E%' or title like '%E2E%';
-- Semanas generadas por el planificador en corridas anteriores.
delete from public.masses m using auth.users u
  where m.created_by = u.id and u.email like '%@$DOMAIN';
delete from auth.users where email like '%@$DOMAIN';
SQL

auth_admin() {
  curl -sf -X POST "$API/auth/v1/admin/$1" \
    -H "apikey: $SERVICE" -H "Authorization: Bearer $SERVICE" \
    -H 'Content-Type: application/json' -d "$2"
}

create_user() { # email nombres apellidos categoría
  auth_admin users "{\"email\":\"$1\",\"password\":\"$PASSWORD\",\"email_confirm\":true,
    \"user_metadata\":{\"first_names\":\"$2\",\"last_names\":\"$3\",\"category\":\"$4\",\"birth_date\":\"2010-05-04\"}}" >/dev/null
  echo "  usuario $1"
}

echo "→ Creando usuarios"
create_user "admin@$DOMAIN" "Rosa" "Quispe Huamán" coordinacion
create_user "juan@$DOMAIN" "Juan" "Pérez Rojas" mayores
create_user "maria@$DOMAIN" "María" "López Díaz" intermedios

echo "→ Misas y asistencias de prueba"
sql <<SQL
-- Contexto de servidor: el trigger de columnas protegidas permite el cambio de rol.
update public.profiles p set role = 'admin'
  from auth.users u where u.id = p.id and u.email = 'admin@$DOMAIN';

with m as (
  insert into public.masses (starts_at, kind, title) values
    (now() - interval '12 days', 'dominical', 'E2E · Misa dominical (hace 12 días)'),
    (now() - interval '2 days',  'semana',    'E2E · Misa de semana (hace 2 días)'),
    (now() + interval '3 days',  'dominical', 'E2E · Misa dominical próxima')
  returning id
)
insert into public.mass_assignments (mass_id, acolyte_id)
select m.id, p.id from m, public.profiles p join auth.users u on u.id = p.id
where u.email in ('juan@$DOMAIN', 'maria@$DOMAIN');

insert into public.attendance (mass_id, acolyte_id, status)
select m.id, u.id, 'asistio' from public.masses m, auth.users u
where m.title = 'E2E · Misa dominical (hace 12 días)' and u.email = 'juan@$DOMAIN';

-- María puede en todos los horarios base salvo lunes 19:00 y domingo 08:00:
-- esos dos solo se cubren cuando Juan marca su disponibilidad en el test.
insert into public.acolyte_availability (acolyte_id, slot_id)
select u.id, s.id from auth.users u, public.mass_slots s
where u.email = 'maria@$DOMAIN'
  and not (s.weekday = 1 and s.starts_at = '19:00')
  and not (s.weekday = 7 and s.starts_at = '08:00');

-- Las asignaciones sembradas no deben aparecer como notificaciones nuevas.
delete from public.notifications n using auth.users u
where n.recipient_id = u.id and u.email like '%@$DOMAIN';
SQL

echo "→ Invitación con código para $INVITE_EMAIL"
OTP=$(auth_admin generate_link "{\"type\":\"invite\",\"email\":\"$INVITE_EMAIL\",
  \"data\":{\"first_names\":\"Ana\",\"last_names\":\"Torres\",\"category\":\"menores\",\"must_set_password\":true}}" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["email_otp"])')

HOST=${E2E_API_HOST:-127.0.0.1}
APP_URL=$(echo "$API" | sed -E "s#//(127\.0\.0\.1|localhost)#//$HOST#")
mkdir -p env
cat > env/e2e.json <<JSON
{
  "SUPABASE_URL": "$APP_URL",
  "SUPABASE_ANON_KEY": "$PUBLISHABLE",
  "E2E_PASSWORD": "$PASSWORD",
  "E2E_INVITE_EMAIL": "$INVITE_EMAIL",
  "E2E_INVITE_OTP": "$OTP"
}
JSON
echo "✓ Datos listos. Configuración en env/e2e.json (ignorado por git)."
