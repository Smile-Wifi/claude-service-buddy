-- Service Buddy AI schema. Run once in Supabase: SQL Editor > New query > Run.
create extension if not exists pgcrypto;

create table public.merchants (
  id bigint generated always as identity (start with 1007) primary key,
  user_id uuid unique references auth.users(id) on delete cascade,  -- null = demo merchant
  biz text not null,
  phone text not null default '',
  plan text not null default 'Free' check (plan in ('Free','Pro','Premium')),
  created_at timestamptz not null default now()
);
create table public.services (
  id uuid primary key default gen_random_uuid(),
  merchant_id bigint not null references public.merchants(id) on delete cascade,
  name text not null,
  category text not null,
  rate numeric(10,2) not null check (rate > 0),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  service_id uuid references public.services(id) on delete set null,
  merchant_id bigint not null references public.merchants(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  service_name text not null,
  category text not null,
  rate numeric(10,2) not null,
  customer_name text not null,
  phone text not null,
  address text not null,
  notes text,
  scheduled_at timestamptz not null,
  status text not null default 'Pending' check (status in ('Pending','Confirmed','Declined','Completed')),
  created_at timestamptz not null default now()
);
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  from_name text not null,
  body text not null,
  created_at timestamptz not null default now()
);
create table public.admin_messages (
  id uuid primary key default gen_random_uuid(),
  merchant_id bigint not null references public.merchants(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now()
);
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  merchant_id bigint not null references public.merchants(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  comment text,
  created_at timestamptz not null default now()
);
create table public.ad_assets (  -- written by the Vercel functions (service role)
  id uuid primary key default gen_random_uuid(),
  merchant_id bigint not null references public.merchants(id) on delete cascade,
  service_id uuid references public.services(id) on delete set null,
  kind text not null check (kind in ('poster','video')),
  prompt text,
  path text not null,
  url text not null,
  created_at timestamptz not null default now()
);
create index on public.services (merchant_id);
create index on public.bookings (merchant_id);
create index on public.bookings (customer_id);

-- helper: the merchant id of the signed-in user
create or replace function public.my_merchant_id() returns bigint
language sql stable security definer set search_path = public as
$$ select id from public.merchants where user_id = auth.uid() $$;

-- bookings: copy service details server-side so customers cannot fake price or merchant
create or replace function public.bookings_fill() returns trigger
language plpgsql security definer set search_path = public as $$
declare s public.services%rowtype;
begin
  select * into s from public.services where id = new.service_id and active;
  if not found then raise exception 'Service not available'; end if;
  new.merchant_id := s.merchant_id; new.service_name := s.name;
  new.category := s.category; new.rate := s.rate; new.status := 'Pending';
  return new;
end $$;
create trigger bookings_fill_t before insert on public.bookings
  for each row execute function public.bookings_fill();

-- bookings: merchants may change only the status
create or replace function public.bookings_guard() returns trigger
language plpgsql as $$
begin
  if (new.merchant_id,new.customer_id,new.service_name,new.category,new.rate,new.customer_name,new.phone,new.address,new.notes,new.scheduled_at)
     is distinct from
     (old.merchant_id,old.customer_id,old.service_name,old.category,old.rate,old.customer_name,old.phone,old.address,old.notes,old.scheduled_at)
  then raise exception 'Only the status can be changed'; end if;
  return new;
end $$;
create trigger bookings_guard_t before update on public.bookings
  for each row execute function public.bookings_guard();

-- inbox message to the customer on new booking and on every status change
create or replace function public.bookings_notify() returns trigger
language plpgsql security definer set search_path = public as $$
declare biz text;
begin
  select m.biz into biz from public.merchants m where m.id = new.merchant_id;
  if tg_op = 'INSERT' then
    insert into public.messages(user_id, from_name, body)
    values (new.customer_id, biz, 'Got your request for ' || new.service_name || '. We will confirm shortly.');
  elsif new.status is distinct from old.status then
    insert into public.messages(user_id, from_name, body)
    values (new.customer_id, biz, 'Your ' || new.service_name || ' booking is ' || lower(new.status) || '.');
  end if;
  return new;
end $$;
create trigger bookings_notify_t after insert or update of status on public.bookings
  for each row execute function public.bookings_notify();

-- Row Level Security
alter table public.merchants enable row level security;
alter table public.services enable row level security;
alter table public.bookings enable row level security;
alter table public.messages enable row level security;
alter table public.admin_messages enable row level security;
alter table public.reviews enable row level security;
alter table public.ad_assets enable row level security;

create policy merchants_read on public.merchants for select using (true);
create policy merchants_insert on public.merchants for insert to authenticated with check (user_id = auth.uid());
create policy merchants_update on public.merchants for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy merchants_delete on public.merchants for delete to authenticated using (user_id = auth.uid());

create policy services_read on public.services for select using (active or merchant_id = public.my_merchant_id());
create policy services_insert on public.services for insert to authenticated with check (merchant_id = public.my_merchant_id());
create policy services_update on public.services for update to authenticated using (merchant_id = public.my_merchant_id()) with check (merchant_id = public.my_merchant_id());
create policy services_delete on public.services for delete to authenticated using (merchant_id = public.my_merchant_id());

create policy bookings_read on public.bookings for select to authenticated using (customer_id = auth.uid() or merchant_id = public.my_merchant_id());
create policy bookings_insert on public.bookings for insert to authenticated with check (customer_id = auth.uid());
create policy bookings_update on public.bookings for update to authenticated using (merchant_id = public.my_merchant_id());

create policy messages_read on public.messages for select to authenticated using (user_id = auth.uid());

create policy admin_messages_insert on public.admin_messages for insert to authenticated
  with check (user_id = auth.uid() and merchant_id = public.my_merchant_id());

create policy reviews_read on public.reviews for select using (true);
create policy reviews_insert on public.reviews for insert to authenticated
  with check (customer_id = auth.uid() and exists (
    select 1 from public.bookings b
    where b.id = booking_id and b.customer_id = auth.uid()
      and b.status = 'Completed' and b.merchant_id = reviews.merchant_id));

create policy ad_assets_read on public.ad_assets for select to authenticated using (merchant_id = public.my_merchant_id());

-- Storage bucket for generated posters and videos
insert into storage.buckets (id, name, public) values ('ads', 'ads', true) on conflict (id) do nothing;
create policy ads_public_read on storage.objects for select using (bucket_id = 'ads');
create policy ads_own_folder_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'ads' and (storage.foldername(name))[1] = auth.uid()::text);
