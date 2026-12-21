-- =====================================================================
-- Finance Mariano — Saldo con Estefanía (Díaz Vélez 256, 1°D)
-- Cuenta corriente mes a mes entre Mariano y Estefanía Monteverde:
--   * Estefanía paga Verisure (la alarma que usa Mariano)        → en contra de Mariano
--   * Mariano paga las expensas EXTRAORDINARIAS (Sol del Norte)  → a favor de Mariano
--   * Gastos puntuales que uno paga a cuenta del otro (ej. cerrajero)
--   * Transferencias para saldar, sin perder el historial
-- Saldo positivo = a favor de Mariano (le debe Estefanía).
-- NO toca fixed_expenses: 'Alarma Verisure' sigue siendo el gasto fijo real.
-- Re-ejecutable.
-- =====================================================================

-- 1) Conciliación mensual
create table if not exists public.estefania_reconciliation (
  id uuid primary key default gen_random_uuid(),
  month_year date not null unique,                       -- día 1 del mes
  verisure_amount numeric(14,2) not null default 0,
  verisure_estimated boolean not null default false,
  extraordinarias_amount numeric(14,2) not null default 0,
  extraordinarias_paid boolean not null default false,
  extraordinarias_paid_date date,
  monthly_net numeric(14,2) generated always as (extraordinarias_amount - verisure_amount) stored,
  notes text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- 2) Gastos puntuales / arreglos
create table if not exists public.estefania_adjustments (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  month_year date not null,                              -- día 1 del mes
  description text not null,                             -- ej. 'Cerrajero'
  amount numeric(14,2) not null check (amount > 0),
  direction text not null check (direction in ('mariano_paid_for_estefania','estefania_paid_for_mariano')),
  notes text,
  created_at timestamptz default now()
);

-- 3) Pagos para saldar
create table if not exists public.estefania_settlements (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  amount numeric(14,2) not null check (amount > 0),
  direction text not null check (direction in ('estefania_to_mariano','mariano_to_estefania')),
  notes text,
  created_at timestamptz default now()
);

-- RLS: solo usuarios logueados (igual que el resto de las tablas)
alter table public.estefania_reconciliation enable row level security;
alter table public.estefania_adjustments   enable row level security;
alter table public.estefania_settlements   enable row level security;
drop policy if exists fin_authed_all on public.estefania_reconciliation;
drop policy if exists fin_authed_all on public.estefania_adjustments;
drop policy if exists fin_authed_all on public.estefania_settlements;
create policy fin_authed_all on public.estefania_reconciliation for all to authenticated using (true) with check (true);
create policy fin_authed_all on public.estefania_adjustments   for all to authenticated using (true) with check (true);
create policy fin_authed_all on public.estefania_settlements   for all to authenticated using (true) with check (true);
grant select, insert, update, delete on public.estefania_reconciliation to authenticated;
grant select, insert, update, delete on public.estefania_adjustments   to authenticated;
grant select, insert, update, delete on public.estefania_settlements   to authenticated;

-- Precarga (no pisa lo que ya exista)
insert into public.estefania_reconciliation
  (month_year, verisure_amount, verisure_estimated, extraordinarias_amount, extraordinarias_paid, extraordinarias_paid_date, notes)
values
  ('2026-09-01', 127260.24, false, 105000.04, true, null,         'Septiembre saldado'),
  ('2026-10-01', 127260.24, true,  105000.04, true, null,         null),
  ('2026-11-01', 127260.24, true,  132143.04, true, null,         null),
  ('2026-12-01', 136168.45, false, 132143.04, true, '2026-12-21', 'Editable si el pago fue al 2do vto de 138.750,04')
on conflict (month_year) do nothing;

-- Cierre de septiembre: deja el acumulado en 0 desde octubre.
-- Neto de septiembre = 105.000,04 − 127.260,24 = −22.260,20 → Mariano le pagó 22.260,20.
-- Si el cierre fue otro monto, cambiá el 22260.20 de abajo (y borrá la fila vieja si ya se cargó).
insert into public.estefania_settlements (date, amount, direction, notes)
select '2026-09-30', 22260.20, 'mariano_to_estefania', 'Septiembre saldado'
where not exists (
  select 1 from public.estefania_settlements where date = '2026-09-30' and notes = 'Septiembre saldado'
);

-- Control
select to_char(month_year,'YYYY-MM') as mes, verisure_amount, verisure_estimated, extraordinarias_amount,
       extraordinarias_paid, extraordinarias_paid_date, monthly_net
  from public.estefania_reconciliation order by month_year;
select date, amount, direction, notes from public.estefania_settlements order by date;
