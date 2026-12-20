# Quizly

Quizly is een Dutch-first quiz platform prototype inspired by live hosted quiz games.

## Included in this first version
- Responsive dashboard and quiz library
- Quiz editor with multiple choice, true/false, multiple-answer (basic) and open-answer question types
- Host lobby with a six-digit game code
- Host presentation flow, answer reveal and demo results
- Responsive layout for desktop, tablet and mobile

## Run locally
```bash
npm install
npm run dev
```

## Build
```bash
npm run build
```

## Important prototype note
The current version is a frontend prototype. Quiz data is held in React state and the host lobby is not yet connected to players across devices. A realtime backend (for example Supabase Realtime with persistent quiz/session tables and server-side scoring) is required before public multiplayer games can work.

## Next milestone
Add authentication, persistent quiz storage, realtime game rooms, player presence, synchronized question timers, answer collection, scoring and a live leaderboard.
