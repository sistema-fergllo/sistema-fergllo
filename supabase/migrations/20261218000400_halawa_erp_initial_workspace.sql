-- Initial Halawa workspace seed. Safe to run more than once.
with org as (
  insert into halawa_erp.organizations (name, currency_code)
  select 'بابا فينو', 'EGP'
  where not exists (
    select 1 from halawa_erp.organizations where name = 'بابا فينو'
  )
  returning id
), chosen_org as (
  select id from org
  union all
  select id from halawa_erp.organizations where name = 'بابا فينو'
  limit 1
)
insert into halawa_erp.branches (organization_id, code, name, branch_type)
select o.id, v.code, v.name, v.branch_type
from chosen_org o
cross join (values
  ('FACTORY','المصنع','factory'),
  ('FLEMING','فلمنج','branch'),
  ('HEDAYA','الهدايا','branch'),
  ('BAKOS','باكوس','branch')
) as v(code,name,branch_type)
where not exists (
  select 1 from halawa_erp.branches b
  where b.organization_id = o.id and b.code = v.code
);

with org as (
  select id from halawa_erp.organizations where name = 'بابا فينو' order by created_at limit 1
)
insert into halawa_erp.accounts (organization_id, code, name, account_type, normal_side, is_control)
select org.id, a.code, a.name, a.account_type, a.normal_side, a.is_control
from org
cross join (values
 ('1000','الأصول','asset','debit',true),
 ('1100','النقدية بالخزينة','asset','debit',false),
 ('1200','البنوك','asset','debit',false),
 ('1300','العملاء','asset','debit',true),
 ('1400','المخزون','asset','debit',false),
 ('1500','الأصول الثابتة','asset','debit',false),
 ('2000','الالتزامات','liability','credit',true),
 ('2100','الموردون','liability','credit',true),
 ('2200','مصروفات مستحقة','liability','credit',false),
 ('3000','حقوق الملكية','equity','credit',true),
 ('3100','رأس المال','equity','credit',false),
 ('3200','الأرباح المحتجزة','equity','credit',false),
 ('4000','الإيرادات','revenue','credit',true),
 ('4100','إيرادات المبيعات','revenue','credit',false),
 ('4200','إيرادات أخرى','revenue','credit',false),
 ('5000','المصروفات','expense','debit',true),
 ('5100','تكلفة البضاعة المباعة','expense','debit',false),
 ('5200','مصروفات التشغيل','expense','debit',false),
 ('5300','الأجور والمرتبات','expense','debit',false),
 ('5400','الهالك والتالف','expense','debit',false)
) as a(code,name,account_type,normal_side,is_control)
where not exists (
  select 1 from halawa_erp.accounts x
  where x.organization_id = org.id and x.code = a.code
);
