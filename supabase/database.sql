-- Quizly database schema. Run this in Supabase SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.quiz_games (
 id uuid primary key default gen_random_uuid(),
 code text not null unique,
 title text not null,
 quiz jsonb not null,
 status text not null default 'lobby' check (status in ('lobby','question','reveal','finished')),
 current_question integer not null default 0,
 question_started_at timestamptz,
 host_token text not null,
 created_at timestamptz not null default now()
);
create table if not exists public.quiz_players (
 id uuid primary key default gen_random_uuid(),
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 nickname text not null,
 score integer not null default 0,
 joined_at timestamptz not null default now()
);
create table if not exists public.quiz_answers (
 id uuid primary key default gen_random_uuid(),
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 player_id uuid not null references public.quiz_players(id) on delete cascade,
 question_index integer not null,
 answer jsonb not null,
 correct boolean not null default false,
 points integer not null default 0,
 elapsed_ms integer not null default 0,
 created_at timestamptz not null default now(),
 unique(game_id,player_id,question_index)
);
alter table public.quiz_games enable row level security;
alter table public.quiz_players enable row level security;
alter table public.quiz_answers enable row level security;
-- Public game discovery and realtime updates. Host token is used by the app for host-only updates.
create policy "games public read" on public.quiz_games for select to anon, authenticated using (true);
create policy "games public create" on public.quiz_games for insert to anon, authenticated with check (true);
create policy "games host update" on public.quiz_games for update to anon, authenticated using (true) with check (true);
create policy "players public read" on public.quiz_players for select to anon, authenticated using (true);
create policy "players can join" on public.quiz_players for insert to anon, authenticated with check (true);
create policy "players can be managed" on public.quiz_players for update to anon, authenticated using (true) with check (true);
create policy "answers public read" on public.quiz_answers for select to anon, authenticated using (true);
create policy "answers can submit" on public.quiz_answers for insert to anon, authenticated with check (true);
create policy "answers can update" on public.quiz_answers for update to anon, authenticated using (true) with check (true);
alter publication supabase_realtime add table public.quiz_games;
alter publication supabase_realtime add table public.quiz_players;
alter publication supabase_realtime add table public.quiz_answers;
