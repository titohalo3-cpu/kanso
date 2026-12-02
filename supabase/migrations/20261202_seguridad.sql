-- Kansō · repaso de seguridad y rendimiento (2026-12-02)
-- Ejecútalo en el SQL Editor DESPUÉS de schema.sql, peliculas.sql, viendo.sql y solo-yo.sql.
-- Es idempotente: se puede repetir sin romper nada.

-- 1. Escritura solo del dueño (lo mismo que solo-yo.sql, por si quedó activo sin-login.sql).
--    La clave anon pública solo puede leer.
revoke insert, update, delete on public.anime_series, public.anime_temporadas from anon;
grant select on public.anime_series, public.anime_temporadas to anon, authenticated;
grant insert, update, delete on public.anime_series, public.anime_temporadas to authenticated;

drop policy if exists "series_escribir" on public.anime_series;
drop policy if exists "temporadas_escribir" on public.anime_temporadas;
create policy "series_escribir" on public.anime_series
  for all to authenticated using (public.anime_es_dueno()) with check (public.anime_es_dueno());
create policy "temporadas_escribir" on public.anime_temporadas
  for all to authenticated using (public.anime_es_dueno()) with check (public.anime_es_dueno());

-- anime_duenos: RLS sin políticas ya la cierra; además se quitan los permisos de la API.
alter table public.anime_duenos enable row level security;
revoke all on public.anime_duenos from anon, authenticated;

-- 2. Validación que faltaba (not valid: solo se comprueba en filas nuevas o editadas,
--    así no falla si ya hay datos antiguos que no cumplen).
alter table public.anime_series drop constraint if exists anime_series_generos_check;
alter table public.anime_series
  add constraint anime_series_generos_check
  check (cardinality(generos) <= 20 and char_length(array_to_string(generos, '|')) <= 400) not valid;

alter table public.anime_series drop constraint if exists anime_series_anilist_id_check;
alter table public.anime_series
  add constraint anime_series_anilist_id_check check (anilist_id > 0) not valid;

alter table public.anime_temporadas drop constraint if exists anime_temporadas_anilist_id_check;
alter table public.anime_temporadas
  add constraint anime_temporadas_anilist_id_check check (anilist_id > 0) not valid;

-- 3. Índice para el orden de la lista (js/datos.js ordena por creado_en descendente).
--    anime_temporadas(serie_id) ya tiene índice en schema.sql.
create index if not exists anime_series_creado_idx on public.anime_series (creado_en desc);

-- 4. Comprobación: RLS activado en las tres tablas y, para anon, solo políticas de lectura.
select tablename, rowsecurity from pg_tables
  where schemaname = 'public' and tablename like 'anime_%';
select tablename, policyname, cmd, roles from pg_policies
  where schemaname = 'public' and tablename like 'anime_%' order by tablename, policyname;
