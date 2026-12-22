-- ════════════════════════════════════════════════════════════════════
-- Airbnb · Depto Libertador
-- P&L mensual del Airbnb + cuenta corriente con Julián (administrador).
-- Re-ejecutable: no duplica tablas, políticas ni el seed.
--
-- airbnb_months : un registro por mes de estadía ('YYYY-MM') con el TC
--                 único del mes, el % de comisión de Julián y el estado.
-- airbnb_items  : cobros Wise, limpiezas, extras y pagos a Julián.
--                 Los servicios del depto (Expensas, Internet, Edenor, ABL)
--                 NO se duplican acá: se leen en vivo de fixed_expenses
--                 (asset_name = 'Inmueble - Depto Libertador').
-- ════════════════════════════════════════════════════════════════════

create table if not exists public.airbnb_months (
  id uuid primary key default gen_random_uuid(),
  month_year text not null unique check (month_year ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  fx_rate numeric not null check (fx_rate > 0),
  commission_pct numeric not null default 20 check (commission_pct >= 0 and commission_pct <= 100),
  status text not null default 'open' check (status in ('open','closed')),
  notes text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists public.airbnb_items (
  id uuid primary key default gen_random_uuid(),
  month_year text not null check (month_year ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  item_type text not null check (item_type in ('wise_payout','cleaning','julian_extra','julian_payment','julian_opening_balance','other_income')),
  date date,
  description text not null,
  amount numeric not null,
  currency text not null default 'USD' check (currency in ('USD','ARS')),
  notes text,
  created_at timestamptz default now()
);
create index if not exists airbnb_items_month_idx on public.airbnb_items (month_year);

alter table public.airbnb_months enable row level security;
alter table public.airbnb_items  enable row level security;
drop policy if exists fin_authed_all on public.airbnb_months;
drop policy if exists fin_authed_all on public.airbnb_items;
create policy fin_authed_all on public.airbnb_months for all to authenticated using (true) with check (true);
create policy fin_authed_all on public.airbnb_items  for all to authenticated using (true) with check (true);
grant select, insert, update, delete on public.airbnb_months to authenticated;
grant select, insert, update, delete on public.airbnb_items  to authenticated;

-- Seed: meses con su TC mensual (sep-nov cerrados, dic abierto)
insert into public.airbnb_months (month_year, fx_rate, commission_pct, status) values
  ('2026-09', 1530, 20, 'closed'),
  ('2026-10', 1530, 20, 'closed'),
  ('2026-11', 1596, 20, 'closed'),
  ('2026-12', 1660, 20, 'open')
on conflict (month_year) do nothing;

-- Saldo con Julián al cierre de noviembre 2026 (lo que le debo)
insert into public.airbnb_items (month_year, item_type, date, description, amount, currency, notes)
select '2026-11', 'julian_opening_balance', '2026-11-30', 'Saldo inicial con Julián al cierre de noviembre 2026', 2177.69, 'USD', 'Arrastre del Excel de Julián'
where not exists (select 1 from public.airbnb_items where item_type = 'julian_opening_balance');

-- Control
select month_year, fx_rate, commission_pct, status from public.airbnb_months order by month_year;
select month_year, item_type, date, description, amount, currency from public.airbnb_items order by month_year, date;
