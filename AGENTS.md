# Scheda Full Body — guida completa al progetto

Questo documento esiste per permettere a **un altro assistente AI** (ChatGPT, o chiunque altro)
di riprendere questo progetto senza aver visto la conversazione in cui è stato costruito.
Contiene non solo "cosa fa" il codice, ma **perché** è fatto così — le decisioni di design
che altrimenti esisterebbero solo nella cronologia di chat e andrebbero perse.

Se stai leggendo questo come assistente AI: leggi prima questo file per intero, poi
`README.md`, `MIGRAZIONE.md` e `SECURITY.md` nella root per i dettagli tecnici e di
sicurezza che già esistevano prima di questa guida (non li ripeto qui dove si sovrappongono).

---

## 1. Cos'è questo progetto

App di allenamento palestra A/B/C (full body, 3 giorni), per un singolo utente reale
(un atleta sui 77kg, 1-3 anni di esperienza, obiettivo ricomposizione corporea) ma costruita
per reggere più profili. **PWA** installabile su iPhone/Android, **offline-first**
(localStorage è la fonte di verità, il cloud è uno specchio), con un **layer AI** opzionale
per analisi, chat e generazione di schede.

Non è un progetto commerciale o multi-tenant in senso stretto: non c'è pagamento, non c'è
marketplace di esercizi, non c'è chat fra utenti diversi. È pensato per essere gestito da
una persona sola (il proprietario del repo) con l'aiuto di un assistente AI.

## 2. Stack tecnico (immutabile, è una scelta di design esplicita)

```
Frontend:  Vanilla JS ES6+, ZERO dipendenze runtime (solo Vite come dev-dependency)
Build:     Vite 5.x — npm run dev / npm run build / npm run preview
Hosting:   GitHub Pages, deploy automatico via GitHub Actions a ogni push su main
Backend:   Supabase (Postgres + REST, via fetch diretto — niente SDK Supabase)
Auth:      Supabase Auth email/password
AI:        11 provider con fallback automatico, chiamati via fetch diretto dal browser
PWA:       manifest.json + service worker (cache-first per l'app shell)
```

**Non proporre di aggiungere framework, npm package runtime, o un backend proprio.**
È una scelta deliberata del proprietario, ribadita più volte: l'app deve restare un bundle
statico leggero, senza supply-chain da gestire. `package.json` ha solo Vite come
devDependency; se vedi `"dependencies": {}` è voluto, non dimenticato.

## 3. Struttura del repo

```
scheda/
├── .github/workflows/deploy.yml   — build + pubblica su GitHub Pages a ogni push su main
├── index.html                     — CSP, manifest link, icone, punto di montaggio #main
├── package.json                   — solo vite come devDependency
├── vite.config.js                 — base:"./" (serve sotto /nome-repo/ su GH Pages)
├── public/
│   ├── manifest.json              — metadata PWA
│   ├── sw.js                      — service worker (copiato as-is in dist/, non processato da Vite)
│   └── icons/                     — favicon-32/192/512, apple-touch-icon (generate a mano, non foto reali)
├── src/
│   ├── main.js                    — entry point: importa style + app.js, registra il service worker (solo prod)
│   ├── app.js                     — ~6500 righe, TUTTA la logica applicativa (vedi sezione 5)
│   ├── data/
│   │   ├── figures.js             — RAW + fig(): icone SVG a linee per ogni schema motorio (squat, hpress, ecc.)
│   │   ├── cues.js                — coaching cue testuali per movimento
│   │   ├── library.js             — LIB, LIBN, GRPS: libreria esercizi con coefficienti di carico
│   │   └── default-plan.js        — mk, D: la scheda A/B/C di partenza
│   └── styles/                    — index.css importa base/layout/exercise/components/modal
├── README.md, MIGRAZIONE.md, SECURITY.md  — documentazione preesistente, vedi sopra
```

`src/app.js` è deliberatamente un unico file enorme, non diviso in moduli. Non proporre
di spezzarlo "per pulizia" senza che sia esplicitamente richiesto: è una scelta nota del
proprietario (si legge nei commenti in testa al file), non un difetto da correggere.

## 4. Convenzione di versione

```js
const APP_VERSION="26.9";   // in cima a src/app.js — cambia ad OGNI rilascio utente-visibile
const SCHEMA_VERSION=2;     // cambia SOLO quando cambia la FORMA dei dati salvati (raro)
```

`package.json` tiene una versione in stile semver che segue APP_VERSION (es. "26.9.0").
Ad ogni modifica visibile all'utente: bump di entrambi i numeri, mai saltare. L'app mostra
un toast "Aggiornata alla versione X" al primo avvio dopo un bump, confrontando
`localStorage.app_ver`.

## 5. Architettura dati — l'oggetto `S`

`S` è lo stato dell'utente attivo, tenuto in memoria e salvato in `localStorage.scheda_mu`
(chiave che contiene TUTTI i profili, `MU = {active, users:[{id, name, state}]}`). Forma
completa di `S` (ogni campo ha un default garantito da `normState()`, che va sempre
attraversata quando si crea o importa uno stato):

```js
S = {
  profile: { nome, cognome, peso, level, refs, goal },   // null finche' l'onboarding non e' completo
  days: [ {id:"A", focus, warm:[[nome,dettaglio],...], ex:[ {
            n, ic,              // nome, schema motorio (squat/hinge/hpress/vpress/hpull/vpull/curl/tri/lat/calf/core/lunge/legpress/face)
            img, w, inc, rest, r,
            sets:[{w,r,done,rir}],
            note, tag, ss,      // ss = indice superserie (0=no, 1/2/3=coppia/gruppo N)
            orig                // esercizio originale se sostituito con alternativa
          } ] }, ... ],          // 3 giorni fissi, A/B/C, MAI generati a caso ad ogni sessione
  log: [ {d, iso, date, ex:[{n,sets:"stringa formattata"}], vol, min} ],   // storico sedute, append-only
  body: [ {date, weight, bf, notes} ],
  cfg: { gap, target, notif },
  rnd: null | { focus, warm, ex, cfg },      // scheda "al volo" del tab RANDOM (vedi 6.2)
  chat: [ {r:"u"|"a", t, p} ],               // chat generale "Chiedi al preparatore" (vedi 6.6)
  coach: { mode, msgs:[{r,t,p}], plan, days, cur },   // stato del tab COACH (vedi 6.3 — IMPORTANTE, letto spesso male)
  saved: [ ...vedi 6.4... ],
  customLib: [...],
  promptOv: { "<id prompt>": "testo personalizzato" }   // override prompt AI (vedi 7.5)
}
```

`normState(st)` (in cima ad app.js) garantisce tutti questi campi con default sensati ed è
**l'unico punto che deve aggiungere nuovi campi di stato** quando se ne introduce uno:
se aggiungi un campo a `S` senza passare da lì, un utente che aggiorna da una versione
precedente lo trova `undefined` e l'app può rompersi. Pattern da seguire (già usato per
`coach` e `promptOv`):
```js
if(!st.nuovoCampo)st.nuovoCampo=valoreDiDefault;
```

`normState` ha anche un ramo di **ripristino d'emergenza**: se tutti i giorni risultano senza
esercizi (bug o corruzione), ricostruisce `S.days` dal default `D` MA preserva esplicitamente
una lista di campi (`log, body, cfg, profile, rnd, saved, chat, coach, promptOv, customLib`).
**Se aggiungi un nuovo campo di primo livello a S, aggiungilo anche a quella lista `keep`**,
altrimenti il ripristino d'emergenza lo cancella silenziosamente (bug reale che ho corretto
in v26.9: mancavano `chat`, `coach`, `promptOv`, `customLib`).

## 6. Le funzionalità, tab per tab

La navigazione (`buildNav()`) mostra: i giorni A/B/C, poi RANDOM, COACH, CORPO, LOG, e
un'icona ingranaggio per SET (impostazioni). `view` (variabile globale, persistita in
`localStorage.scheda_view`) decide cosa renderizzare; `render()` è il dispatcher centrale.

Ogni tab ha un colore di accento proprio, impostato via CSS su `body[data-day="X"]`
(variano `--acc`/`--accSoft`/`--accLine` in `base.css`): A=arancio, B=azzurro, C=viola,
RANDOM=rosa, COACH=verde acqua (#2DD4BF), CORPO=verde, LOG=giallo, SET=grigio.

### 6.1 Giorni A/B/C

La scheda fissa. Ogni esercizio ha carico corrente, incremento suggerito, serie con
peso/rip/RIR/spunta. Timer di recupero automatico alla spunta di una serie. Le superserie
(`ss` uguale e consecutivo) si eseguono senza pausa tra loro e si disegnano raggruppate
(`ssCard`). "Registra seduta" chiude l'allenamento e lo archivia in `S.log`.

### 6.2 RANDOM — scheda al volo

Generatore di una singola seduta improvvisata (non tocca mai A/B/C). L'utente sceglie:
distretti muscolari, esercizi per distretto, tempo disponibile, attrezzatura (palestra o
solo elastici). `buildProgram()` pesca dalla libreria rispettando pattern prioritari
(multiarticolari prima). Il risultato va in `S.rnd` ed è allenabile sul posto con lo stesso
motore di card dei giorni fissi.

**Mappa muscolare** (aggiunta in v26.3-26.4): al posto/sopra ai chip testuali dei distretti
c'è una silhouette **fronte+retro** disegnata a mano in SVG inline (funzione
`muscleMapSVG()`), non un'illustrazione anatomica vera — è deliberatamente schematica,
nello stesso stile a linee delle icone esercizio di `figures.js`. 6 zone cliccabili
(gambe, petto, schiena, spalle, braccia, core) condividono `data-d` con i chip sottostanti:
un click su una qualunque delle due rappresentazioni aggiorna entrambe. Le classi CSS
`.gdist.on` (selezionato), `.gdist.fresco`/`.gdist.quasi` (allenato di recente, dati da
`grpState()`) sono condivise tra chip e figura. **Attenzione**: un chip selezionato E
"fresco" ha sfondo pieno colore accento — il testo deve restare scuro leggibile (bug
corretto in v26.8: era testo rosso su sfondo rosa pieno, illeggibile; ora lo stato "fresco"
è un anello/bordo colorato, non il colore del testo).

### 6.3 COACH — l'allenatore AI a personaggio (la feature più complessa, leggi con attenzione)

**Cosa fa**: l'utente sceglie uno tra 4 "tagli" di allenamento (Funzionale, Sportivo, Forza,
Elasticità — array `COACH_MODES`, ognuno con un prompt di personaggio dedicato). Parte una
conversazione guidata, **una domanda alla volta** (non un questionario), in cui l'AI gioca
il personaggio scelto: fa domande mirate (obiettivo, giorni disponibili, tempo, attrezzatura,
limitazioni), è istruita a essere sincera anche se scomodo, e quando ha abbastanza
informazioni propone una scheda completa.

**Il contratto JSON**: quando è pronta a proporre, l'AI chiude il messaggio con un blocco
delimitato testualmente (non è una "function call" nativa, è puro pattern-matching su
testo, perché deve funzionare identico su 11 provider diversi con contratti diversi):
````
```SCHEDA_COACH
{"days":[{"id":"A","focus":"...","ex":[{"n":"...","ic":"squat","w":0,"inc":2.5,"rest":90,"r":"8-10","sets":3,"note":""}]}]}
```
````
`extractCoachPlan(raw)` estrae questo blocco via regex; il resto del testo è il messaggio
mostrato in chat. Il JSON estratto **non è mai fidato ciecamente**: passa SEMPRE da
`validateDays()` (la stessa funzione usata per l'import da foto/backup — limiti MAX_DAYS=12,
MAX_EX=40, MAX_SETS=20, MAX_TXT=120, e normalizza ogni campo) prima di essere mostrato
in anteprima o salvato. Se non valida, si scarta con un messaggio in chat, mai un crash.

**Dove vive la scheda accettata — punto importante, cambiato più volte nella conversazione
che ha costruito questa feature, quindi leggi bene la versione finale**:

- `S.coach.plan` = proposta IN SOSPESO, non ancora accettata. Mostrata con 3 bottoni:
  **"Allenala qui nel Coach"** (consigliata, vedi sotto), **"Sostituisci la mia A/B/C"**
  (sovrascrive `S.days`, con conferma e archiviazione automatica di quella attuale se non
  vuota — stessa logica di `useCycle()`), **"Scarta"**.
- `S.coach.days` = la scheda del coach **accettata e vivente dentro il tab Coach stesso**
  (scelta esplicita dell'utente: "non voglio che sparisca in Impostazioni, voglio allenarla
  qui"). `renderCoach()` → `drawCoachScheda()` la disegna SOPRA la chat con chip per
  cambiare giorno (`S.coach.cur` = indice del giorno corrente), riscaldamento, e la stessa
  identica `drawExList()`/`exCard()` usata per i giorni A/B/C — carichi, serie, RIR, timer,
  note, tutto funzionante. Un id sintetico `"K"+giorno` (es. "KA") tiene suggerimenti di
  carico e verdetti AI separati dalla scheda A/B/C principale, per non inquinarsi a vicenda.
  "Registra questa seduta" scrive in `S.log` con `d:"K"` (colore proprio, #2DD4BF, nel
  grafico volumi del tab LOG — vedi `col={A,B,C,R,K}` in `volChart()`).
- Sotto la scheda vivente ci sono 3 azioni: **Sostituisci la mia A/B/C** (promuove
  `S.coach.days` a `S.days` e svuota `S.coach.days` per non avere doppioni),
  **Archivia** (copia — non sposta — in `S.saved` come ciclo), **Rimuovi dal Coach**
  (conferma, poi `S.coach.days=null`; le sedute già registrate restano nello storico).
- La **chat resta sempre sotto la scheda**, e non si chiude mai dopo l'accettazione: è
  pensata per restare una "relazione" continuativa. Il contesto che il coach riceve ad
  ogni turno (`coachCtx()`) include: profilo, obiettivo, riferimenti di forza, la scheda
  del coach se esiste CON l'avanzamento delle serie di oggi, le ultime sedute fatte con
  marcatore "K", e un riassunto di **aderenza reale** (`coachProgressSummary()`: sedute e
  tonnellaggio negli ultimi 7/30 giorni, confronto con la settimana precedente, dagli
  stessi dati di `S.log` che alimentano il grafico del tab LOG). Questo per una ragione
  esplicita discussa col proprietario: il coach deve "commentare quello che è successo
  davvero", non ripartire da zero ogni volta che riapri la chat.

**Perché l'offline funziona comunque**: la CONVERSAZIONE richiede internet (chiama l'AI),
ma una volta che `S.coach.days` esiste è un oggetto locale come qualsiasi altro —
allenabile, registrabile, offline al 100%. L'internet serve solo per la fase di
progettazione, una tantum.

**Prompt del coach modificabili dall'utente**: i 4 personaggi e le regole di comportamento
sono in `COACH_MODES` / `COACH_REGOLE_DFLT` ma **l'utente può sovrascriverli** da
Impostazioni → Intelligenza artificiale → Prompt AI (vedi 7.5). `buildCoachPrompt()` legge
sempre tramite `pv(id)` (prompt value, con fallback al default), mai le costanti
direttamente — se tocchi il testo dei personaggi, aggiorna la costante E verifica che
`pv()` la trovi ancora (gli id in `PROMPT_DEFS` devono restare `coach_funzionale`,
`coach_sportivo`, `coach_forza`, `coach_elasticita`, `coach_regole`).

### 6.4 CORPO — misure

Peso corporeo, BIA (grassa/magra se disponibile), note. Grafico andamento nel tempo.

### 6.5 LOG — storico

Grafico tonnellaggio per seduta (`volChart()`, barre colorate per origine: A/B/C/Random/Coach),
elenco sedute con dettaglio serie. Nessuna cancellazione automatica: è append-only salvo
"Svuota lo storico" esplicito in Impostazioni.

### 6.6 Chat generale "Chiedi al preparatore" (FAB 💬)

Distinta dal Coach: è la chat rapida **durante l'allenamento**, accessibile da un pulsante
flottante (FAB) che appare SOLO sui giorni A/B/C (non su Random/Coach/Corpo/Log/Set — ha
senso solo mentre stai eseguendo una seduta fissa, e nel tab Coach sarebbe ridondante dato
che lì c'è già una chat dedicata). **Bug storico corretto in v26.4**: la regola CSS base di
`.fab` aveva `display:flex` fisso, che rendeva inerte tutta la logica JS di show/hide
(`agg()`, basata su `dentro && giu && !timer`) — il bottone restava sempre visibile
ovunque e nel tab Coach copriva il pulsante Invia della chat. Fix: tolto `display:flex`
dalla regola base, lasciato solo su `.fab.on`. **Se in futuro il FAB sembra "sempre
visibile" o "mai visibile", controlla prima questa regola CSS, è un pattern di bug che
si è già ripetuto.**

Il contesto (`ctxForAI`/`ctxPosition`/`ctxCompact`) include scheda, storico, posizione
nella seduta corrente — il contesto COMPLETO viaggia solo al primo messaggio della
conversazione, i turni successivi ricevono solo un riassunto compatto (risparmio di
token/costo, dato che il modello ha già tutto nella cronologia della conversazione).

### 6.7 Impostazioni (SET)

Riorganizzate in v26.8 da un "muro" di ~30 voci a: card Account cloud (sempre visibile) +
**5 sezioni richiudibili** (`<details class="sett">`): Scheda, Intelligenza artificiale,
Profilo e allenamento, Backup, Altro. Stesse funzioni di prima, nessuna rimossa — solo
raggruppate e chiuse di default. Se aggiungi una nuova voce di impostazioni, mettila nella
sezione tematica giusta, non crearne una nuova a meno che non sia davvero un'area diversa.

## 7. Il registro AI — `AI_PROVIDERS` (centrale in `app.js`, cercalo con questo nome)

**11 provider, TUTTI gratuiti** (i provider a pagamento — DeepSeek, Together AI, xAI Grok,
OpenAI, Anthropic Claude — sono stati rimossi esplicitamente in v26.8 su richiesta del
proprietario: "rimuovi tutte le AI a pagamento"). Non riproporre di aggiungerne uno a
pagamento senza che sia il proprietario a chiederlo esplicitamente.

Elenco attuale, con `tipo` (determina quale funzione di chiamata usa):

| id | nome | tipo | note |
|---|---|---|---|
| gemini | Google Gemini | gemini (proprio, non OpenAI-style) | L'UNICA che legge foto (vision), usata per import scheda da foto |
| groq | Groq | openai | velocissima |
| qwen | Qwen — Alibaba | openai | |
| moonshot | Kimi — Moonshot | openai | |
| zhipu | GLM — Zhipu | openai | modello Flash gratuito |
| mistral | Mistral | openai | |
| openrouter | OpenRouter | openai | un login, tanti modelli |
| cerebras | Cerebras | openai | velocissima |
| github | GitHub Models | openai | chiave = token GitHub, NON ancora verificata per CORS (vedi 7.3) |
| nvidia | NVIDIA NIM | openai | NON ancora verificata per CORS (vedi 7.3) |
| sambanova | SambaNova Cloud | openai | NON ancora verificata per CORS (vedi 7.3) |

### 7.1 Come funziona il fallback — `askAI(prompt)`

Punto unico di ingresso testuale per OGNI funzionalità AI dell'app (chat, coach, analisi,
import). Se l'utente ha fissato un motore preferito (`store.get("ai_provider")`, non
"auto"), usa SOLO quello — se fallisce, fallisce e basta, niente fallback silenzioso.
Se è "auto" (default), prova i motori configurati (quelli con una chiave salvata) **nel
loro ordine nel registro**, e passa al successivo **SOLO se l'errore è di quota/limite**
(`isLimitError()`: regex su "limite|quota|429|rate|exhaust|insufficient"). Qualsiasi altro
errore (chiave invalida, rete, ecc.) si mostra subito, non si nasconde dietro un ripiego.
`LAST_AI` (variabile globale) tiene il nome di chi ha risposto per ultimo, mostrato come
piccola etichetta sotto ogni risposta in chat.

**Continuità conversazionale attraverso un cambio di motore**: ogni turno (chat generale E
coach) ricostruisce il prompt COMPLETO da zero — personaggio/ruolo, contesto, intera
cronologia recente — e lo manda a qualunque motore risponda quel turno. Non c'è una
"sessione" legata a un motore specifico: è testo semplice ogni volta, quindi anche se il
motore cambia a metà conversazione (perché il primo ha esaurito la quota), il nuovo riceve
comunque tutto il necessario per continuare da dove si era interrotto. L'unico effetto
visibile è l'etichetta del motore che cambia sotto i messaggi.

### 7.2 Le due funzioni di chiamata

```js
callOpenAIStyle(p,key,prompt)   // POST a p.url, Authorization: Bearer <key>, body {model:p.model, messages:[{role:"user",content:prompt}]}
                                 // legge risposta da j.choices[0].message.content — usata da TUTTI i provider tipo:"openai"
askGeminiRaw(promptText)        // formato nativo Gemini (contents/parts), usa x-goog-api-key come header (MAI in query string)
```
`callProvider(p,prompt)` sceglie quale delle due chiamare in base a `p.tipo`. Non esiste
più `callAnthropic` (rimossa in v26.8 insieme al provider Anthropic).

### 7.3 ATTENZIONE — CORS non verificato per 3 provider

GitHub Models, NVIDIA NIM e SambaNova Cloud sono stati aggiunti (v26.7) **senza poter
verificare se accettano chiamate dirette da browser (CORS)**, perché l'ambiente di sviluppo
sandbox in cui sono stati aggiunti blocca a livello di rete tutti i domini AI indistintamente
(anche Groq, che funziona di sicuro in produzione) — quindi ogni test dava lo stesso errore
di rete generico sia per i provider funzionanti che per quelli nuovi, test inutile.
**Se un utente riporta che uno di questi tre fallisce sempre con un errore di rete generico
(non un 401/chiave-non-valida) dal pulsante "Prova" nelle impostazioni AI, è il sintomo di
un blocco CORS lato server — va tolto dal registro**, non ha senso insistere: Anthropic (ora
rimossa) richiedeva un header speciale (`anthropic-dangerous-direct-browser-access: true`)
proprio per questo motivo, quindi il rischio non è ipotetico.

### 7.4 CSP — `connect-src` in `index.html`

Ogni dominio di provider deve comparire ESATTAMENTE lì, altrimenti il browser blocca la
richiesta silenziosamente (CSP, non errore di rete visibile come tale). Lista attuale
(novembre 2026): `gnksbatouzwdneixvpmn.supabase.co`, `generativelanguage.googleapis.com`,
`api.groq.com`, `api.mistral.ai`, `dashscope-intl.aliyuncs.com`, `api.moonshot.cn`,
`open.bigmodel.cn`, `openrouter.ai`, `api.cerebras.ai`, `models.github.ai`,
`integrate.api.nvidia.com`, `api.sambanova.ai`. Aggiungere/togliere un provider = aggiornare
anche questa riga in `index.html`, SEMPRE in coppia con la voce nel registro.

### 7.5 Prompt modificabili dall'utente — `PROMPT_DEFS` / `S.promptOv` / `pv(id)`

Aggiunta in v26.8 su richiesta esplicita ("voglio poter leggere e modificare i prompt che
vengono mandati automaticamente"). Le parti FISSE dei prompt (non i dati dinamici come
scheda/storico, quelli non sono mai modificabili perché sono dati, non istruzioni) sono
elencate in `PROMPT_DEFS` con un id, un'etichetta e una funzione che ritorna il default.
`pv(id)` ritorna l'override se presente in `S.promptOv[id]` (non vuoto), altrimenti il
default. **Ogni punto del codice che costruisce un prompt deve leggere tramite `pv(id)`,
mai la costante direttamente** (altrimenti l'override dell'utente viene ignorato in
silenzio). Gli id esistenti: `coach_funzionale`, `coach_sportivo`, `coach_forza`,
`coach_elasticita`, `coach_regole`, `chat_regole`, `analisi_ruolo`. L'interfaccia è in
Impostazioni → Intelligenza artificiale → Prompt AI (`promptsAsk()`), con un tasto
"Originale" per tornare al default per singolo prompt.

## 8. Sicurezza (vedi anche SECURITY.md per l'audit storico pre-Vite)

- **`esc(s)`**: escape XSS completo (`&`, `<`, `>`, `"`, `'`, in quest'ordine — `&` va per
  primo). Usare SEMPRE prima di interpolare stringhe non fidate in `innerHTML`. Non esiste
  eccezione: nome esercizio, note, risposte AI, tutto passa da `esc()`.
- **`safeImg(src)`**: limita gli `img.src` a `data:image/{png,jpg,jpeg,gif,webp};base64,`
  o `https://` — mai `http://` in chiaro.
- **Chiavi AI**: vivono SOLO in `localStorage` come `aikey_<id>`, **mai** dentro `S` (quindi
  mai nel JSON che si sincronizza su Supabase né nei backup esportati). Sincronizzate verso
  l'account cloud tramite una tabella Supabase dedicata e separata, `user_ai_keys`
  (`pushAIKeys()`/`pullAIKeys()`), protetta da RLS per `user_id`. Il salvataggio di una
  chiave (bottone "Salva" in Impostazioni AI) **aspetta la conferma del cloud** prima di
  dire "salvato sul tuo account" (fix v26.8 — prima diceva "salvato" anche se la richiesta
  di sync falliva in background, causa nota di chiavi che "sparivano" cambiando dispositivo).
- **`validateDays(days)`**: filtro di sicurezza per OGNI scheda che arriva da fuori (import
  foto/testo, backup, proposta del coach) — limiti `MAX_DAYS=12, MAX_EX=40, MAX_SETS=20,
  MAX_TXT=120`, tronca testi, forza `img:""` (mai fidarsi di un URL esterno), clampa numeri.
  **Va chiamata ogni volta che si introduce un nuovo punto di ingresso di dati esterni** —
  un bug trovato e corretto in questa conversazione era proprio un punto di import che non
  ci passava.
- **CSP**: vedi 7.4. `script-src 'self'` (bundle esterno, niente inline), `style-src`
  tiene `'unsafe-inline'` perché molti template scrivono `style="..."` inline (toglierlo
  richiederebbe rimuoverli tutti prima, non ancora fatto).

## 9. Supabase — tabelle

```sql
schede          (user_id, data jsonb, sincronizzato)   -- l'intero oggetto S, RLS per user_id
user_ai_keys    (user_id, chiavi jsonb, ai_provider, aggiornato)  -- RLS per user_id, SEPARATA da schede
heartbeat       (user_id, ts)                           -- keep-alive, vedi .github/workflows
```
URL progetto e chiave `anon` sono **in chiaro nel sorgente by design** (è come funziona
Supabase: la sicurezza sta nelle RLS policy lato database, non nella segretezza della
chiave anon). Non è un bug se le vedi hardcoded.

## 10. Deploy e PWA

- Push su `main` → `.github/workflows/deploy.yml` builda con `npm ci && npm run build` e
  pubblica `dist/` su GitHub Pages. Nessun passaggio manuale.
- `public/sw.js`: service worker minimo, cache-first per l'app shell (HTML/JS/CSS/icone),
  **esclude sempre** le chiamate verso Supabase e i provider AI (mai cache di dati o
  risposte AI). Registrato da `main.js` solo in produzione (`import.meta.env.PROD`), mai
  in dev (romperebbe l'hot-reload di Vite).
- Icone generate a mano con un piccolo script Node (zlib + PNG raw), non sono foto reali —
  se servono icone migliori, è lavoro grafico separato, non rigenerarle automaticamente
  senza che qualcuno le guardi.

## 11. Cose da NON fare senza che il proprietario lo chieda esplicitamente

- Aggiungere un framework o una dipendenza runtime.
- Aggiungere un provider AI a pagamento.
- Dividere `app.js` in moduli "per pulizia".
- Toccare la lista `keep` del ripristino d'emergenza in `normState()` senza verificare che
  copra tutti i campi di primo livello di `S`.
- Bypassare `validateDays()` per un nuovo punto di import dati esterni.
- Costruire un prompt AI leggendo una costante direttamente invece che tramite `pv(id)`.
- Cambiare `SCHEMA_VERSION` per un campo opzionale con default — quello è compito di
  `normState()`, non della migrazione versionata.

## 12. Changelog delle versioni rilevanti (v26.1 → v26.9, tutte fatte in questa conversazione)

- **26.1**: registro AI iniziale, consulto multi-motore.
- **26.2**: service worker + icone PWA mancanti (l'app non era davvero installabile/offline
  nonostante manifest.json le referenziasse), validazione limiti sull'import backup completo.
- **26.3**: mappa muscolare nel tab Random (prima versione, solo fronte), nuovo tab Coach.
- **26.4**: mappa muscolare fronte+retro, fix del bug `.fab` sempre visibile.
- **26.5**: fix pulsanti troppo larghi nel tab Coach (ereditavano `width:100%` da
  `.genbtn`/`.revert`, pensate per bottoni a piena pagina altrove — pattern di bug da
  controllare ogni volta che si riusa una di quelle classi dentro un flex-row).
- **26.6**: attivazione diretta della scheda del coach (poi superata dalla 26.9), aderenza
  reale nel contesto del coach.
- **26.7**: 3 nuovi provider AI (vedi 7.3 per il caveat CORS).
- **26.8**: rimossi i provider a pagamento, scheda del coach con anteprima leggibile,
  impostazioni riorganizzate in sezioni richiudibili, sezione Prompt AI.
- **26.9**: la scheda del coach vive e si allena DENTRO il tab Coach (non più "attiva subito
  la A/B/C" come proposta unica — l'utente ha chiesto esplicitamente che restasse lì).

---

*Documento scritto per il trasferimento di contesto verso un altro assistente AI. Se lo
stai aggiornando tu, assistente futuro: aggiungi qui ogni decisione di design che non è
ovvia dal solo codice, non solo "cosa fa" ma "perché è così" — è l'unico motivo per cui
questo file esiste invece di bastare leggere `app.js`.*
