# Soporte: cuentas eliminadas y clínicas congeladas

Todo se hace en el panel de Supabase con la cuenta de soporte. En el SQL Editor, ejecuta cada paso por separado y reemplaza lo que está entre `<>`.

## 1. Revisión semanal

```sql
-- Clínicas cerradas y días que llevan. Se purgan desde el día 30.
select id, nombre, cerrada_at, (now()::date - cerrada_at::date) as dias
from public.clinicas where cerrada_at is not null order by cerrada_at;

-- Cuentas cerradas que todavía pueden entrar. Debe dar 0.
select count(*) from public.cuentas_por_borrar();
```

Si la segunda consulta no da 0, la función `borrar-acceso` falló para esas cuentas. Ejecútala desde **Edge Functions > borrar-acceso > Test** con método `POST` y cuerpo `{}`, y repite la consulta. Procesa hasta 20 cuentas por llamada y repetirla no hace daño. No uses **Delete user**: el borrado total falla porque la cuenta es autora de historia clínica.

## 2. Purgar una clínica (irreversible)

Solo con 30 días cumplidos. Antes de borrar, confirma que nadie pidió reabrirla ni una copia de sus datos.

1. Anota el `id` y el `nombre` exactos de la consulta anterior.
2. En **Storage**, abre los buckets `mascota-fotos` y `clinica-logos` y borra en cada uno la carpeta que se llama igual que el `id`. Los archivos no se pueden borrar con SQL.
3. Comprueba que no quede ninguno (debe dar 0):

   ```sql
   select count(*) from storage.objects
   where bucket_id in ('mascota-fotos', 'clinica-logos')
     and (storage.foldername(name))[1] = '<clinica_id>';
   ```

4. Purga:

   ```sql
   select public.purgar_clinica('<clinica_id>', '<nombre exacto>');
   ```

   Devuelve la clínica, los pacientes borrados y las cuentas borradas. Si se niega, el mensaje dice por qué: nombre distinto, faltan días, hay un veterinario activo o quedan archivos.

La purga borra clientes, mascotas, historia, citas, inventario, cobros y reseñas de esa clínica, y las cuentas cerradas que ya no son autoras de nada. Las copias de seguridad de Supabase conservan los datos hasta que vencen.

## 3. Reabrir una clínica antes de la purga

La cuenta eliminada no se recupera. La persona se registra otra vez como veterinaria (puede usar el mismo correo si la segunda consulta del paso 1 da 0) y soporte le entrega la clínica. Verifica primero su identidad por un medio distinto al correo, porque recibirá datos médicos.

```sql
begin;
-- La cuenta nueva y la clínica vacía que creó al registrarse. Anota las dos.
select p.id, p.nombre, p.clinica_id, p.created_at from public.perfiles p
join auth.users u on u.id = p.id
where u.email = '<correo>' and p.activo and p.cerrada_at is null;

update public.clinicas set cerrada_at = null where id = '<clinica_id congelada>';
update public.perfiles set clinica_id = '<clinica_id congelada>', rol_clinica = 'admin', activo = true
where id = '<perfil nuevo>';

-- Debe mostrar la clínica abierta con la cuenta nueva como admin.
select c.nombre, c.cerrada_at, p.nombre, p.rol_clinica, p.activo
from public.clinicas c join public.perfiles p on p.clinica_id = c.id where c.id = '<clinica_id congelada>';
commit;
```

Si algo no cuadra, usa `rollback;` en lugar de `commit;`. Las citas canceladas no vuelven, la clínica queda fuera del directorio hasta que el admin la publique, y las consultas anteriores siguen a nombre de la cuenta eliminada. Los enlaces públicos de carné vuelven a abrir.

## 4. Si alguien se registra de nuevo con el mismo correo

Siempre es una cuenta nueva, sin acceso a lo anterior.

| Cuenta eliminada | Qué pasa |
|---|---|
| Dueño | Se registra de inmediato. Cada veterinaria conserva su ficha y debe darle un código nuevo para vincularlo. |
| Veterinario sin registros | Se registra de inmediato, con clínica propia o con un código. |
| Veterinario con registros | Puede registrarse cuando `borrar-acceso` termina. Queda un perfil nuevo; su nombre y matrícula anteriores siguen como autor. |
| Igual, pero `borrar-acceso` falló | El correo aparece como ya registrado. Al entrar, la app muestra la cuenta como eliminada y vuelve a llamar la función. |

## 5. Qué datos personales se conservan

- Dueño o veterinario sin registros: ninguno en las tablas de la app. La ficha de cliente que escribió cada clínica pertenece a la clínica.
- Veterinario con registros: nombre, matrícula y la constancia de términos (versión y fecha). Pendiente de confirmar con un abogado.
- Dueño retenido por una tabla futura (hoy no ocurre): su cuenta queda cerrada y en la lista del paso 1, sin teléfono, vínculos ni reseñas. Se conservan su nombre y la constancia de términos hasta la siguiente purga en la que ya nada la retenga.
- El registro de auditoría de Supabase Auth puede conservar el correo en los dos casos.
