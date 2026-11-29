# Scheda Full Body

App di allenamento A/B/C: tracciamento carichi, RIR, superserie, timer di
recupero (compresi esercizi a tempo come plank/hollow hold), misure
corporee, analisi e coach AI, sincronizzazione cloud, PWA installabile.

Offline-first: localStorage è il negozio primario, Supabase è uno specchio.
Per il contesto completo di progetto (decisioni di design, perché le cose
sono fatte così, bug noti) vedi **AGENTS.md** — leggilo per primo se devi
riprendere lo sviluppo senza conoscere la storia del progetto.

## Requisiti

- **Node.js 20+** (sviluppato e testato con Node 22)
- **npm** (incluso con Node)
- Nessun account o servizio è obbligatorio per avviare l'app in locale —
  funziona anche completamente offline, senza login. Due servizi esterni
  sono opzionali e si configurano **dentro l'app**, non in file di
  configurazione (vedi sotto "Servizi esterni").

## Avvio

```bash
npm install      # installa Vite (unica devDependency, zero dipendenze a runtime)
npm run dev      # sviluppo, su http://localhost:5173, ricarica istantanea
npm run build    # produzione, scrive in dist/
npm run preview  # prova dist/ localmente come lo servirebbe GitHub Pages
```

Non serve altro: zero variabili d'ambiente obbligatorie, zero build step
aggiuntivi, zero passi di provisioning per partire in locale.

## Servizi esterni (opzionali, si configurano dall'interfaccia)

**Nessuno di questi vive in un file `.env`.** È una scelta di design: l'app
è un bundle statico pubblico (GitHub Pages), quindi niente che finisca nel
sorgente può essere davvero segreto. Vedi `.env.example` per il dettaglio
di cosa c'è e cosa manca apposta.

1. **Supabase** (sync multi-dispositivo + login) — URL progetto e chiave
   `anon` sono hardcoded in `src/app.js` (costanti `SUPA_URL`/`SUPA_KEY`,
   cercale con grep): è corretto che siano in chiaro, la chiave anon è
   pubblica by design in Supabase, la sicurezza sta nelle policy RLS sul
   database, non nella segretezza della chiave. Schema delle tabelle e
   policy RLS ricostruiti (da documentazione, non da dump del progetto
   live) in `supabase/schema.sql`. Senza un account collegato l'app
   funziona comunque, solo su quel dispositivo.
2. **Un motore AI a scelta tra 11** (coach, chat, analisi sedute, import
   scheda da foto) — nessuna chiave è nel repo. Si incolla dall'utente
   dentro l'app, in Impostazioni → Intelligenza artificiale → Motori AI, e
   resta **solo in `localStorage`** su quel dispositivo (mai nel codice,
   mai nel JSON sincronizzato). Tutti gratuiti: Google Gemini, Groq, Qwen,
   Kimi, GLM, Mistral, OpenRouter, Cerebras, GitHub Models, NVIDIA NIM,
   SambaNova Cloud — dettagli e link per ottenere ogni chiave nel registro
   `AI_PROVIDERS` in `src/app.js`.

## Stack

Vanilla JS ES6+ su Vite 5.x. **Zero dipendenze a runtime**: il bundle
prodotto non carica librerie — solo Vite come devDependency, per dev
server e build. Nessun backend proprio: Supabase (REST via `fetch`
diretto, niente SDK) e i provider AI (fetch diretto dal browser) sono
servizi esterni gestiti, non codice in questo repo.

- **Dati**: localStorage + Supabase (REST via `fetch`, niente SDK)
- **AI**: 11 motori gratuiti con fallback automatico (vedi AGENTS.md § 7)
- **Audio**: Web Audio API
- **PWA**: manifest + service worker, installabile su iOS/Android
- **Hosting**: GitHub Pages, build automatica via GitHub Actions a ogni push su `main`

Procedura completa e note tecniche: **MIGRAZIONE.md**.
Analisi di sicurezza: **SECURITY.md**.
Contesto di progetto per riprendere lo sviluppo: **AGENTS.md**.
Stato del progetto, cosa è verificato e cosa no: **HANDOFF.md**.
