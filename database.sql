-- Execute once in a NEW dedicated Supabase project. No public table access.
create table if not exists public.market_wallets(user_id uuid primary key references auth.users(id) on delete cascade,credits integer not null default 1 check(credits>=0));
create table if not exists public.market_reservations(id uuid primary key,user_id uuid not null references auth.users(id) on delete cascade,created_at timestamptz not null default now(),state text not null default 'reserved' check(state in ('reserved','spent','restored')));
create table if not exists public.market_daily(day date primary key,num integer not null default 0 check(num>=0));
create table if not exists public.market_payments(session_id text primary key,user_id uuid not null references auth.users(id),credits integer not null check(credits>0),created_at timestamptz default now());
alter table public.market_wallets enable row level security;
alter table public.market_reservations enable row level security;
alter table public.market_daily enable row level security;
alter table public.market_payments enable row level security;
revoke all on public.market_wallets,public.market_reservations,public.market_daily,public.market_payments from anon,authenticated,public;
grant select,insert,update on public.market_wallets,public.market_reservations,public.market_daily,public.market_payments to service_role;
create or replace function public.market_balance(p_user uuid) returns integer language plpgsql security invoker set search_path='' as $$ declare b integer; begin insert into public.market_wallets(user_id) values(p_user) on conflict do nothing; select credits into b from public.market_wallets where user_id=p_user;return b;end;$$;
create or replace function public.market_reserve(p_user uuid,p_id uuid,p_daily_limit integer) returns text language plpgsql security invoker set search_path='' as $$ declare b integer;d date := (now() at time zone 'UTC')::date; n integer;begin
insert into public.market_wallets(user_id) values(p_user) on conflict do nothing;select credits into b from public.market_wallets where user_id=p_user for update;if b<1 then return 'empty';end if;
insert into public.market_daily(day) values(d) on conflict do nothing;select num into n from public.market_daily where day=d for update;if n>=p_daily_limit then return 'limit';end if;
update public.market_wallets set credits=credits-1 where user_id=p_user;update public.market_daily set num=num+1 where day=d;insert into public.market_reservations(id,user_id) values(p_id,p_user);return 'ok';end;$$;
create or replace function public.market_finish(p_id uuid,p_success boolean) returns boolean language plpgsql security invoker set search_path='' as $$ declare u uuid;begin
update public.market_reservations set state=case when p_success then 'spent' else 'restored' end where id=p_id and state='reserved' returning user_id into u;
if u is not null and not p_success then update public.market_wallets set credits=credits+1 where user_id=u;end if;return u is not null;end;$$;
create or replace function public.market_fulfill(p_user uuid,p_session text,p_credits integer) returns boolean language plpgsql security invoker set search_path='' as $$ declare s text;begin
insert into public.market_payments(session_id,user_id,credits) values(p_session,p_user,p_credits) on conflict do nothing returning session_id into s;if s is null then return false;end if;
insert into public.market_wallets(user_id,credits) values(p_user,1+p_credits) on conflict(user_id) do update set credits=public.market_wallets.credits+p_credits;return true;end;$$;
revoke execute on function public.market_balance(uuid),public.market_reserve(uuid,uuid,integer),public.market_finish(uuid,boolean),public.market_fulfill(uuid,text,integer) from public,anon,authenticated;
grant execute on function public.market_balance(uuid),public.market_reserve(uuid,uuid,integer),public.market_finish(uuid,boolean),public.market_fulfill(uuid,text,integer) to service_role;

