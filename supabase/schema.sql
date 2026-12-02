-- Run in Supabase > SQL Editor (used in the cloud-sync phase)
create table public.categories (
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null, type text not null check (type in ('in','out')),
  primary key (user_id, name, type));
create table public.transactions (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  at timestamptz not null, type text not null check (type in ('in','out')),
  category text not null, note text not null default '',
  amount numeric(14,2) not null check (amount > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted boolean not null default false);
create index on public.transactions (user_id, at);
create table public.settings (
  user_id uuid primary key references auth.users(id) on delete cascade default auth.uid(),
  starting_balance numeric(14,2) not null default 0, currency text not null default 'BDT');
alter table public.categories enable row level security;
alter table public.transactions enable row level security;
alter table public.settings enable row level security;
create policy "own categories" on public.categories for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "own transactions" on public.transactions for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "own settings" on public.settings for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
