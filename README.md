# Quizly

Quizly is een Nederlandstalige live-quizwebsite met een quizmaker, host-dashboard, tv-scherm en spelersscherm voor telefoons.

## Functies
- Quizbibliotheek en quiz-editor.
- Vraagtypen: meerkeuze, meerdere juiste antwoorden, waar/niet waar, getallenlijn, getal invoeren en open vraag.
- Instelbare antwoordtijd en maximumscore per vraag.
- Snelheidsscore: sneller goed antwoorden levert meer punten op.
- Privénotities per vraag; deze worden niet aan spelers doorgegeven.
- Hostscherm met spelcode, spelerslijst, spelersbeheer, antwoordtelling, vraagbediening en preview van de volgende vraag.
- Apart tv-scherm via `?screen=tv&code=123456`.
- Spelerscherm via `?screen=play&code=123456`.
- Supabase Realtime voor de live synchronisatie.
- Antwoordsleutels en host-/spelertokens worden in afgeschermde tabellen bewaard. Antwoorden en scores worden via databasefuncties gecontroleerd en berekend.

## Supabase instellen (eenmalig)
1. Open je Quizly-project in Supabase.
2. Open **SQL Editor** → **New query**.
3. Open `supabase/database.sql` in deze repository.
4. Kopieer het volledige SQL-bestand, plak het in de query en klik **Run**.
5. Herlaad Quizly. Maak een testquiz, start als host en doe met een tweede apparaat mee.

Het SQL-script maakt de tabellen, beveiligingsregels en RPC-functies aan. De frontend gebruikt deze functies voor het maken van spellen, deelnemen, hostbediening en scoreverwerking. Deel nooit een databasewachtwoord of Supabase secret/service-role key.

## Lokaal ontwikkelen
```bash
npm install
cp .env.example .env
npm run dev
```

Stel in `.env` de variabelen `VITE_SUPABASE_URL` en `VITE_SUPABASE_PUBLISHABLE_KEY` in.

## Build
```bash
npm run build
```

## Hosting
De Supabase-projectconfiguratie staat in `.env.production`. De website moet nog bij een hostingprovider worden gepubliceerd; een geslaagde GitHub Actions-build is nog geen live website.
