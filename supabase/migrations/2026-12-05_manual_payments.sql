-- Manual GCash payment verification for merchant plans. Run after schema.sql.

alter table public.merchants add column if not exists plan_expires_at timestamptz;

-- Merchants can no longer set their own plan. Only an approved payment changes it.
revoke insert, update on public.merchants from authenticated;
grant insert (user_id, biz, phone) on public.merchants to authenticated;
grant update (biz, phone) on public.merchants to authenticated;

create table public.admins (user_id uuid primary key references auth.users(id) on delete cascade);
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.admins where user_id = auth.uid()) $$;

create table public.plans (
  name text primary key check (name in ('Pro','Premium')),
  price numeric(10,2) not null check (price > 0)
);
insert into public.plans values ('Pro', 299), ('Premium', 599);

create table public.payment_settings (
  id int primary key default 1 check (id = 1),
  gcash_name text not null default '',
  gcash_number text not null default ''
);
insert into public.payment_settings (id) values (1);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  merchant_id bigint not null references public.merchants(id) on delete cascade,
  plan text not null references public.plans(name),
  amount numeric(10,2) not null,
  reference_no text not null check (reference_no ~ '^[0-9]{13}$'),
  sender_name text,
  screenshot_path text not null,
  status text not null default 'Pending' check (status in ('Pending','Approved','Rejected')),
  admin_note text,
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
-- one GCash reference number can be used only once (rejected ones may be resubmitted)
create unique index payments_ref_active on public.payments (reference_no) where status in ('Pending','Approved');
create index on public.payments (merchant_id);
create index on public.payments (status);

-- amount always comes from the plans table, never from the browser
create or replace function public.payments_fill() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  select price into new.amount from public.plans where name = new.plan;
  new.status := 'Pending'; new.admin_note := null; new.reviewed_by := null; new.reviewed_at := null;
  return new;
end $$;
create trigger payments_fill_t before insert on public.payments
  for each row execute function public.payments_fill();

-- admin can only review a Pending payment, and only change status and note
create or replace function public.payments_guard() returns trigger
language plpgsql as $$
begin
  if old.status <> 'Pending' then raise exception 'Already reviewed'; end if;
  if (new.merchant_id,new.plan,new.amount,new.reference_no,new.sender_name,new.screenshot_path)
     is distinct from
     (old.merchant_id,old.plan,old.amount,old.reference_no,old.sender_name,old.screenshot_path)
  then raise exception 'Only the status and note can be changed'; end if;
  if new.status = 'Rejected' and coalesce(btrim(new.admin_note), '') = '' then
    raise exception 'Add a reason when rejecting';
  end if;
  new.reviewed_by := auth.uid(); new.reviewed_at := now();
  return new;
end $$;
create trigger payments_guard_t before update on public.payments
  for each row execute function public.payments_guard();

-- approval activates the plan for 30 days and notifies the merchant
create or replace function public.payments_apply() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'Approved' then
    update public.merchants
       set plan_expires_at = case when plan = new.plan and plan_expires_at > now() then plan_expires_at else now() end + interval '30 days',
           plan = new.plan
     where id = new.merchant_id;
  end if;
  insert into public.messages (user_id, from_name, body)
  select m.user_id, 'Service Buddy AI',
         case when new.status = 'Approved'
              then 'Payment received. Your ' || new.plan || ' plan is active for 30 days.'
              else 'Your payment was not approved: ' || new.admin_note end
    from public.merchants m where m.id = new.merchant_id and m.user_id is not null;
  return new;
end $$;
create trigger payments_apply_t after update of status on public.payments
  for each row when (new.status <> 'Pending') execute function public.payments_apply();

alter table public.admins enable row level security;
alter table public.plans enable row level security;
alter table public.payment_settings enable row level security;
alter table public.payments enable row level security;

create policy admins_self on public.admins for select to authenticated using (user_id = auth.uid());
create policy plans_read on public.plans for select using (true);
create policy pay_settings_read on public.payment_settings for select using (true);
create policy pay_settings_update on public.payment_settings for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy payments_read on public.payments for select to authenticated using (merchant_id = public.my_merchant_id() or public.is_admin());
create policy payments_insert on public.payments for insert to authenticated with check (merchant_id = public.my_merchant_id());
create policy payments_review on public.payments for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- Private bucket for payment screenshots (images only, 5 MB)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('payment-proofs', 'payment-proofs', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
create policy proofs_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'payment-proofs' and (storage.foldername(name))[1] = auth.uid()::text);
create policy proofs_read on storage.objects for select to authenticated
  using (bucket_id = 'payment-proofs' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
create policy proofs_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'payment-proofs' and (storage.foldername(name))[1] = auth.uid()::text);

-- Make yourself the admin (sign up in the app first, then run with your email):
-- insert into public.admins (user_id) select id from auth.users where email = 'YOU@EXAMPLE.COM';
-- Set your GCash details:
-- update public.payment_settings set gcash_name = 'Your Name', gcash_number = '09XX XXX XXXX' where id = 1;
