// Edge Function `borrar-acceso`: quita de Supabase Auth el correo, la contraseña y las sesiones de las cuentas que
// la base ya cerró (perfiles.cerrada_at) y que se conservan como autoras de la historia clínica.
//
// - No recibe ningún dato: la lista sale de public.cuentas_por_borrar(). Llamarla de más no puede borrar una cuenta
//   abierta, y cada llamada también termina las que quedaron a medias.
// - Usa el borrado suave oficial (should_soft_delete): el borrado total lo impiden las FK de la historia clínica.
// - SUPABASE_SERVICE_ROLE_KEY es un secreto de runtime provisto por Supabase; nunca va en la app ni en el repo.
// - Sin imports: solo fetch nativo, como `carne`. verify_jwt = true en config.toml.

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (req.method !== 'POST') return json(405, { error: 'metodo_no_permitido' });
  try {
    const base = Deno.env.get('SUPABASE_URL');
    const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!base || !key) return json(500, { error: 'interno' });
    const headers = { apikey: key, Authorization: `Bearer ${key}`, 'content-type': 'application/json' };

    const rpc = await fetch(`${base}/rest/v1/rpc/cuentas_por_borrar`, { method: 'POST', headers, body: '{}' });
    const ids = rpc.status === 200 ? await rpc.json() : null;
    if (!Array.isArray(ids)) return json(500, { error: 'interno' });

    let fallos = 0;
    for (const id of ids) {
      const r = await fetch(`${base}/auth/v1/admin/users/${encodeURIComponent(String(id))}`, {
        method: 'DELETE',
        headers,
        body: JSON.stringify({ should_soft_delete: true }),
      });
      await r.body?.cancel();
      if (!r.ok) fallos++;
    }
    return fallos === 0 ? json(200, { ok: true }) : json(502, { error: 'incompleto' });
  } catch (_) {
    // No se devuelve ni se registra el error: podría contener ids o la clave.
    return json(500, { error: 'interno' });
  }
});
