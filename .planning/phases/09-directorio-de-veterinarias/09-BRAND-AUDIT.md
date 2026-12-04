# 09-BRAND-AUDIT — Re-auditoría de marca de la Fase 9

Auditor: `vetapp-brand-ui` (solo lectura), master 861d78e, 2026-12-03.
Referencias: 09-UI-SPEC (Color, Copywriting, Accessibility, Sweep Rules), 08-UI-SPEC SW-01..SW-10, DESIGN-REFERENCE.

## Barridos automáticos

- SW-02 colores sueltos: 0. SW-03 tipografía suelta: 0. SW-04 espaciado numérico: 0 (40/48/56/64/72/80 en la lista permitida). SW-05 objetivos encogidos: 0. SW-08 formatos: 0. SW-09 copy ("factur", "Próximamente", "!", inglés): 0.
- Puerta de modo oscuro (`AppColors.(textMuted|textSecondary|primaryText|success)`): 0 en `directory/`, `client_portal/` y los archivos de Solicitudes. Solo quedan hits previos a la Fase 9 en `datos_clinica_screen.dart` (W-09).
- Formatos verificados: '4,6' (`formatearCalificacion`), fechas con `fechaLarga` ("mié 02/12/2026"), horas con `hora12` ("9:00 a. m."), conteos con `formatearMiles`, locale es_CO.
- Copy exacto según el contrato en todas las pantallas leídas. "Tú" en toda la app del cliente; "usted" solo en el WhatsApp de aceptación clínica→dueño y en la pista del motivo de rechazo.
- Contraste (claro y oscuro): estrellas con `acentoFuerte`; iniciales 5.09:1 claro / 4.95:1 oscuro; texto vía `ColoresTema`.

## Hallazgos WARN

| id | regla | archivo:línea | severidad | hallazgo | arreglo | estado |
|---|---|---|---|---|---|---|
| W-01 | §1 subrutas cubren la barra | client_portal/presentation/cliente_routes.dart:33-48, 60-66 | WARN | Detalle, reseñas, solicitar y carné quedan dentro de las ramas del shell sin `parentNavigatorKey`: la `NavigationBar` se ve debajo (dos barras inferiores en el detalle; bajo el teclado en el formulario). | `parentNavigatorKey` = navegador raíz en esas 4 subrutas. | abierto |
| W-02 | Accesibilidad: chip seleccionado | core/widgets/chips/app_filter_chip.dart:34 | WARN | `AppFilterChip` no anuncia `selected` (ciudad, mascota, franja, Pendiente/Confirmada). | `Semantics(button: true, selected: selected, label: label)`. | abierto |
| W-03 | Regla 6: los bloques fallan solos (§3.4) | directory/presentation/screens/clinica_detalle_screen.dart:64-71 | WARN | Las reseñas llegan en el mismo provider del detalle; un fallo muestra un `AppBloqueError` de pantalla completa, no el bloque "No pudimos cargar las reseñas." con el encabezado visible. | Provider y bloque propios para reseñas. | abierto |
| W-04 | §3.4 "Ver más" | directory/presentation/screens/clinica_detalle_screen.dart:188-195 | WARN | El chevron va antes del texto ("› Ver más"); `GrupoClinica` lo pone después. | `contenido: Row(Text('Ver más'), ExcludeSemantics(Icon(chevron_right, 20)))`. | abierto |
| W-05 | SW-06 tocable propio | client_portal/presentation/screens/cuenta_screen.dart:179-188 | WARN | Fila de clínica vinculada: `InkWell` sin `Semantics(button)`; chevron no excluido y sin `textoTenue`. | `Semantics(button: true, container: true)`; excluir el chevron y colorearlo `textoTenue`. | abierto |
| W-06 | Color: rojo nunca para errores | appointments/presentation/widgets/aceptar_solicitud_sheet.dart:376, 391 (reusado en rechazar_solicitud_sheet.dart:157) | WARN | `ErrorEnLinea` pinta icono y texto con `colorScheme.error` (3.93:1 / 3.42:1); la excepción I-01 cubre solo `AppButton.destructive`. | `ColoresTema.textoSecundario(context)` para texto e icono. | abierto |
| W-07 | SW-06 encabezados | appointments/presentation/widgets/aceptar_solicitud_sheet.dart:260 | WARN | El título "Aceptar solicitud" no tiene `Semantics(header: true)` (el de rechazo sí). | Envolver en `Semantics(header: true)`. | abierto |
| W-08 | Color: lista reservada del acento | appointments/presentation/screens/solicitudes_screen.dart:146-150 | WARN | Icono del vacío con `scheme.primary`: 2.69:1 sobre el círculo, bajo el mínimo 3:1 no textual. | `ColoresTema.textoSecundario(context)` o `acentoFuerte(context)`. | abierto |
| W-09 | SW-07 / puerta oscura | clinic/presentation/screens/datos_clinica_screen.dart:117, 149, 324, 334, 542, 549 | WARN | `AppColors.textSecondary`/`textMuted` solo-claro (1.78:1 y 2.70:1 en oscuro). Líneas previas a la Fase 9; la fila "Horario de atención" de la Fase 9 hereda el helper. | `ColoresTema.textoSecundario(context)` / `textoTenue(context)`. | abierto |
| W-10 | Chips de estado: rechazada = icono destructivo + etiqueta onSurface | core/widgets/status/app_status_chip.dart:61-65, 75-77 | WARN | En claro la etiqueta "No aceptada" (y "Cancelada") va en rojo (~3.7:1); el oscuro ya usa `onSurface` (línea 88). | Etiqueta `onSurface` también en la rama clara para `rejected` y `cancelled`. | abierto |

## Hallazgos INFO

| id | archivo:línea | hallazgo | destino |
|---|---|---|---|
| N-01 | directory/presentation/screens/solicitud_cita_screen.dart:113-124 | Al validar solo hace scroll al primer error; no mueve el foco. | opcional |
| N-02 | directory/presentation/screens/solicitud_cita_screen.dart:447-461 | `_FueraDelDirectorio` sin círculo ni "Volver al directorio". | opcional |
| N-03 | client_portal/presentation/widgets/grupo_clinica.dart:93-115 | Sin error de citas por grupo: las citas llegan en el mismo `mis_mascotas()`. Aceptado por diseño de una sola RPC. | aceptado |
| N-04 | client_portal/presentation/widgets/cita_cliente_fila.dart:51-54 | "Mañana, jue 03/12 · Mañana" es ambiguo (día y franja). | opcional |
| N-05 | appointments/presentation/widgets/solicitud_card.dart:100-109 | Si falla abrir el teléfono no hay snackbar. | opcional |
| N-06 | clinic/presentation/screens/datos_clinica_screen.dart:489-503 | Tocar el texto no cambia el interruptor (solo el Switch). | opcional |
| N-07 | vaccination/presentation/screens/carne_screen.dart:274-276, 111 | Carné de solo lectura vacío y snackbar de compartir con texto para el veterinario ("Registra la primera dosis…"). | VET-122 |
| N-08 | vaccination/presentation/screens/carne_screen.dart:161 | "Intenta de nuevo" vs "Inténtalo"; sin variante sin conexión. | opcional |
| N-09 | core/widgets/status/app_status_chip.dart:55-59 | `requested` tiñe con `textSecondary` 10 % en vez de `superficieSuave`; neutro y legible. | ninguno |
| N-10 | core/widgets/chips/app_filter_chip.dart:45-54 | `onPrimary` sobre `primary` 3.61:1 a 14/600: mismo par de marca que el botón primario aprobado. | decisión de marca |

## Excepciones registradas

| id | regla | archivo:línea | motivo |
|---|---|---|---|
| E-1 | SW-01 Switch | clinic/presentation/screens/datos_clinica_screen.dart:503 | Switch con tema, mismo precedente que "A domicilio". |
| E-2 | SW-01 AlertDialog | directory/presentation/widgets/resena_fila.dart:174 | Diálogo de borrar reseña con tema del núcleo. |
| E-3 | SW-01 AlertDialog | directory/presentation/widgets/resena_sheet.dart:114 | El mismo diálogo dentro de la hoja de reseña. |
| E-4 (I-01) | contraste del texto destructivo | `AppButton.destructive` ("Eliminar", "Rechazar solicitud") | #DC2626: 3.93:1 claro / 3.42:1 oscuro; acompañado de icono y contexto. |
| E-5 | SW-04 tamaños literales | círculos 40/48/56/64; alturas mínimas 56/72/80 | En la lista permitida. |

## Deuda INFO en Linear (team VetApp, proyecto Fase 9)

| id | issue | tema |
|---|---|---|
| I-01 | VET-116 | Contraste del texto rojo destructivo (excepción E-4) |
| I-02 | VET-117 | Moderación de reseñas y datos personales en comentarios |
| I-03 | VET-118 | Cuentas múltiples de CLIENTE: spam de reseñas y fuerza bruta de códigos |
| I-04 | VET-119 | Desvincular la cuenta de un dueño desde el veterinario |
| I-05 | VET-120 | Unificar `_sinAcentos` y los enlaces wa.me |
| I-06 | VET-121 | Reseña solo tras cita completada (backlog) |

BRAND-AUDIT: 0 BLOCKER, 10 WARN abiertos
