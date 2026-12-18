-- Halawa ERP authorization baseline
-- Apply after 20261218000100 and 20261218000200.
-- Supabase API exposure for schema "halawa_erp" must be enabled in project settings.
grant usage on schema halawa_erp to authenticated;
grant select, insert, update, delete on all tables in schema halawa_erp to authenticated;
grant usage, select on all sequences in schema halawa_erp to authenticated;

create or replace function halawa_erp.is_org_member(p_org uuid)
returns boolean
language sql stable security definer
set search_path = halawa_erp, public
as $$
  select exists (
    select 1 from user_profiles up
    where up.id = auth.uid()
      and up.organization_id = p_org
      and up.is_active
  );
$$;

create or replace function halawa_erp.is_org_admin(p_org uuid)
returns boolean
language sql stable security definer
set search_path = halawa_erp, public
as $$
  select exists (
    select 1
    from user_profiles up
    join user_branch_roles ubr on ubr.user_id = up.id
    join branches b on b.id = ubr.branch_id
    where up.id = auth.uid()
      and up.organization_id = p_org
      and b.organization_id = p_org
      and up.is_active
      and ubr.role_code in ('owner','admin')
  );
$$;

create or replace function halawa_erp.can_access_branch(p_branch uuid)
returns boolean
language sql stable security definer
set search_path = halawa_erp, public
as $$
  select exists (
    select 1
    from branches b
    join user_profiles up on up.organization_id = b.organization_id
    join user_branch_roles ubr on ubr.user_id = up.id and ubr.branch_id = b.id
    where b.id = p_branch
      and up.id = auth.uid()
      and up.is_active
      and b.is_active
  );
$$;

grant execute on function halawa_erp.is_org_member(uuid) to authenticated;
grant execute on function halawa_erp.is_org_admin(uuid) to authenticated;
grant execute on function halawa_erp.can_access_branch(uuid) to authenticated;

alter table halawa_erp.organizations enable row level security;
alter table halawa_erp.branches enable row level security;
alter table halawa_erp.user_profiles enable row level security;
alter table halawa_erp.user_branch_roles enable row level security;
alter table halawa_erp.accounts enable row level security;
alter table halawa_erp.fiscal_periods enable row level security;
alter table halawa_erp.journal_entries enable row level security;
alter table halawa_erp.journal_lines enable row level security;
alter table halawa_erp.parties enable row level security;
alter table halawa_erp.items enable row level security;
alter table halawa_erp.warehouses enable row level security;
alter table halawa_erp.stock_documents enable row level security;
alter table halawa_erp.stock_document_lines enable row level security;
alter table halawa_erp.stock_ledger enable row level security;
alter table halawa_erp.cash_accounts enable row level security;
alter table halawa_erp.cash_transactions enable row level security;
alter table halawa_erp.recipes enable row level security;
alter table halawa_erp.recipe_lines enable row level security;
alter table halawa_erp.audit_log enable row level security;
alter table halawa_erp.commercial_documents enable row level security;
alter table halawa_erp.commercial_document_lines enable row level security;
alter table halawa_erp.employees enable row level security;
alter table halawa_erp.work_shifts enable row level security;
alter table halawa_erp.attendance enable row level security;
alter table halawa_erp.payroll_runs enable row level security;
alter table halawa_erp.payroll_lines enable row level security;

create policy org_member_read on halawa_erp.organizations
for select to authenticated using (halawa_erp.is_org_member(id));
create policy org_admin_update on halawa_erp.organizations
for update to authenticated using (halawa_erp.is_org_admin(id)) with check (halawa_erp.is_org_admin(id));

create policy branch_member_all on halawa_erp.branches
for all to authenticated
using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));

create policy profile_self_or_admin_read on halawa_erp.user_profiles
for select to authenticated
using (id = auth.uid() or halawa_erp.is_org_admin(organization_id));
create policy profile_admin_manage on halawa_erp.user_profiles
for all to authenticated
using (halawa_erp.is_org_admin(organization_id))
with check (halawa_erp.is_org_admin(organization_id));

create policy role_branch_access on halawa_erp.user_branch_roles
for select to authenticated using (user_id = auth.uid() or halawa_erp.can_access_branch(branch_id));
create policy role_admin_manage on halawa_erp.user_branch_roles
for all to authenticated using (halawa_erp.can_access_branch(branch_id))
with check (halawa_erp.can_access_branch(branch_id));

create policy accounts_org_all on halawa_erp.accounts
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy periods_org_all on halawa_erp.fiscal_periods
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy parties_org_all on halawa_erp.parties
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy items_org_all on halawa_erp.items
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy audit_org_read on halawa_erp.audit_log
for select to authenticated using (organization_id is not null and halawa_erp.is_org_member(organization_id));

create policy warehouse_branch_all on halawa_erp.warehouses
for all to authenticated using (halawa_erp.can_access_branch((select branch_id from halawa_erp.warehouses w where w.id = id)))
with check (halawa_erp.can_access_branch(branch_id));

create policy journal_entry_org_all on halawa_erp.journal_entries
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy journal_line_org_all on halawa_erp.journal_lines
for all to authenticated using (exists (select 1 from halawa_erp.journal_entries e where e.id = entry_id and halawa_erp.is_org_member(e.organization_id)))
with check (exists (select 1 from halawa_erp.journal_entries e where e.id = entry_id and halawa_erp.is_org_member(e.organization_id)));

create policy stock_doc_org_all on halawa_erp.stock_documents
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy stock_line_org_all on halawa_erp.stock_document_lines
for all to authenticated using (exists (select 1 from halawa_erp.stock_documents d where d.id = document_id and halawa_erp.is_org_member(d.organization_id)))
with check (exists (select 1 from halawa_erp.stock_documents d where d.id = document_id and halawa_erp.is_org_member(d.organization_id)));
create policy stock_ledger_org_all on halawa_erp.stock_ledger
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));

create policy cash_account_branch_all on halawa_erp.cash_accounts
for all to authenticated using (halawa_erp.can_access_branch(branch_id))
with check (halawa_erp.can_access_branch(branch_id));
create policy cash_tx_branch_all on halawa_erp.cash_transactions
for all to authenticated using (exists (select 1 from halawa_erp.cash_accounts c where c.id = cash_account_id and halawa_erp.can_access_branch(c.branch_id)))
with check (exists (select 1 from halawa_erp.cash_accounts c where c.id = cash_account_id and halawa_erp.can_access_branch(c.branch_id)));

create policy recipes_org_all on halawa_erp.recipes
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy recipe_lines_org_all on halawa_erp.recipe_lines
for all to authenticated using (exists (select 1 from halawa_erp.recipes r where r.id = recipe_id and halawa_erp.is_org_member(r.organization_id)))
with check (exists (select 1 from halawa_erp.recipes r where r.id = recipe_id and halawa_erp.is_org_member(r.organization_id)));

create policy commercial_org_all on halawa_erp.commercial_documents
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy commercial_lines_org_all on halawa_erp.commercial_document_lines
for all to authenticated using (exists (select 1 from halawa_erp.commercial_documents d where d.id = document_id and halawa_erp.is_org_member(d.organization_id)))
with check (exists (select 1 from halawa_erp.commercial_documents d where d.id = document_id and halawa_erp.is_org_member(d.organization_id)));

create policy employees_org_all on halawa_erp.employees
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy shifts_branch_all on halawa_erp.work_shifts
for all to authenticated using (halawa_erp.can_access_branch(branch_id))
with check (halawa_erp.can_access_branch(branch_id));
create policy attendance_org_all on halawa_erp.attendance
for all to authenticated using (exists (select 1 from halawa_erp.employees e where e.id = employee_id and halawa_erp.is_org_member(e.organization_id)))
with check (exists (select 1 from halawa_erp.employees e where e.id = employee_id and halawa_erp.is_org_member(e.organization_id)));
create policy payroll_org_all on halawa_erp.payroll_runs
for all to authenticated using (halawa_erp.is_org_member(organization_id))
with check (halawa_erp.is_org_member(organization_id));
create policy payroll_lines_org_all on halawa_erp.payroll_lines
for all to authenticated using (exists (select 1 from halawa_erp.payroll_runs p where p.id = payroll_run_id and halawa_erp.is_org_member(p.organization_id)))
with check (exists (select 1 from halawa_erp.payroll_runs p where p.id = payroll_run_id and halawa_erp.is_org_member(p.organization_id)));
