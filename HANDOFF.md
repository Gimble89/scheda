# HANDOFF — stato del progetto al momento dell'esportazione

Data export: 29 novembre 2026. Ultimo commit incluso: vedi `git log -1` nel
repo, branch `main`. Questo documento distingue sempre **verificato da me
in questa sessione** da **presente nel codice ma non testato da me**: dove
non specifico, assumete la seconda categoria.

## 1. Scopo dell'app

Tracker di allenamento palestra per un singolo atleta reale (full body
A/B/C, 3 giorni), con un layer AI opzionale (coach conversazionale, analisi
sedute, import scheda da foto). PWA offline-first: funziona interamente
senza account né internet; un account Supabase opzionale aggiunge sync
multi-dispositivo. Dettaglio completo di architettura e decisioni di
design: **AGENTS.md** (non lo ripeto qui).

## 2. Flussi principali (tutti presenti nel codice)

1. **Allenamento**: apri un giorno A/B/C → spunti le serie (carico, rip,
   RIR) → timer di recupero automatico → "Registra seduta" → finisce nello
   storico (tab Log, grafico tonnellaggio).
2. **Random**: genera una seduta improvvisata per distretto muscolare,
   allenabile sul posto, non tocca A/B/C.
3. **Coach**: scegli un personaggio (Funzionale/Sportivo/Forza/Elasticità)
   → conversazione guidata con un'AI → propone una scheda → la alleni DENTRO
   il tab Coach stesso (non sposta nulla altrove a meno che tu non scelga
   esplicitamente di sostituire la A/B/C principale).
4. **Sync cloud**: login opzionale → Supabase sincronizza scheda e storico
   (tabella `schede`) e, separatamente, le chiavi AI se l'utente lo sceglie
   (tabella `user_ai_keys`). Il locale vince sempre sui conflitti recenti.
5. **Backup manuale**: esporta/importa un JSON completo di tutti i profili
   (mai include le chiavi AI).

## 3. Funzionalità completate — verificate in questa sessione

Queste le ho testate io stesso con un browser headless (Playwright) in
sessioni precedenti di questo stesso progetto, non solo lette:

- Tab Random: mappa muscolare fronte/retro, sincronizzata coi chip testuali.
- Tab Coach: scelta personaggio → conversazione → estrazione proposta →
  validazione → la scheda vive nel tab e si allena (spunta serie, cambio
  giorno, registrazione seduta) → azioni di archiviazione/sostituzione/rimozione.
- Impostazioni riorganizzate in sezioni richiudibili, sezione "Prompt AI"
  (lettura/modifica/ripristino dei prompt fissi mandati ai motori).
- Fix del bottone flottante chat (`.fab`) che restava sempre visibile e
  copriva il tasto Invio nel tab Coach.
- Fix di 3 pulsanti nel tab Coach che ereditavano `width:100%` da classi
  condivise e si allargavano oltre l'intenzione.
- Registro con 11 provider AI gratuiti, fallback automatico solo su errori
  di quota, continuità di contesto anche cambiando motore a metà
  conversazione.
- Service worker + icone PWA (prima mancanti nonostante il manifest le
  referenziasse — l'app non era davvero installabile/offline).

## 4. Funzionalità presenti nel codice ma NON verificate da me — fatto da altri, fuori da questa sessione

**Punto importante**: tra l'ultima volta che ho lavorato su questo progetto
(versione interna 26.9) e ora, qualcuno ha caricato manualmente 3 volte
`src/app.js` su GitHub (commit "Add files via upload", 4 agosto 2026),
portando l'app alla versione **27.3**. Non so chi le ha fatte né con quale
strumento. Le ho lette con attenzione (non solo scorse) per scrivere questo
documento, e la qualità del codice è buona — stile coerente col resto del
file, commenti in italiano nello stesso tono, niente di palesemente rotto
— ma **non le ho eseguite in un browser**, quindi non posso garantire che
funzionino end-to-end come il resto che ho verificato io. Nello specifico:

- **Esercizi a tempo** (`isTempo`, `tempoSec`, `TEMPO_NOMI`, `TEMPO_DEFAULT`):
  riconosce automaticamente esercizi isometrici (plank, hollow hold, dead
  hang, farmer's walk, ecc. — anche per nome) e li tratta a secondi invece
  che a ripetizioni: il timer di recupero diventa un timer di "tenuta", le
  serie si misurano in `sec` invece di `rip`, e sono esclusi dal calcolo di
  sovraccarico progressivo (giustamente: un tempo di tenuta non è un 1RM).
  C'è anche un toggle manuale per forzare/escludere questa classificazione
  su un singolo esercizio. **Logica sensata e ben integrata nei punti che
  ho controllato** (rendering serie, contesto AI, toggle manuale), ma non
  l'ho mai vista girare in un'interfaccia reale.
- **Gestione saturazione localStorage** (`potaturaOrdinaria`,
  `potaturaEmergenza`, `avvisoStorage`, `LOG_LOCALE_MAX=400`): pota lo
  storico oltre 400 sedute ad ogni salvataggio, e in emergenza (quota
  localStorage esaurita) taglia a 200 sedute, tronca la chat e svuota le
  immagini custom più pesanti. Logica difensiva ragionevole, non testata
  sotto reale pressione di quota.
- **Limite dimensione immagini custom** (`IMG_MAX=150000`,
  `imgTroppoGrande`): scarta immagini incollate oltre 150KB di base64.
- **`cleanTxt` rinforzata**: ora toglie anche `<>` e caratteri di controllo
  in ingresso, oltre al troncamento — difesa in profondità aggiuntiva
  rispetto a `esc()` in uscita. Miglioramento legittimo, coerente con
  `validateDays()` che già conoscevo.
- **`refsIniziali()`/`BASE_REFS`/`LIV_FATTORE`**: aggiunge una stima dei
  riferimenti di forza iniziali proporzionale al peso corporeo e al livello
  dichiarato, invece di soli numeri fissi tarati su un solo utente.
  **Verificato con grep**: non sostituisce `FALLBACK_REFS`, la affianca —
  `FALLBACK_REFS` resta l'ultimissimo ripiego quando né i dati reali
  dell'utente né la stima di `refsIniziali()` sono disponibili (vedi la
  catena `m!=null?...:(fb[r]||stima[r]||FALLBACK_REFS[r])` intorno alla
  riga 470 di `src/app.js`). Nessun conflitto: è un livello di fallback in
  più, non un rimpiazzo parziale. Non l'ho comunque vista girare in
  un'interfaccia reale con un profilo nuovo.
- **`refreshSessionOnce(rt)`**: dedup del refresh del token Supabase quando
  scade a metà di un salvataggio (vedi `pushNow()`, gestisce 401 con un
  singolo retry). Non ho un account Supabase di test in questa sessione
  per verificarlo con un token realmente scaduto.
- Altre funzioni minori non ancora collegate a un flusso che ho ispezionato
  riga per riga: `analyzeExercise`, `rirMedio`, `posLabel`, `targetIndex`,
  `findInDay`, `parsePatch` (firma cambiata, ora accetta un `defDay`).

**Prossimo passo concordato**: nessuno concordato esplicitamente con
l'utente finora — questo è il primo documento che segnala la discrepanza.
Il suggerimento mio, se qualcuno riprende da qui: aprire l'app in locale
(`npm run dev`), testare un ciclo completo con un esercizio a tempo (es.
aggiungere "Plank" e verificare che si comporti a secondi) e un salvataggio
con oltre 400 sedute finte nello storico, prima di fidarsi ciecamente di
queste parti in produzione.

## 5. Problemi noti

- **`package.json` ha ancora `"version": "26.9.0"`** mentre
  `APP_VERSION` dentro `src/app.js` è `"27.3"` — le due versioni sono
  disallineate da quando sono arrivate le modifiche manuali. Andrebbero
  risincronizzate (il progetto ha la convenzione di tenerle allineate, vedi
  AGENTS.md § 4).
- I 3 provider AI aggiunti in una sessione precedente (GitHub Models,
  NVIDIA NIM, SambaNova Cloud) **non sono mai stati verificati per supporto
  CORS da chiamata diretta del browser** — vedi AGENTS.md § 7.3 per il
  dettaglio di perché (ambiente di sviluppo che bloccava la rete in modo
  uniforme, test inconcludente). Se uno dei tre fallisce sempre con un
  errore di rete generico (non 401/chiave invalida) dal pulsante "Prova"
  nelle impostazioni, è il sintomo, e va tolto dal registro.
- La tabella Supabase `heartbeat`, menzionata nella specifica originale del
  progetto, non risulta da nessuna parte nel codice attuale né in alcun
  workflow — vedi `supabase/schema.sql` per il dettaglio. Non è chiaro se
  sia mai stata creata nel progetto Supabase reale.
- `supabase/schema.sql` in questo pacchetto è **ricostruito leggendo le
  chiamate REST nel codice**, non un dump del progetto Supabase live — non
  ho accesso a quel progetto da qui. Va verificato contro la dashboard
  Supabase reale prima di applicarlo altrove.

## 6. Cosa NON è incluso in questo pacchetto, e perché

- **Nessuna chiave API, token, password o `.env` reale** — per design, non
  ce ne sono nel repo (vedi `.env.example`). Le uniche "credenziali" nel
  sorgente sono l'URL Supabase e la chiave `anon`, pubbliche by design
  (vedi README e AGENTS.md § 9).
- **Nessun dato personale dell'utente finale** (schede, storico, misure
  corporee reali) — vive solo nel `localStorage`/account Supabase
  dell'utente, mai nel repo.
- **Nessun dato di esempio SQL separato**: la "scheda di partenza" fittizia
  che un nuovo account vede al primo avvio è già nel repo come codice,
  in `src/data/default-plan.js` (funzione `D`/`mk`) — non ho creato un
  seed SQL duplicato perché l'app si auto-popola lato client, non legge
  dati demo dal database.
- `node_modules/` e `dist/` — rigenerabili con `npm install` / `npm run
  build`, inclusi solo i sorgenti.

## 7. File aggiunti per questo export (oltre al codice preesistente)

- `README.md` — aggiornato con requisiti, comandi esatti, servizi esterni.
- `.env.example` — spiega perché è vuoto di proposito.
- `supabase/schema.sql` — schema ricostruito, vedi § 5 per i limiti.
- `HANDOFF.md` — questo file.
- `AGENTS.md` — esisteva già (creato in una sessione precedente per lo
  stesso scopo di trasferimento di contesto), non l'ho duplicato: usatelo
  insieme a questo per il quadro completo. Nota: descrive lo stato fino
  alla v26.9, quindi la sezione 4 di questo HANDOFF integra quello che è
  cambiato dopo.
