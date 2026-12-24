import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  bloques, clasificarEliminacion, confirmacion, estadoDespues, mensajeIngreso,
} from '../../public_carne/eliminar-cuenta/eliminar_logica.js';

const texto = (r) => bloques(r).flatMap((b) => [b.titulo, ...b.puntos]).join('\n');
const raiz = new URL('../../', import.meta.url);

test('cada caso del servidor tiene textos; uno desconocido no', () => {
  for (const caso of ['dueno', 'colega', 'retirado', 'cierra_clinica', 'admin_unico']) {
    assert.ok(bloques({ caso }).length > 0, caso);
    assert.doesNotMatch(texto({ caso }), /factura|undefined|null|false/i);
  }
  assert.equal(bloques({ caso: 'otro' }), null);
  assert.equal(bloques(null), null);
});

test('singular y plural', () => {
  assert.match(texto({ caso: 'colega', mis_citas_futuras: 1 }), /Tu cita futura pasa.*le queda a él/);
  assert.match(texto({ caso: 'colega', mis_citas_futuras: 3 }), /Tus 3 citas futuras pasan.*le quedan a él/);
  assert.doesNotMatch(texto({ caso: 'colega' }), /futura/);
  assert.match(texto({ caso: 'dueno', resenas: 1, veterinarias_vinculadas: 2 }), /Tu reseña\.\nTu vínculo con 2 veterinarias/);
});

test('solo cerrar la clínica pide la casilla', () => {
  assert.match(confirmacion({ caso: 'cierra_clinica', dias_conservacion: 30 }), /después de 30 días/);
  assert.equal(confirmacion({ caso: 'colega' }), null);
});

test('ingreso rechazado', () => {
  assert.equal(mensajeIngreso(400, { error_code: 'invalid_credentials' }), 'El correo o la contraseña no son correctos.');
  assert.match(mensajeIngreso(400, { error_code: 'email_not_confirmed' }), /sin confirmar/);
  assert.match(mensajeIngreso(429, {}), /muchos intentos/);
  assert.match(mensajeIngreso(500, null), /Intenta de nuevo/);
});

test('eliminar: nunca afirma que falló sin respuesta de la base', () => {
  assert.deepEqual(clasificarEliminacion(200, { resultado: 'pendiente', clinica_cerrada: true }), { tipo: 'hecho', pendiente: true, clinicaCerrada: true });
  assert.equal(clasificarEliminacion(200, { resultado: 'eliminada' }).pendiente, false);
  assert.equal(clasificarEliminacion(400, { code: 'CU001' }).tipo, 'ingresar');
  assert.equal(clasificarEliminacion(400, { code: 'CU002' }).tipo, 'releer');
  assert.equal(clasificarEliminacion(400, { code: 'CU003' }).tipo, 'releer');
  assert.equal(clasificarEliminacion(500, { code: '23503' }).tipo, 'rechazado');
  for (const [s, c] of [[400, { code: 'CU004' }], [403, { code: '42501' }], [503, { code: '08006' }], [503, { code: 'PGRST002' }], [502, null], [200, {}]]) {
    assert.equal(clasificarEliminacion(s, c).tipo, 'incierto', JSON.stringify(c));
  }
});

test('releer el estado', () => {
  assert.equal(estadoDespues(200, { caso: 'cerrada' }), 'cerrada');
  assert.equal(estadoDespues(200, { caso: 'colega' }), 'activa');
  assert.equal(estadoDespues(403, { code: '42501' }), 'eliminada');
  assert.equal(estadoDespues(401, { code: 'PGRST301' }), 'incierto');
});

test('la página no trae claves ni proyecto, ni guarda la sesión', () => {
  for (const f of ['index.html', 'eliminar.js', 'eliminar_logica.js', 'eliminar.css']) {
    const t = readFileSync(new URL(`public_carne/eliminar-cuenta/${f}`, raiz), 'utf8');
    assert.doesNotMatch(t, /sb_(publishable|secret)_|eyJ|https:\/\/[a-z0-9]{15,}\.supabase/, f);
    assert.doesNotMatch(t, /localStorage|sessionStorage|document\.cookie|innerHTML|console\./, f);
  }
});
