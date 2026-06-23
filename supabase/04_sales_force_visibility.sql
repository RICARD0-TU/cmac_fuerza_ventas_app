-- Permite que fuerza de ventas vea solicitudes creadas desde la app cliente
-- cuando el cliente pertenece a la cartera diaria del asesor.

create or replace view public.vw_cartera_asesor_dia
with (security_invoker = true) as
select
  cd.*,
  c.numero_documento,
  c.nombres,
  c.apellidos,
  c.telefono,
  c.distrito,
  c.tipo_negocio,
  c.nombre_negocio,
  c.direccion_negocio,
  c.lat_negocio,
  c.lng_negocio,
  c.calificacion_sbs,
  cp.segmento,
  cp.score_transaccional,
  cp.monto_hipotesis,
  cp.tea_referencial,
  cp.ingreso_promedio_cuenta
from public.cartera_diaria cd
join public.clientes c on c.id = cd.cliente_id
left join public.creditos_preaprobados cp on cp.id = cd.preaprobado_id;

drop policy if exists solicitudes_read_related on public.solicitudes_credito;

create policy solicitudes_read_related on public.solicitudes_credito
for select using (
  exists (
    select 1
    from public.clientes c
    where c.id = solicitudes_credito.cliente_id
      and c.user_id = auth.uid()
  )
  or exists (
    select 1
    from public.asesores a
    where a.id = solicitudes_credito.asesor_id
      and a.user_id = auth.uid()
  )
  or exists (
    select 1
    from public.cartera_diaria cd
    join public.asesores a on a.id = cd.asesor_id
    where cd.cliente_id = solicitudes_credito.cliente_id
      and a.user_id = auth.uid()
  )
  or public.is_role(array['supervisor','administrador'])
);

-- Opcional: vincula solicitudes antiguas sin asesor al asesor de cartera.
update public.solicitudes_credito s
set asesor_id = cd.asesor_id,
    agencia_id = coalesce(s.agencia_id, cd.agencia_id)
from public.cartera_diaria cd
where s.asesor_id is null
  and s.cliente_id = cd.cliente_id;

-- Permite que asesores creen prospectos reales desde fuerza de ventas.
drop policy if exists clientes_insert_staff on public.clientes;

create policy clientes_insert_staff on public.clientes
for insert with check (
  public.is_role(array['asesor','supervisor','administrador'])
);

-- Permite que asesores asignen el prospecto creado a su propia cartera.
drop policy if exists cartera_insert_assigned on public.cartera_diaria;

create policy cartera_insert_assigned on public.cartera_diaria
for insert with check (
  exists (
    select 1
    from public.asesores a
    where a.id = cartera_diaria.asesor_id
      and a.user_id = auth.uid()
  )
  or public.is_role(array['supervisor','administrador'])
);

-- Permite que el asesor envie su preaprobado al comite o lo rechace por scoring de campo.
drop policy if exists preaprobados_update_assigned on public.creditos_preaprobados;

create policy preaprobados_update_assigned on public.creditos_preaprobados
for update using (
  exists (
    select 1
    from public.asesores a
    where a.id = creditos_preaprobados.asesor_id
      and a.user_id = auth.uid()
  )
  or public.is_role(array['supervisor','administrador'])
)
with check (
  exists (
    select 1
    from public.asesores a
    where a.id = creditos_preaprobados.asesor_id
      and a.user_id = auth.uid()
  )
  or public.is_role(array['supervisor','administrador'])
);
