// Validación pura de las peticiones a admin-users (sin dependencias, testeable con Deno).

export const CATEGORIES = ["menores", "intermedios", "mayores", "coordinacion"] as const;
export type Category = (typeof CATEGORIES)[number];

export type Request =
  | {
    action: "invite";
    email: string;
    firstNames: string;
    lastNames: string;
    category: Category;
    joinedOn?: string;
    birthDate?: string;
  }
  | { action: "resend_invite"; email: string }
  | { action: "set_active"; userId: string; active: boolean };

export type Parsed = { ok: true; value: Request } | { ok: false; error: string };

const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

function isRealDate(s: string): boolean {
  if (!ISO_DATE.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().startsWith(s);
}

function text(v: unknown, max = 80): string | null {
  if (typeof v !== "string") return null;
  const t = v.trim();
  return t.length > 0 && t.length <= max ? t : null;
}

export function parseRequest(body: unknown): Parsed {
  if (typeof body !== "object" || body === null) {
    return { ok: false, error: "Cuerpo inválido." };
  }
  const b = body as Record<string, unknown>;

  switch (b.action) {
    case "invite": {
      const email = text(b.email, 254)?.toLowerCase();
      if (!email || !EMAIL.test(email)) return { ok: false, error: "Correo inválido." };
      const firstNames = text(b.firstNames);
      const lastNames = text(b.lastNames);
      if (!firstNames || !lastNames) {
        return { ok: false, error: "Nombres y apellidos son obligatorios." };
      }
      if (!CATEGORIES.includes(b.category as Category)) {
        return { ok: false, error: "Categoría inválida." };
      }
      for (const k of ["joinedOn", "birthDate"] as const) {
        if (b[k] !== undefined && b[k] !== null && !(typeof b[k] === "string" && isRealDate(b[k] as string))) {
          return { ok: false, error: `Fecha inválida (${k}). Usa AAAA-MM-DD.` };
        }
      }
      return {
        ok: true,
        value: {
          action: "invite",
          email,
          firstNames,
          lastNames,
          category: b.category as Category,
          joinedOn: (b.joinedOn as string | undefined) ?? undefined,
          birthDate: (b.birthDate as string | undefined) ?? undefined,
        },
      };
    }
    case "resend_invite": {
      const email = text(b.email, 254)?.toLowerCase();
      if (!email || !EMAIL.test(email)) return { ok: false, error: "Correo inválido." };
      return { ok: true, value: { action: "resend_invite", email } };
    }
    case "set_active": {
      if (typeof b.userId !== "string" || !UUID.test(b.userId)) {
        return { ok: false, error: "Usuario inválido." };
      }
      if (typeof b.active !== "boolean") return { ok: false, error: "Estado inválido." };
      return { ok: true, value: { action: "set_active", userId: b.userId, active: b.active } };
    }
    default:
      return { ok: false, error: "Acción no soportada." };
  }
}
