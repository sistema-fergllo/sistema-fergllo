-- HALAWA ERP — fresh schema v1
create extension if not exists pgcrypto;

create table public.organizations (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 currency text not null default 'EGP',
 created_at timestamptz not null default now()
);

create table public.branches (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null,
 code text,
 is_active boolean not null default true,
 created_at timestamptz not null default now(),
 unique(organization_id,name)
);

create table public.user_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade,
 full_name text not null,
 role text not null check(role in ('owner','admin','accountant','cashier','storekeeper','viewer')),
 branch_id uuid references public.branches(id) on delete set null,
 is_active boolean not null default true,
 created_at timestamptz not null default now()
);

create table public.item_groups (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null,
 unique(organization_id,name)
);

create table public.items (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 group_id uuid references public.item_groups(id) on delete set null,
 sku text,
 barcode text,
 name text not null,
 unit text not null check(unit in ('قطعة','كيلو')),
 sale_price numeric(14,3) not null default 0 check(sale_price>=0),
 is_active boolean not null default true,
 created_at timestamptz not null default now(),
 unique(organization_id,sku)
);

create table public.inventory_balances (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 branch_id uuid not null references public.branches(id) on delete cascade,
 item_id uuid not null references public.items(id) on delete cascade,
 quantity numeric(14,3) not null default 0,
 updated_at timestamptz not null default now(),
 unique(branch_id,item_id)
);

create table public.stock_movements (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 branch_id uuid not null references public.branches(id),
 item_id uuid not null references public.items(id),
 movement_type text not null check(movement_type in ('opening','purchase','sale','transfer_in','transfer_out','adjustment','return')),
 quantity numeric(14,3) not null check(quantity>0),
 reference_id uuid,
 notes text,
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now()
);

create table public.customers (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null, phone text, address text, opening_balance numeric(14,2) not null default 0
);
create table public.suppliers (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null, phone text, address text, opening_balance numeric(14,2) not null default 0
);

create table public.sales (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 branch_id uuid not null references public.branches(id),
 invoice_no bigint generated always as identity,
 customer_id uuid references public.customers(id),
 subtotal numeric(14,2) not null default 0,
 discount numeric(14,2) not null default 0,
 total numeric(14,2) not null default 0,
 paid numeric(14,2) not null default 0,
 payment_method text not null default 'cash',
 status text not null default 'posted' check(status in ('draft','posted','cancelled','returned')),
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now()
);
create table public.sale_lines (
 id uuid primary key default gen_random_uuid(),
 sale_id uuid not null references public.sales(id) on delete cascade,
 item_id uuid not null references public.items(id),
 quantity numeric(14,3) not null check(quantity>0),
 unit_price numeric(14,2) not null check(unit_price>=0),
 line_total numeric(14,2) not null
);

create table public.expenses (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 branch_id uuid references public.branches(id),
 expense_date date not null default current_date,
 category text not null,
 description text,
 amount numeric(14,2) not null check(amount>0),
 payment_method text not null default 'cash',
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now()
);

create table public.stock_transfers (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 from_branch_id uuid not null references public.branches(id),
 to_branch_id uuid not null references public.branches(id),
 transfer_no bigint generated always as identity,
 status text not null default 'draft' check(status in ('draft','sent','received','cancelled')),
 notes text,
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 check(from_branch_id<>to_branch_id)
);
create table public.stock_transfer_lines (
 id uuid primary key default gen_random_uuid(),
 transfer_id uuid not null references public.stock_transfers(id) on delete cascade,
 item_id uuid not null references public.items(id),
 quantity numeric(14,3) not null check(quantity>0)
);

create table public.cash_sessions (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 branch_id uuid not null references public.branches(id),
 opened_by uuid references auth.users(id),
 closed_by uuid references auth.users(id),
 opening_cash numeric(14,2) not null default 0,
 closing_cash numeric(14,2),
 status text not null default 'open' check(status in ('open','closed')),
 opened_at timestamptz not null default now(),
 closed_at timestamptz
);

create table public.accounts (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 code text not null, name text not null,
 account_type text not null check(account_type in ('asset','liability','equity','revenue','expense')),
 parent_id uuid references public.accounts(id),
 unique(organization_id,code)
);
create table public.journal_entries (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 entry_no bigint generated always as identity,
 entry_date date not null default current_date,
 description text not null,
 source_type text,
 source_id uuid,
 status text not null default 'posted' check(status in ('draft','posted','reversed')),
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now()
);
create table public.journal_lines (
 id uuid primary key default gen_random_uuid(),
 entry_id uuid not null references public.journal_entries(id) on delete cascade,
 account_id uuid not null references public.accounts(id),
 branch_id uuid references public.branches(id),
 debit numeric(14,2) not null default 0 check(debit>=0),
 credit numeric(14,2) not null default 0 check(credit>=0),
 check(not (debit>0 and credit>0)),
 check(debit+credit>0)
);

create index on public.items(organization_id,name);
create index on public.sales(organization_id,branch_id,created_at desc);
create index on public.expenses(organization_id,branch_id,expense_date desc);
create index on public.stock_movements(branch_id,item_id,created_at desc);
create index on public.journal_entries(organization_id,entry_date desc);

-- RLS is enabled by default for tenant-owned data; policies must be added
-- with the final authentication/role model before connecting the production UI.
alter table public.organizations enable row level security;
alter table public.branches enable row level security;
alter table public.user_profiles enable row level security;
alter table public.item_groups enable row level security;
alter table public.items enable row level security;
alter table public.inventory_balances enable row level security;
alter table public.stock_movements enable row level security;
alter table public.customers enable row level security;
alter table public.suppliers enable row level security;
alter table public.sales enable row level security;
alter table public.sale_lines enable row level security;
alter table public.expenses enable row level security;
alter table public.stock_transfers enable row level security;
alter table public.stock_transfer_lines enable row level security;
alter table public.cash_sessions enable row level security;
alter table public.accounts enable row level security;
alter table public.journal_entries enable row level security;
alter table public.journal_lines enable row level security;
