# Brainrot Auto-Live

## Overview
An interactive live‑stream game that syncs TikTok gift events with a Roblox experience, rendering real‑time actions via a Node.js middleware and displaying dynamic overlays in OBS.

## Tech Stack
- **Roblox (Luau)** – Game logic & rendering.
- **Node.js + TypeScript** – Middleware, HTTP API, WebSocket, queue management, TTS.
- **React + TypeScript + Vite + Tailwind** – Transparent OBS overlay UI.
- **Edge TTS (msedge‑tts)** – Voice generation for gifts.
- **TikTok‑Live‑Connector** – Real‑time gift stream.

## Architecture
The system follows a decoupled three‑layer model:
1. **Roblox Layer** – Executes only 3D simulation, polls the middleware every second for pending actions.
2. **Middleware Layer** (`middleware/`)
   - Express HTTP server (`/api/roblox/poll`, `/api/roblox/state`).
   - WebSocket (`/ws`) pushes gift events, leaderboard updates, and cycle changes to the overlay.
   - **QueueManager** implements weighted queues: cheap gifts fire instantly, expensive gifts trigger a serialized VIP queue with a 2 s time‑freeze.
   - **TTSManager** sanitizes usernames (≤15 chars), filters profanity, and generates base64‑encoded audio.
3. **Overlay Layer** (`overlay/`)
   - React app rendered as a transparent window in OBS.
   - Consumes WebSocket messages to show toasts, leaderboards, and cycle timers.
   - Handles local audio playback and ducking during TTS.

## Features
- Real‑time TikTok gift handling with alignment (help/sabotage).
- Dynamic sky progression and cycle logic (Ciclo 1 & 2).
- Leaderboard with top helpers and saboteurs.
- Auto‑generated TTS announcements per gift.
- Configurable mock generator for local testing.

## Quick Setup
1. **Prerequisites**
   - Node ≥ 20, npm, Roblox Studio, OBS Studio.
2. **Clone & Install**
   ```bash
   git clone <repo-url>
   cd RobloxTiktok
   npm run install:all
   ```
3. **Environment**
   - Copy `.env.example` to `.env` and adjust ports, CORS origin, and TikTok credentials.
4. **Run Development Servers**
   ```bash
   npm run dev:middleware   # starts API + WS on PORT (default 3001)
   npm run dev:overlay     # starts Vite dev server (default 5173)
   ```
   - Open Roblox Studio, enable **Allow HTTP Requests**, and run the place. The game will poll `http://127.0.0.1:3001/api/roblox/poll`.
5. **Build for Production**
   ```bash
   npm run build:all
   ```
   - Deploy the `middleware/dist` folder to your Node host and serve the static overlay build via any web server.

## License
MIT