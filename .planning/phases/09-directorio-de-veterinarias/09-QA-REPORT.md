# 09 QA Report (plan 09-17, Task 1: SC1..SC6, V1, V2, F-VOC)

- Fase: 09 Directorio de veterinarias
- Fecha: 22/12/2026 (reloj del emulador)
- Dispositivo: emulador Android `emulator-5554`
- Build: APK debug de master `a174f0b`, con `--dart-define-from-file=dart_define.json`, solo `android-x64` (el APK de todas las arquitecturas no cabía en el emulador)
- Base: delta 09-24 aplicado (smoke PASS 334, según el orquestador)
- Esta corrida reemplaza el informe anterior (`09-17-QA-REPORT.md`), que quedó bloqueado porque el emulador no arrancaba.

Todas las rutas de capturas son relativas a `qa/`. `{m}` significa `claro` y `oscuro`.

## Resumen

| Flujo | Resultado | Evidencia |
|-------|-----------|-----------|
| SC1 Lista de clínicas | PASS | `09-SC1-directorio-{m}.png` |
| SC2 Búsqueda y filtro por ciudad | PASS | `09-SC2-busqueda-ciudad-{m}.png`, `09-SC2-chip-ciudad-{m}.png`, `09-SC2-sin-resultados-{m}.png`, `09-SC2-offline-reintentar-{m}.png` |
| SC3 Detalle de clínica | PASS | `09-SC3-detalle-{m}.png`, `09-SC3-detalle-sin-horario-{m}.png`, `09-SC3-agendar-sin-vinculo-{m}.png`, `09-SC3-agendar-hoja-contacto-{m}.png` |
| SC4 Calificar y editar reseña | PASS | `09-SC4-publicada-{m}.png`, `09-SC4-actualizada-{m}.png`, `09-SC4-confirmar-eliminar-{m}.png`, `09-SC4-eliminada-claro.png` |
| SC5 Reseñas públicas y promedio | PASS | `09-SC5-b-ve-resena-a-{m}.png`, `09-SC5-promedio-{m}.png`, `09-SC5-dos-resenas-{m}.png` |
| SC6 Vincular por código y Mis mascotas | PASS (tras 09-25) | Mensaje completo: `09-25-codigo-errado-claro.png`. Antes salía cortado: `09-SC6-limite-{m}.png`, `09-SC6-codigo-errado-{m}.png` |
| V1 Solicitudes de cita | PASS | `09-V1-*-{m}.png` |
| V2 Datos de la clínica | PASS | `09-V2-*-{m}.png` |
| F-VOC Vocabulario | PASS | 541 volcados de `uiautomator`, 0 coincidencias de `factur` o `Próximamente` |
| F-0915 Atrás desde el detalle abierto en Cuenta y Mis mascotas | PASS | `09-F0915-*-{m}.png` |
| F-OFF Arranque sin conexión con cuenta de dueño | PASS (tras 09-25) | `09-25-arranque-sin-conexion-{m}.png`. Antes: `09-SC2-offline-arranque-claro.png` |
| F-VENC Solicitud vencida ("Vencida sin respuesta") | BLOCKED | no existe ninguna solicitud vencida |
| F-LOCK Candado de colega de solo lectura | BLOCKED | ninguna clínica QA está en solo lectura |
| R1 Cuenta real del dueño | OMITIDA por decisión del usuario (2026-12-22) | sin ejecutar; ver "R1" |

## Detalle por flujo

### SC1
- Con la cuenta QA Ana Perez se entra directo a "Veterinarias". Pestañas: "Veterinarias", "Mis mascotas", "Cuenta".
- Con "QA" en el buscador: 2 veterinarias, con nombre, ciudad, "Sin reseñas", logo (QA Clinica 41) o inicial (QA Clinica 90).
- La tarjeta no muestra la dirección; el UI-SPEC §2.2 la define así y la dirección sale en el detalle.

### SC2
- `qa clinica` devuelve las 2 clínicas; `bogota` y `MEDELLIN` devuelven 1 cada una.
- Chips "Medellin", "Bogota" y "Todas" filtran bien.
- `zzzz` muestra "No encontramos veterinarias con ese nombre o ciudad." y "Limpiar búsqueda" restaura la lista.
- Modo avión y refrescar: termina en "Sin conexión. Inténtalo de nuevo cuando tengas señal." con "Reintentar", y "Reintentar" recupera la lista.
- Límite: no se probó la búsqueda con tildes (adb no puede teclearlas y los datos QA no las tienen).
- Observación: el mensaje de sin conexión tarda entre unos 10 y 30 segundos; antes se ve el esqueleto de carga.

### SC3
- QA Clinica 41: dirección y horario "Lunes a viernes 8 a 6". QA Clinica 90: sin fila de horario.
- "Llamar" abre el marcador. "Escribir por WhatsApp" abre wa.me con "Hola, QA Clinica 90. Quisiera agendar una cita para mi mascota. Encontré su veterinaria en VetApp." No se envió nada.
- "Agendar cita" sin vínculo abre la hoja de contacto.
- Observación visual: las filas de dirección y horario de "Contacto" reservan varias líneas vacías y el icono queda desalineado. Causa probable: `lib/features/directory/presentation/widgets/contacto_fila.dart`, `SelectableText(maxLines: maxLines)` en la rama sin `onTap`.
- Observación: el teléfono guardado de QA Clinica 41 no tiene formato válido (dato de prueba anterior). El detalle lo muestra sin acciones y la hoja dice "no tiene teléfono registrado".

### SC4
- 4 estrellas y comentario: "Reseña publicada".
- Editar a 2 estrellas: "Reseña actualizada", sigue habiendo 1 reseña.
- Eliminar pide confirmación y muestra "Reseña eliminada".
- Se volvió a calificar con 4 estrellas.

### SC5
- QA Beto Ruiz ve la reseña de A como "QA A.", sin "Editar" ni "Eliminar".
- Estrellas: A = 4, B = 2. Promedio mostrado: **3,0** con "2 reseñas" (esperado 3,0).

### SC6
Lo que pasó:
- Estado vacío de "Mis mascotas" con "Vincular con mi veterinario".
- Código válido: "Listo. Ya puedes ver tus mascotas de QA Clinica 41."
- Con las dos clínicas vinculadas se ven dos grupos: QA Firulais y QA Luna (3 años) en una, QA Toby en la otra.
- Carné de solo lectura: sin "Registrar dosis"; "Compartir carné" abre la hoja del sistema con el PDF.
- El límite se probó con QA Beto Ruiz (no con A, para no bloquear la cuenta que se iba a vincular). Cinco fallos y el sexto muestra el aviso de límite.
- Un código ya usado y uno inventado muestran el mismo mensaje.

**FAIL en la primera corrida, corregido en 09-25.** Los dos mensajes de error salen cortados con puntos suspensivos y el dueño no puede leer qué hacer:
- "Código no válido o vencido. Pídele a tu veterinario uno nu..."
- "Superaste el límite de 5 intentos. Inténtalo de nuevo en u..."

Causa probable: no se define `errorMaxLines`. `lib/core/widgets/inputs/app_text_field.dart:173` (`errorText`), usado en `lib/features/client_portal/presentation/screens/vincular_screen.dart:130`. Recomendado: `/gsd-debug`.

No probado: código vencido (dura 24 horas).

### V1
- Envío vacío: "Elige la mascota.", "Elige una fecha.", "Elige mañana o tarde."
- Dos solicitudes (mañana en la mañana y 24/12 en la tarde): "Solicitud enviada..." y "Solicitada" en "Mis mascotas".
- Veterinario: "2 solicitudes de cita" sobre la tira de días; las solicitudes no cuentan en la agenda semanal.
- Aceptar a las 9:00: "Cita agendada: mié 23/12/2026, 9:00 a. m." y "Avisar por WhatsApp" abre wa.me con el texto de la cita. No se envió.
- Rechazar con motivo: "Solicitud rechazada" y la lista queda vacía.
- Dueño: "Pendiente" (9:00) y "No aceptada" con "Motivo: Agenda llena ese dia QA".
- Inicio del veterinario: en "Próximas citas" solo la aceptada.
- Observación: en "Mis mascotas", un grupo que ya tiene citas no muestra "Agendar cita"; la segunda solicitud se envió desde el detalle de la clínica.

### V2
- Administrador: contador "21/200" en el horario, interruptor encendido y "Datos de la clínica guardados".
- Colega no administrador: interruptor deshabilitado y "Solo los administradores pueden cambiar los datos de la clínica."
- QA Clinica 90 nació visible en el directorio.
- Cierre: interruptor **apagado en QA Clinica 41 y en QA Clinica 90**. Buscando "QA" como dueño: "No encontramos veterinarias con ese nombre o ciudad." (`09-V2-busqueda-qa-vacia-{m}.png`).

### F-0915
- El detalle abierto desde "Mis mascotas" y desde "Cuenta" ocupa toda la pantalla, sin barra inferior. Atrás vuelve a la pestaña de origen.

### F-OFF (FAIL en la primera corrida, corregido en 09-25)
- Pasos: sesión de dueño, cerrar la app, activar modo avión, abrir la app.
- Esperado: el dueño no ve la navegación del veterinario.
- Observado: "Sin conexión..." con un indicador girando y la barra del veterinario (Inicio, Pacientes, Agenda, Clientes, Más). No apareció "Reintentar" en los primeros 40 segundos aproximadamente. Al volver la conexión entra solo a "Veterinarias".
- Causa probable: `lib/core/router/app_router.dart`, `redirect`: con `auth.hasError && !auth.hasValue` manda a `/inicio` sin importar el rol. El comentario del código indica que es deliberado; conviene decidir si se acepta.

### Bloqueados
- F-VENC: las cuentas de dueño son nuevas, el selector no deja elegir fechas pasadas y no se escribió en la base de datos.
- F-LOCK: el candado exige una clínica en solo lectura por plan; no se puede provocar desde la app.

## Segunda comprobación (plan 09-25)

APK debug de `b62f9c2`, mismo emulador, cuentas QA Ana Perez y QA Admin Nueve.

| Caso | Resultado | Evidencia |
|------|-----------|-----------|
| SC6: código errado | PASS: "Código no válido o vencido. Pídele a tu veterinario uno nuevo." en dos líneas | `09-25-codigo-errado-claro.png` |
| F-OFF: arranque sin conexión con cuenta de dueño | PASS: mensaje y "Reintentar" a los 12 segundos, sin barra del veterinario; al volver la señal, "Reintentar" entra a "Veterinarias" | `09-25-arranque-sin-conexion-{m}.png` |
| SC3: tarjeta "Contacto" | PASS: la dirección ocupa una línea y el icono queda alineado | `09-25-contacto-oscuro.png` |
| "Termina a las ..." en modo oscuro | PASS: se lee (se comprobó en "Nueva cita", que usa el mismo selector de hora que "Aceptar solicitud"; no se guardó ninguna cita) | `09-25-termina-a-las-oscuro.png` |

- El mensaje del límite de 5 intentos no se repitió en el emulador; usa el mismo campo y lo cubre `test/vincular_screen_test.dart` a 360 dp.
- QA Clinica 90 se mostró en el directorio durante la prueba y quedó oculta otra vez, comprobado con la cuenta de dueño.
- La cuenta de cliente A gastó un intento de vinculación.
- La app quedó sin sesión, con el modo avión apagado y el tema automático.

## Cuentas y datos QA

Reutilizadas: QA Admin Cuarenta (administrador, QA Clinica 41) y QA Colega Dos (veterinario).

Creadas por la pantalla de registro de la app:

| Nombre | Rol |
|--------|-----|
| QA Admin Nueve | veterinario administrador de QA Clinica 90 |
| QA Ana Perez | dueña de mascota (cliente A) |
| QA Beto Ruiz | dueño de mascota (cliente B) |

Las contraseñas nuevas están solo en un archivo local ignorado por git, junto a las credenciales QA anteriores.

Cambios de datos que quedan en el backend:
- QA Colega Dos se unió a QA Clinica 41 con un código de invitación; dejó su clínica QA anterior.
- QA Clinica 41: mascota QA Luna, horario, una cita pendiente (23/12) y una solicitud rechazada. Su cliente de prueba quedó vinculado a la cuenta de cliente A.
- QA Clinica 90: cliente QA Ana Perez con la mascota QA Toby, vinculado a la cuenta de cliente A, y dos reseñas (4 y 2 estrellas).
- La cuenta de cliente B quedó con el límite de vinculación agotado durante una hora.
- La otra cuenta de colega QA pertenece hoy a una clínica que no es QA; solo se inició y cerró sesión, sin cambios.

## Capturas
- Los teléfonos y correos están tapados. Las hojas de calificar y de contacto están recortadas para dejar fuera el teléfono del fondo.
- No aparece ninguna clínica que no sea QA. Los chips de ciudad sí muestran ciudades de otras clínicas.

## Cambios al dispositivo
- Se instaló el APK encima del anterior (sin borrar datos) y se limpiaron cachés para hacer espacio.
- Modo avión y tema oscuro usados durante la corrida; restaurados (avión apagado, tema automático).
- La app queda sin sesión, igual que al empezar.
- `linux`, `macos` y `windows` restaurados tras compilar. No se editó código ni se hizo commit.

Todos los flujos de la Task 1 pasan. F-VENC y F-LOCK siguen sin comprobar en el emulador (cubiertos por pruebas de widget). R1 no se ejecutó.

## R1
- No se ejecutó. El usuario respondió primero "R1 ok", pero una consulta de solo lectura a la base real no encontró ningún ingreso reciente de una cuenta que no sea QA, ni vínculos, reseñas o solicitudes de cita en clínicas que no sean QA.
- Con ese dato, el usuario decidió: "Cerrar sin R1".
- Lo que sí está probado, con cuentas QA ficticias y contra el backend real: vincular por código (SC6), reseñar (SC4, SC5), y aceptar y rechazar solicitudes (V1).
- Riesgo que queda: el recorrido completo no se ha hecho con una cuenta de dueño y una clínica reales.
- Limpieza: no aplica, R1 no dejó datos.

QA: BLOCKED (R1 omitida por decisión del usuario; F-VENC y F-LOCK sin comprobar en el emulador; los demás flujos PASS)
