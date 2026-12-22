-- ===== Backend de lanzamiento (quick 261222-y6f, delta idempotente) =====
-- Va al final: sus políticas, privilegios y funciones ganan en cada re-pegado del archivo completo.
-- Códigos propios: RE001 no atendido, RE002 reseña moderada, RE003 reseña no disponible, RE004 tope de reportes.

-- ----- Historia clínica: un cliente o una mascota no se borran desde la app (VET-131) -----
-- Las FK arrastran en cascada consultas, citas, dosis y pesos, así que un DELETE directo borraba la historia que las
-- demás tablas protegen por ser solo-append. Ninguna pantalla ni RPC lo usa; soporte lo hace desde el SQL Editor.
drop policy if exists clientes_delete on public.clientes;
drop policy if exists mascotas_delete on public.mascotas;
revoke delete, truncate on public.clientes from anon, authenticated;
revoke delete, truncate on public.mascotas from anon, authenticated;

notify pgrst, 'reload schema';
