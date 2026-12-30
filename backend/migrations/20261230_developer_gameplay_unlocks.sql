-- Developer gameplay unlock overrides (service_role only).
-- Kept separate from player_saves, learning_records, and BKT so mobile cloud saves
-- never overwrite unlocks and real student completion evidence stays untouched.
begin;

create table if not exists public.developer_gameplay_unlocks (
  student_id uuid not null references public.students(id) on delete cascade,
  module_id text not null check (module_id in ('mod_01','mod_02','mod_03','mod_04','mod_05')),
  pretest_unlocked boolean not null default false,
  test_unlocked boolean not null default false,
  unlocked_stages text[] not null default '{}'::text[],
  updated_by text,
  updated_at timestamptz not null default now(),
  primary key (student_id, module_id)
);

alter table public.developer_gameplay_unlocks enable row level security;
revoke all on table public.developer_gameplay_unlocks from public, anon, authenticated;
grant select, insert, update, delete on table public.developer_gameplay_unlocks to service_role;

commit;
notify pgrst, 'reload schema';
