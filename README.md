# Quizly

Quizly is een Nederlandstalige live-quizwebsite met een host-dashboard, een apart tv-scherm en een spelersscherm voor telefoons.

## Functies in deze versie
- Kahoot-geïnspireerde quizmaker met links een aanklikbare vragenlijst en knoppen om direct nieuwe vraagtypen toe te voegen.\n- Per vraag een apart bewerkingsscherm met meerkeuze, meerdere juiste antwoorden, waar/niet waar, getallenlijn, getal invoeren en open vraag.\n- Privénotities per vraag voor de host. Deze notities worden niet opgenomen in de quizdata die naar spelers wordt verstuurd; de host ziet de notitie bij de huidige en volgende vraag. Notities blijven lokaal bij de hostbrowser opgeslagen.
- Instelbare vraagduur en punten per vraag.
- Snelheidsscore: een goed antwoord levert meer punten op als het sneller wordt ingestuurd.
- Quizbibliotheek wordt lokaal in de browser bewaard.
- Host-dashboard met spelcode, live spelerslijst, spelersnamen en scores bewerken, antwoorden tellen, antwoorden onthullen, volgende vraag starten en preview van volgende vraag + antwoord.
- Apart tv-scherm via `?screen=tv&code=123456`.
- Spelerscherm via `?screen=play&code=123456`.
- Supabase Realtime synchronisatie voor games, spelers en antwoorden.

## Lokaal starten
```bash
npm install
cp .env.example .env
npm run dev
```
Vul in `.env` je eigen Supabase project URL en anon key in:
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`

Voer daarna `supabase/database.sql` uit in de SQL Editor van je Supabase-project.

## Belangrijk: backend-configuratie en beveiliging
De frontend en database-integratie zijn voorbereid, maar deze repository bevat geen Supabase-projectsleutels. De multiplayer werkt dus pas nadat je je eigen Supabase-project koppelt en het SQL-bestand uitvoert. Er is nog geen website-hosting of publiek domein geconfigureerd.

**Dit is nog geen productiebeveiligde publieke quizdienst.** Het meegeleverde SQL-bestand gebruikt eenvoudige open anon policies om de prototype-flow te laten werken. Daarmee kunnen anonieme bezoekers databasegegevens lezen en wijzigen; gebruik dit niet voor vertrouwelijke gegevens of een grootschalige openbare lancering. Voor productie moeten host-authenticatie, afgeschermde antwoorden en server-side scoring/RPC's worden toegevoegd voordat je de website publiek openzet.

## Build
```bash
npm run build
```
