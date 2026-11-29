-- ==========================================================================
-- Scheda Full Body — schema Supabase
--
-- ATTENZIONE: questo file è RICOSTRUITO leggendo le chiamate REST che il
-- codice (src/app.js) fa davvero, non un dump del progetto Supabase live.
-- Non ho accesso al progetto Supabase reale per verificarlo. Prima di
-- applicarlo, controllate che corrisponda a quello che vedete nella vostra
-- dashboard Supabase (Table Editor), soprattutto per vincoli, indici e
-- policy RLS che potrebbero esistere ma non lasciare traccia nel codice
-- client (es. trigger, funzioni, policy più restrittive di quelle minime
-- qui sotto).
--
-- Le due tabelle sotto sono confermate dal codice (endpoint REST + corpo
-- delle richieste in src/app.js, funzioni pullAndMerge/pushNow e
-- pullAIKeys/pushAIKeys). La terza, "heartbeat", era nel documento di
-- specifica originale del progetto ma NON risulta usata da nessuna parte
-- nel codice attuale né in alcun workflow GitHub Actions: la includo come
-- commento, non come tabella reale, perché non so se esiste ancora o è
-- stata rimossa durante lo sviluppo.
-- ==========================================================================

create extension if not exists "uuid-ossp";

-- ---------------------------------------------------------------------
-- schede: UNA riga per utente (upsert via on_conflict=user_id), non una
-- riga per scheda. "stato" contiene {mu: <intero oggetto multi-profilo>,
-- ts: <timestamp numerico del salvataggio>} — "mu" è la stessa struttura
-- MU = {active, users:[{id,name,state}]} che vive in localStorage lato
-- client (vedi AGENTS.md § 5). Confermato da:
--   pullAndMerge(): GET .../schede?user_id=eq.<id>&select=stato
--   pushNow():      POST .../schede?on_conflict=user_id  body {user_id, stato, aggiornato}
-- ---------------------------------------------------------------------
create table if not exists public.schede (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  stato       jsonb not null default '{}'::jsonb,
  aggiornato  timestamptz not null default now()
);

alter table public.schede enable row level security;

create policy "schede: solo il proprio utente" on public.schede
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ---------------------------------------------------------------------
-- user_ai_keys: UNA riga per utente, SEPARATA da schede per design — le
-- chiavi AI non viaggiano mai dentro il blob "stato" della scheda, così
-- un export/backup della scheda non può mai portarsi dietro una chiave
-- API per sbaglio (vedi AGENTS.md § 8, "Sicurezza"). Confermato da:
--   pullAIKeys(): GET .../user_ai_keys?user_id=eq.<id>&select=*
--   pushAIKeys(): POST .../user_ai_keys?on_conflict=user_id
--                 body {user_id, chiavi, ai_provider, aggiornato}
-- ---------------------------------------------------------------------
create table if not exists public.user_ai_keys (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  chiavi      jsonb not null default '{}'::jsonb,   -- {"gemini": "AIza...", "groq": "gsk_...", ...}
  ai_provider text not null default 'auto',          -- 'auto' oppure l'id di un motore specifico
  aggiornato  timestamptz not null default now()
);

alter table public.user_ai_keys enable row level security;

create policy "user_ai_keys: solo il proprio utente" on public.user_ai_keys
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ---------------------------------------------------------------------
-- heartbeat: NON TROVATA nel codice attuale. Era nel documento di
-- specifica originale del progetto come tabella di keep-alive con un
-- workflow CRON dedicato, ma .github/workflows contiene solo deploy.yml,
-- nessun keepalive.yml, e nessuna chiamata a "heartbeat" esiste in
-- src/app.js. O non è mai stata costruita, o è stata rimossa. Se la
-- vedete nella vostra dashboard Supabase, lasciatela stare (non fa male
-- tenerla), ma non ricostruitela qui basandovi solo su questo file.
-- ---------------------------------------------------------------------
