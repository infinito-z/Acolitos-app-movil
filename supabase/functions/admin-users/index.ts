// Edge Function admin-users: operaciones que requieren service_role y por eso viven en el servidor.
//  - invite:        invita a un acólito por correo (crea auth.users -> trigger crea el perfil)
//  - resend_invite: reenvía la invitación
//  - set_active:    activa/desactiva una cuenta (ban en Auth + profiles.is_active)
// La clave service_role solo existe como secret de la función; nunca llega a Flutter.
import { createClient } from "npm:@supabase/supabase-js@2";
import { parseRequest } from "./validate.ts";

const REDIRECT_TO = Deno.env.get("INVITE_REDIRECT_URL") ?? "pe.sanjuanmacias.acolitos://auth-callback";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Método no permitido." });

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  // 1) Quién llama: se valida con su propio JWT.
  const authHeader = req.headers.get("Authorization") ?? "";
  const asCaller = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await asCaller.auth.getUser();
  if (userError || !userData.user) return json(401, { error: "No autenticado." });
  const caller = userData.user;

  // 2) Debe ser administrador activo (is_admin() se evalúa con el JWT del llamador).
  const { data: isAdmin, error: adminError } = await asCaller.rpc("is_admin");
  if (adminError || isAdmin !== true) return json(403, { error: "Solo el administrador puede hacer esto." });

  // 3) Entrada validada.
  let raw: unknown;
  try {
    raw = await req.json();
  } catch {
    return json(400, { error: "JSON inválido." });
  }
  const parsed = parseRequest(raw);
  if (!parsed.ok) return json(400, { error: parsed.error });
  const request = parsed.value;

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    switch (request.action) {
      case "invite": {
        const { data, error } = await admin.auth.admin.inviteUserByEmail(request.email, {
          redirectTo: REDIRECT_TO,
          data: {
            first_names: request.firstNames,
            last_names: request.lastNames,
            category: request.category,
            joined_on: request.joinedOn,
            birth_date: request.birthDate,
            must_set_password: true,
          },
        });
        if (error) {
          const already = /already|registered|exists/i.test(error.message);
          return json(already ? 409 : 400, {
            error: already ? "Ya existe una cuenta con ese correo." : "No se pudo enviar la invitación.",
          });
        }
        return json(200, { ok: true, userId: data.user?.id });
      }

      case "resend_invite": {
        const { error } = await admin.auth.admin.inviteUserByEmail(request.email, { redirectTo: REDIRECT_TO });
        if (error) return json(400, { error: "No se pudo reenviar la invitación." });
        return json(200, { ok: true });
      }

      case "set_active": {
        if (request.userId === caller.id) {
          return json(400, { error: "No puedes desactivar tu propia cuenta." });
        }
        const { error: banError } = await admin.auth.admin.updateUserById(request.userId, {
          ban_duration: request.active ? "none" : "876000h",
        });
        if (banError) return json(400, { error: "No se pudo actualizar la cuenta." });
        const { error: profileError } = await admin
          .from("profiles")
          .update({ is_active: request.active })
          .eq("id", request.userId);
        if (profileError) return json(500, { error: "No se pudo actualizar el perfil." });
        return json(200, { ok: true });
      }
    }
  } catch (_e) {
    return json(500, { error: "Error interno." });
  }
  return json(400, { error: "Acción no soportada." });
});
