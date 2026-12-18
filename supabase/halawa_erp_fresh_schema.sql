-- Halawa ERP: clean foundation (new ERP namespace; does not touch Supabase auth/storage)
create extension if not exists pgcrypto;

create table if not exists public.erp_organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  code text unique,
  currency_code text not null default 'EGP',
  created_at timestamptz not null default now()
);

create table if not exists public.erp_branches (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  name text not null,
  code text not null,
  branch_type text not null default 'retail' check (branch_type in ('factory','retail','warehouse')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (organization_id, code),
  unique (organization_id, name)
);

create table if not exists public.erp_users (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  auth_user_id uuid unique,
  display_name text not null,
  username text,
  role text not null check (role in ('owner','admin','accountant','cashier','inventory','viewer')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (organization_id, username)
);

create table if not exists public.erp_user_branches (
  user_id uuid not null references public.erp_users(id) on delete cascade,
  branch_id uuid not null references public.erp_branches(id) on delete cascade,
  primary key (user_id, branch_id)
);

create table if not exists public.erp_item_groups (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  name text not null,
  unique (organization_id, name)
);

create table if not exists public.erp_items (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  group_id uuid references public.erp_item_groups(id) on delete set null,
  sku text,
  barcode text,
  name text not null,
  unit text not null check (unit in ('piece','kg')),
  allow_fraction boolean generated always as (unit = 'kg') stored,
  sale_price numeric(14,3) not null default 0 check (sale_price >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (organization_id, sku),
  unique (organization_id, barcode)
);

create table if not exists public.erp_warehouses (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.erp_branches(id) on delete cascade,
  name text not null,
  is_default boolean not null default false,
  unique (branch_id, name)
);

create table if not exists public.erp_stock_balances (
  warehouse_id uuid not null references public.erp_warehouses(id) on delete cascade,
  item_id uuid not null references public.erp_items(id) on delete cascade,
  quantity numeric(16,3) not null default 0,
  updated_at timestamptz not null default now(),
  primary key (warehouse_id, item_id)
);

create table if not exists public.erp_stock_movements (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  branch_id uuid not null references public.erp_branches(id),
  warehouse_id uuid not null references public.erp_warehouses(id),
  item_id uuid not null references public.erp_items(id),
  movement_type text not null check (movement_type in ('opening','purchase','sale','transfer_in','transfer_out','adjustment','return_in','return_out')),
  quantity numeric(16,3) not null check (quantity > 0),
  reference_type text,
  reference_id uuid,
  notes text,
  created_by uuid references public.erp_users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.erp_parties (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  party_type text not null check (party_type in ('customer','supplier','both')),
  name text not null,
  phone text,
  opening_balance numeric(14,2) not null default 0,
  is_active boolean not null default true
);

create table if not exists public.erp_cashboxes (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.erp_branches(id) on delete cascade,
  name text not null,
  opening_balance numeric(14,2) not null default 0,
  is_active boolean not null default true,
  unique (branch_id, name)
);

create table if not exists public.erp_expense_categories (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  name text not null,
  unique (organization_id, name)
);

create table if not exists public.erp_documents (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  branch_id uuid not null references public.erp_branches(id),
  document_type text not null check (document_type in ('sale','purchase','sale_return','purchase_return','transfer','expense','receipt','payment','stock_count')),
  document_number bigint generated by default as identity,
  party_id uuid references public.erp_parties(id) on delete set null,
  cashbox_id uuid references public.erp_cashboxes(id) on delete set null,
  document_date timestamptz not null default now(),
  status text not null default 'posted' check (status in ('draft','posted','cancelled')),
  subtotal numeric(14,2) not null default 0,
  discount numeric(14,2) not null default 0,
  total numeric(14,2) not null default 0,
  notes text,
  created_by uuid references public.erp_users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (organization_id, document_type, document_number)
);

create table if not exists public.erp_document_lines (
  id uuid primary key default gen_random_uuid(),
  document_id uuid not null references public.erp_documents(id) on delete cascade,
  item_id uuid references public.erp_items(id) on delete restrict,
  description text,
  quantity numeric(16,3) not null default 0,
  unit_price numeric(14,3) not null default 0,
  line_total numeric(14,2) not null default 0,
  source_warehouse_id uuid references public.erp_warehouses(id),
  destination_warehouse_id uuid references public.erp_warehouses(id)
);

create table if not exists public.erp_expenses (
  id uuid primary key default gen_random_uuid(),
  document_id uuid not null unique references public.erp_documents(id) on delete cascade,
  category_id uuid references public.erp_expense_categories(id) on delete set null,
  amount numeric(14,2) not null check (amount >= 0),
  description text
);

create table if not exists public.erp_journal_entries (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.erp_organizations(id) on delete cascade,
  branch_id uuid references public.erp_branches(id),
  document_id uuid references public.erp_documents(id) on delete set null,
  entry_date timestamptz not null default now(),
  description text,
  status text not null default 'posted' check (status in ('draft','posted','reversed')),
  created_at timestamptz not null default now()
);

create table if not exists public.erp_journal_lines (
  id uuid primary key default gen_random_uuid(),
  journal_entry_id uuid not null references public.erp_journal_entries(id) on delete cascade,
  account_code text not null,
  account_name text not null,
  debit numeric(14,2) not null default 0 check (debit >= 0),
  credit numeric(14,2) not null default 0 check (credit >= 0),
  check (not (debit > 0 and credit > 0))
);

create index if not exists erp_stock_movements_branch_date_idx on public.erp_stock_movements(branch_id, created_at desc);
create index if not exists erp_documents_branch_date_idx on public.erp_documents(branch_id, document_date desc);
create index if not exists erp_journal_entries_org_date_idx on public.erp_journal_entries(organization_id, entry_date desc);

-- Create a fresh empty Halawa workspace and its four operating locations.
insert into public.erp_organizations (name, code)
values ('حلاوة', 'HALAWA')
on conflict (code) do nothing;

with org as (
  select id from public.erp_organizations where code = 'HALAWA'
), branch_seed(name, code, branch_type) as (
  values ('المصنع','FACTORY','factory'),
         ('الهدايا','GIFTS','retail'),
         ('باكوس','BAKOS','retail'),
         ('فلمنج','FLEMING','retail')
)
insert into public.erp_branches (organization_id, name, code, branch_type)
select org.id, branch_seed.name, branch_seed.code, branch_seed.branch_type
from org cross join branch_seed
on conflict (organization_id, code) do nothing;

insert into public.erp_warehouses (branch_id, name, is_default)
select b.id, 'المخزن الرئيسي', true
from public.erp_branches b
join public.erp_organizations o on o.id = b.organization_id
where o.code = 'HALAWA'
on conflict (branch_id, name) do nothing;

-- No historical inventory, sales, users, or financial balances are imported.
