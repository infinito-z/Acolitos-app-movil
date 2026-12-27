// Ejecutar con: deno test supabase/functions/admin-users/validate_test.ts
import { parseRequest } from "./validate.ts";

function assert(cond: boolean, msg: string) {
  if (!cond) throw new Error(msg);
}

const validInvite = {
  action: "invite",
  email: "  Mateo@Correo.PE ",
  firstNames: "Mateo Alonso",
  lastNames: "Quispe Vargas",
  category: "mayores",
  joinedOn: "2021-02-20",
};

Deno.test("invite válido normaliza el correo", () => {
  const r = parseRequest(validInvite);
  assert(r.ok && r.value.action === "invite" && r.value.email === "mateo@correo.pe", "debe normalizar");
});

Deno.test("invite rechaza categoría, correo y fechas inválidas", () => {
  assert(!parseRequest({ ...validInvite, category: "admin" }).ok, "categoría");
  assert(!parseRequest({ ...validInvite, email: "x" }).ok, "correo");
  assert(!parseRequest({ ...validInvite, joinedOn: "2021-02-31" }).ok, "fecha inexistente");
  assert(!parseRequest({ ...validInvite, birthDate: "20/02/2010" }).ok, "formato fecha");
  assert(!parseRequest({ ...validInvite, firstNames: "  " }).ok, "nombre vacío");
});

Deno.test("invite ignora campos de rol enviados por el cliente", () => {
  const r = parseRequest({ ...validInvite, role: "admin" });
  assert(r.ok && !("role" in r.value), "no debe propagar role");
});

Deno.test("set_active exige uuid y booleano", () => {
  assert(!parseRequest({ action: "set_active", userId: "1", active: true }).ok, "uuid");
  assert(!parseRequest({ action: "set_active", userId: "6f1b1c0e-0000-4000-8000-000000000000", active: "si" }).ok, "bool");
  assert(parseRequest({ action: "set_active", userId: "6f1b1c0e-0000-4000-8000-000000000000", active: false }).ok, "ok");
});

Deno.test("acciones desconocidas y cuerpos inválidos", () => {
  assert(!parseRequest({ action: "drop_tables" }).ok, "acción");
  assert(!parseRequest(null).ok, "null");
  assert(!parseRequest("x").ok, "string");
});
