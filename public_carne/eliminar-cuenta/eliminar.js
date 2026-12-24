// Página para eliminar la cuenta sin la app (la exige Google Play). Usa las mismas RPC que la app; el servidor
// decide todo a partir de la sesión. La sesión vive solo en memoria: al cerrar la pestaña desaparece.
// El DOM se construye con textContent: ningún texto de la base se interpreta como HTML.
import { bloques, clasificarEliminacion, confirmacion, estadoDespues, mensajeIngreso } from './eliminar_logica.js';

const cfg = window.ELIMINAR_CONFIG || {};
const paso = document.getElementById('paso');
const inicio = [...paso.childNodes];
const formulario = document.getElementById('ingreso');
const correo = document.getElementById('correo');
const clave = document.getElementById('clave');
const error = document.getElementById('error');
const enviar = formulario.querySelector('button');
const SIN_RED = 'Sin conexión. Inténtalo de nuevo cuando tengas señal.';
let token = null;

function el(tag, clase, texto) {
  const n = document.createElement(tag);
  if (clase) n.className = clase;
  if (texto) n.textContent = texto;
  return n;
}

function boton(clase, texto, alTocar) {
  const b = el('button', `boton ${clase}`, texto);
  b.type = 'button';
  b.addEventListener('click', alTocar);
  return b;
}

function mostrar(...nodos) {
  paso.replaceChildren(...nodos);
  paso.focus();
  window.scrollTo(0, 0);
}

/** POST a Supabase. status 0: no hubo respuesta. */
async function pedir(ruta, cuerpo) {
  try {
    const r = await fetch(cfg.url + ruta, {
      method: 'POST',
      headers: {
        apikey: cfg.clave,
        'content-type': 'application/json',
        ...(token ? { authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify(cuerpo),
      cache: 'no-store',
      signal: AbortSignal.timeout(30000),
    });
    return { status: r.status, cuerpo: await r.json().catch(() => null) };
  } catch (_) {
    return { status: 0, cuerpo: null };
  }
}

const resumen = () => pedir('/rest/v1/rpc/mi_cuenta_resumen', {});

function volverAlIngreso(mensaje) {
  token = null;
  clave.value = '';
  error.textContent = mensaje || '';
  mostrar(...inicio);
  if (mensaje) clave.focus();
}

async function salir() {
  // Si falla no importa: la sesión solo estaba en esta página.
  pedir('/auth/v1/logout?scope=local', {});
  volverAlIngreso();
}

async function terminar(pendiente, clinicaCerrada) {
  let accesoQuitado = true;
  if (pendiente) accesoQuitado = (await pedir('/functions/v1/borrar-acceso', {})).status === 200;
  token = null;
  correo.value = '';
  clave.value = '';
  mostrar(
    el('h1', 'titulo', 'Tu cuenta fue eliminada'),
    ...(clinicaCerrada ? [el('p', 'cuerpo', 'La clínica quedó cerrada para todos.')] : []),
    ...(accesoQuitado ? [] : [el('p', 'cuerpo', 'Ya no puedes usarla. Tu correo termina de borrarse más tarde.')]),
    el('p', 'cuerpo', 'Si la app sigue en tu teléfono, desinstálala para borrar lo que quedó guardado en él.'),
  );
}

/** No se sabe si se eliminó: se le pregunta al servidor antes de afirmar algo. */
async function comprobar() {
  const r = await resumen();
  const estado = estadoDespues(r.status, r.cuerpo);
  if (estado === 'eliminada') return terminar(false, false);
  if (estado === 'cerrada') return terminar(true, false);
  if (estado === 'activa') {
    return pintarResumen(r.cuerpo, 'No pudimos confirmar la eliminación. Por ahora tu cuenta sigue activa.');
  }
  const b = boton('', 'Comprobar', async () => {
    b.disabled = true;
    await comprobar();
  });
  mostrar(
    el('h1', 'titulo', 'No sabemos si tu cuenta se eliminó'),
    el('p', 'cuerpo', 'Se perdió la conexión. Compruébalo cuando tengas señal.'),
    b,
  );
}

function pintarResumen(r, mensaje) {
  if (r?.caso === 'cerrada') return terminar(true, false);
  const lista = bloques(r);
  if (!lista) return volverAlIngreso('No pudimos cargar los datos de tu cuenta. Intenta de nuevo.');
  const tarjetas = lista.map((b) => {
    const s = el('section', 'tarjeta');
    s.append(el('h2', 'encabezado', b.titulo));
    const ul = el('ul');
    ul.append(...b.puntos.map((p) => el('li', '', p)));
    s.append(ul);
    return s;
  });
  if (r.caso === 'admin_unico') {
    return mostrar(el('h1', 'titulo', 'Todavía no puedes eliminarla'), ...tarjetas, boton('', 'Salir', salir));
  }

  const aviso = el('p', 'error', mensaje);
  aviso.setAttribute('role', 'alert');
  const cancelar = boton('', 'Salir sin eliminar', salir);
  const borrar = boton('peligro', 'Eliminar mi cuenta', async () => {
    borrar.disabled = true;
    cancelar.disabled = true;
    borrar.textContent = 'Eliminando…';
    const x = await pedir('/rest/v1/rpc/eliminar_mi_cuenta', { p_cerrar_clinica: r.caso === 'cierra_clinica' });
    const c = clasificarEliminacion(x.status, x.cuerpo);
    if (c.tipo === 'hecho') return terminar(c.pendiente, c.clinicaCerrada);
    if (c.tipo === 'ingresar') return volverAlIngreso(c.mensaje);
    if (c.tipo === 'rechazado') return pintarResumen(r, c.mensaje);
    if (c.tipo === 'releer') {
      const n = await resumen();
      return n.status === 200 ? pintarResumen(n.cuerpo, c.mensaje) : volverAlIngreso(c.mensaje);
    }
    return comprobar();
  });

  const extra = [];
  const textoCasilla = confirmacion(r);
  if (textoCasilla) {
    const etiqueta = el('label', 'casilla');
    const casilla = el('input');
    casilla.type = 'checkbox';
    casilla.addEventListener('change', () => { borrar.disabled = !casilla.checked; });
    etiqueta.append(casilla, el('span', '', textoCasilla));
    borrar.disabled = true;
    extra.push(etiqueta);
  }
  return mostrar(
    el('h1', 'titulo', 'Vas a eliminar tu cuenta'),
    el('p', 'cuerpo', 'Esto no se puede deshacer.'),
    aviso, ...tarjetas, ...extra, borrar, cancelar,
  );
}

formulario.addEventListener('submit', async (e) => {
  e.preventDefault();
  error.textContent = '';
  enviar.disabled = true;
  token = null;
  const s = await pedir('/auth/v1/token?grant_type=password', { email: correo.value.trim(), password: clave.value });
  clave.value = '';
  if (s.status === 200 && s.cuerpo?.access_token) {
    token = s.cuerpo.access_token;
    const r = await resumen();
    if (r.status === 200) pintarResumen(r.cuerpo);
    else volverAlIngreso(r.status === 0 ? SIN_RED : 'No pudimos cargar los datos de tu cuenta. Intenta de nuevo.');
  } else {
    error.textContent = s.status === 0 ? SIN_RED : mensajeIngreso(s.status, s.cuerpo);
  }
  enviar.disabled = false;
});

if (cfg.url && cfg.clave) formulario.hidden = false;
else formulario.replaceWith(el('p', 'error', 'Esta página no está disponible ahora. Elimina la cuenta desde la app.'));
