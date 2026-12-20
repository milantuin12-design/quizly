-- Quizly secure multiplayer schema. Run once in Supabase SQL Editor.
create extension if not exists pgcrypto;
create extension if not exists fuzzystrmatch;

create table if not exists public.quiz_games (
 id uuid primary key default gen_random_uuid(),
 code text not null unique,
 title text not null,
 quiz jsonb not null,
 status text not null default 'lobby' check (status in ('lobby','question','reveal','finished')),
 current_question integer not null default 0,
 question_started_at timestamptz,
 created_at timestamptz not null default now()
);
alter table public.quiz_games drop column if exists host_token;
alter table public.quiz_games add column if not exists revealed_answer jsonb;

create table if not exists public.quiz_game_secrets (
 game_id uuid primary key references public.quiz_games(id) on delete cascade,
 host_token_hash text not null,
 answer_keys jsonb not null
);
create table if not exists public.quiz_players (
 id uuid primary key default gen_random_uuid(),
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 nickname text not null check (char_length(nickname) between 1 and 20),
 score integer not null default 0,
 case_sensitive boolean default null,
 punctuation_sensitive boolean default null,
 dyslexia_mode boolean default null,
 joined_at timestamptz not null default now(),
 team text
);
alter table public.quiz_players add column if not exists case_sensitive boolean default null;
alter table public.quiz_players add column if not exists punctuation_sensitive boolean default null;
alter table public.quiz_players add column if not exists dyslexia_mode boolean default null;
alter table public.quiz_players add column if not exists team text;

create table if not exists public.quiz_player_secrets (
 player_id uuid primary key references public.quiz_players(id) on delete cascade,
 token_hash text not null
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
 graded boolean not null default true,
 created_at timestamptz not null default now(),
 unique(game_id,player_id,question_index)
);
alter table public.quiz_answers add column if not exists graded boolean not null default true;

alter table public.quiz_games enable row level security;
alter table public.quiz_players enable row level security;
alter table public.quiz_answers enable row level security;
alter table public.quiz_game_secrets enable row level security;
alter table public.quiz_player_secrets enable row level security;
drop policy if exists "games public read" on public.quiz_games;
drop policy if exists "games public create" on public.quiz_games;
drop policy if exists "games host update" on public.quiz_games;
drop policy if exists "players public read" on public.quiz_players;
drop policy if exists "players can join" on public.quiz_players;
drop policy if exists "players can be managed" on public.quiz_players;
drop policy if exists "answers public read" on public.quiz_answers;
drop policy if exists "answers can submit" on public.quiz_answers;
drop policy if exists "answers can update" on public.quiz_answers;
drop policy if exists "games readable" on public.quiz_games;
drop policy if exists "players readable" on public.quiz_players;
drop policy if exists "answers readable" on public.quiz_answers;
create policy "games readable" on public.quiz_games for select to anon, authenticated using (true);
create policy "players readable" on public.quiz_players for select to anon, authenticated using (true);
create policy "answers readable" on public.quiz_answers for select to anon, authenticated using (true);
-- No direct anon writes. All mutations go through the security-definer RPCs below.
revoke all on public.quiz_game_secrets, public.quiz_player_secrets from anon, authenticated;
revoke insert, update, delete on public.quiz_games, public.quiz_players, public.quiz_answers from anon, authenticated;
grant select on public.quiz_games, public.quiz_players, public.quiz_answers to anon, authenticated;

create or replace function public.quizly_create_game(p_code text,p_title text,p_quiz jsonb)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare v_id uuid; v_token text:=encode(gen_random_bytes(32),'hex'); v_public jsonb; v_keys jsonb;
begin
 if length(p_code)<>6 or jsonb_typeof(p_quiz)<>'array' or jsonb_array_length(p_quiz)=0 then raise exception 'Ongeldige quiz'; end if;
 select jsonb_agg(q - 'correct' - 'correctNumber' - 'example' - 'notes' order by ord),
        jsonb_agg(jsonb_build_object('type',q->>'type','correct',coalesce(q->'correct','[]'::jsonb),'correctNumber',q->'correctNumber','example',q->'example','caseSensitive',q->'caseSensitive','punctuationSensitive',q->'punctuationSensitive','dyslexiaMode',q->'dyslexiaMode') order by ord)
 into v_public,v_keys from jsonb_array_elements(p_quiz) with ordinality as items(q,ord);
 insert into quiz_games(code,title,quiz) values(p_code,left(p_title,100),v_public) returning id into v_id;
 insert into quiz_game_secrets(game_id,host_token_hash,answer_keys) values(v_id,encode(digest(v_token,'sha256'),'hex'),v_keys);
 return jsonb_build_object('id',v_id,'host_token',v_token);
end $$;

create or replace function public.quizly_host_get_keys(p_game_id uuid,p_token text)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare v_keys jsonb;
begin
 select answer_keys into v_keys from quiz_game_secrets
 where game_id=p_game_id and host_token_hash=encode(digest(p_token,'sha256'),'hex');
 if v_keys is null then raise exception 'Geen hosttoegang'; end if;
 return v_keys;
end $$;

create or replace function public.quizly_join_game(p_code text,p_nickname text)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare v_game quiz_games%rowtype; v_player uuid; v_token text:=encode(gen_random_bytes(32),'hex');
begin
 select * into v_game from quiz_games where code=p_code and status<>'finished';
 if not found then raise exception 'Spel niet gevonden'; end if;
 if (select count(*) from quiz_players where game_id=v_game.id)>=100 then raise exception 'Dit spel zit vol'; end if;
 insert into quiz_players(game_id,nickname) values(v_game.id,left(trim(p_nickname),20)) returning id into v_player;
 insert into quiz_player_secrets(player_id,token_hash) values(v_player,encode(digest(v_token,'sha256'),'hex'));
 return jsonb_build_object('player_id',v_player,'player_token',v_token,'game_id',v_game.id);
end $$;

create or replace function public.quizly_host_update(p_game_id uuid,p_token text,p_patch jsonb)
returns boolean language plpgsql security definer set search_path=public,extensions as $$
begin
 if not exists(select 1 from quiz_game_secrets where game_id=p_game_id and host_token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Geen hosttoegang'; end if;
 update quiz_games set
 status=coalesce(p_patch->>'status',status),
 current_question=coalesce((p_patch->>'current_question')::int,current_question),
 question_started_at=case when p_patch ? 'question_started_at' then (p_patch->>'question_started_at')::timestamptz else question_started_at end,
 revealed_answer=case
   when p_patch->>'status'='reveal' then (select answer_keys->coalesce((p_patch->>'current_question')::int,current_question) from quiz_game_secrets where game_id=p_game_id)
   when p_patch->>'status'='question' then null
   else revealed_answer
 end
 where id=p_game_id;
 return true;
end $$;

create or replace function public.quizly_submit_answer(p_game_id uuid,p_player_id uuid,p_token text,p_question integer,p_answer jsonb)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare v_game quiz_games%rowtype; v_key jsonb; v_ok boolean:=false; v_elapsed integer; v_points integer:=0; v_max integer; v_case boolean:=false; v_punct boolean:=false; v_dys boolean:=false; v_expected text; v_given text;
begin
 if not exists(select 1 from quiz_player_secrets where player_id=p_player_id and token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Spelersessie ongeldig'; end if;
 select * into v_game from quiz_games where id=p_game_id;
 if v_game.status<>'question' or v_game.current_question<>p_question then raise exception 'Deze vraag is niet actief'; end if;
 select answer_keys->p_question into v_key from quiz_game_secrets where game_id=p_game_id;
 if v_key is null then raise exception 'Antwoordsleutel ontbreekt'; end if;
 select coalesce(case_sensitive,(v_game.quiz->p_question->>'caseSensitive')::boolean,false),coalesce(punctuation_sensitive,(v_game.quiz->p_question->>'punctuationSensitive')::boolean,false),coalesce(dyslexia_mode,(v_game.quiz->p_question->>'dyslexiaMode')::boolean,false) into v_case,v_punct,v_dys from quiz_players where id=p_player_id and game_id=p_game_id;
 if v_key->>'type' in ('multiple','multi','boolean') then
   v_ok := (select array_agg(value order by value) from jsonb_array_elements_text(case when jsonb_typeof(p_answer)='array' then p_answer else jsonb_build_array(p_answer) end))
       = (select array_agg(value order by value) from jsonb_array_elements_text(coalesce(v_key->'correct','[]'::jsonb)));
 elsif v_key->>'type' in ('number','numberline') then
   v_ok := abs((p_answer#>>'{}')::numeric - (v_key->>'correctNumber')::numeric) <= coalesce((v_game.quiz->p_question->>'tolerance')::numeric,0);
 elsif v_key->>'type' in ('short','manual','order','matching','image','video','audio','hotspot') then
   v_given:=trim(coalesce(p_answer#>>'{}',''));
   v_expected:=trim(coalesce(v_key->>'example',''));
   if not v_case then v_given:=lower(v_given); v_expected:=lower(v_expected); end if;
   if not v_punct then
     v_given:=regexp_replace(v_given,'[[:punct:][:space:]]','','g');
     v_expected:=regexp_replace(v_expected,'[[:punct:][:space:]]','','g');
   end if;
   if v_key->>'type' in ('manual','order','matching','image','video','audio','hotspot') then v_ok:=false;
   elsif v_dys and length(v_expected)>0 and length(v_expected)<=255 and length(v_given)<=255 then
     v_ok:=levenshtein(v_given,v_expected)<=floor(length(v_expected)*0.5);
   else v_ok:=v_given=v_expected; end if;
 end if;
 v_elapsed:=greatest(0,extract(epoch from (now()-v_game.question_started_at))*1000)::int;
 v_max:=coalesce((v_game.quiz->p_question->>'points')::int,1000);
 if v_ok and v_key->>'type' not in ('manual','order','matching','image','video','audio','hotspot') then if v_dys then v_points:=v_max; else v_points:=greatest(0,round(v_max * greatest(0,1-(v_elapsed/1000.0)/coalesce((v_game.quiz->p_question->>'seconds')::numeric,20)*0.7))::int); end if; end if;
 insert into quiz_answers(game_id,player_id,question_index,answer,correct,points,elapsed_ms,graded)
 values(p_game_id,p_player_id,p_question,p_answer,v_ok,v_points,v_elapsed,v_key->>'type' not in ('manual','order','matching','image','video','audio','hotspot'))
 on conflict(game_id,player_id,question_index) do nothing;
 if found then update quiz_players set score=score+v_points where id=p_player_id; end if;
 return jsonb_build_object('correct',v_ok,'points',v_points);
end $$;

create or replace function public.quizly_host_edit_player(p_game_id uuid,p_token text,p_player_id uuid,p_nickname text,p_score integer)
returns boolean language plpgsql security definer set search_path=public,extensions as $$
begin
 if not exists(select 1 from quiz_game_secrets where game_id=p_game_id and host_token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Geen hosttoegang'; end if;
 update quiz_players set nickname=left(trim(p_nickname),20),score=greatest(0,least(10000000,p_score)) where id=p_player_id and game_id=p_game_id;
 return found;
end $$;

grant execute on function public.quizly_create_game(text,text,jsonb) to anon,authenticated;
grant execute on function public.quizly_host_get_keys(uuid,text) to anon,authenticated;
grant execute on function public.quizly_join_game(text,text) to anon,authenticated;
grant execute on function public.quizly_host_update(uuid,text,jsonb) to anon,authenticated;
grant execute on function public.quizly_submit_answer(uuid,uuid,text,integer,jsonb) to anon,authenticated;
grant execute on function public.quizly_host_edit_player(uuid,text,uuid,text,integer) to anon,authenticated;

do $$ begin
 alter publication supabase_realtime add table public.quiz_games;
exception when duplicate_object then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.quiz_players;
exception when duplicate_object then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.quiz_answers;
exception when duplicate_object then null; end $$;


-- Per-speler nakijkinstellingen. Alleen de host kan deze wijzigen.
create or replace function public.quizly_host_set_player_options(
 p_game_id uuid,p_token text,p_player_id uuid,p_case_sensitive boolean,p_punctuation_sensitive boolean,p_dyslexia_mode boolean
) returns boolean language plpgsql security definer set search_path=public,extensions as $$
begin
 if not exists(select 1 from quiz_game_secrets where game_id=p_game_id and host_token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Geen hosttoegang'; end if;
 update quiz_players set case_sensitive=p_case_sensitive,punctuation_sensitive=p_punctuation_sensitive,dyslexia_mode=p_dyslexia_mode
 where id=p_player_id and game_id=p_game_id;
 return found;
end $$;

-- Host kan een open antwoord per speler beoordelen of achteraf corrigeren.
create or replace function public.quizly_host_grade_answer(
 p_game_id uuid,p_token text,p_player_id uuid,p_question integer,p_correct boolean,p_points integer
) returns boolean language plpgsql security definer set search_path=public,extensions as $$
declare v_old integer; v_new integer:=greatest(0,least(10000,coalesce(p_points,0)));
begin
 if not exists(select 1 from quiz_game_secrets where game_id=p_game_id and host_token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Geen hosttoegang'; end if;
 select points into v_old from quiz_answers where game_id=p_game_id and player_id=p_player_id and question_index=p_question for update;
 if not found then raise exception 'Antwoord niet gevonden'; end if;
 if not coalesce(p_correct,false) then v_new:=0; end if;
 update quiz_answers set correct=coalesce(p_correct,false),points=v_new,graded=true where game_id=p_game_id and player_id=p_player_id and question_index=p_question;
 update quiz_players set score=greatest(0,score-coalesce(v_old,0)+v_new) where id=p_player_id and game_id=p_game_id;
 return true;
end $$;
grant execute on function public.quizly_host_set_player_options(uuid,text,uuid,boolean,boolean,boolean) to anon,authenticated;
grant execute on function public.quizly_host_grade_answer(uuid,text,uuid,integer,boolean,integer) to anon,authenticated;

-- Team selection by a player, authenticated with the private player token.
create or replace function public.quizly_player_set_team(p_player_id uuid,p_token text,p_team text)
returns boolean language plpgsql security definer set search_path=public,extensions as $$
begin
 if not exists(select 1 from quiz_player_secrets where player_id=p_player_id and token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Spelersessie ongeldig'; end if;
 update quiz_players set team=nullif(left(trim(coalesce(p_team,'')),30),'') where id=p_player_id;
 return found;
end $$;
grant execute on function public.quizly_player_set_team(uuid,text,text) to anon,authenticated;

-- Host kan een speler veilig uit een lopend spel verwijderen.
create or replace function public.quizly_host_remove_player(p_game_id uuid,p_token text,p_player_id uuid)
returns boolean language plpgsql security definer set search_path=public,extensions as $$
begin
 if not exists(select 1 from quiz_game_secrets where game_id=p_game_id and host_token_hash=encode(digest(p_token,'sha256'),'hex')) then raise exception 'Geen hosttoegang'; end if;
 delete from quiz_players where id=p_player_id and game_id=p_game_id;
 return found;
end $$;
grant execute on function public.quizly_host_remove_player(uuid,text,uuid) to anon,authenticated;
