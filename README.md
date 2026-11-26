# Brainrot Auto-Live (Roblox + TikTok Live + OBS Overlay)

Arquitetura de 3 camadas definida em [AGENTS.md](./AGENTS.md) e [PLAN.md](./PLAN.md):

1. **`middleware/` (TypeScript + Node.js)**: Conecta no TikTok Live (`tiktok-live-connector`), aplica fila ponderada (instantâneo vs. Time Freeze 2s), gera TTS com sanitização/profanity filter (`msedge-tts`), mantém leaderboard da sessão e expõe Long Polling para o Roblox + WebSocket para o OBS.
2. **`overlay/` (React + TypeScript + Vite + Tailwind)**: Camada transparente sobreposta no OBS Studio com Leaderboard em tempo real, barra de status dos ciclos, alerta **QUASE LÁ!!**, takeover de 2s no Time Freeze, Audio Manager com Ducking e painel `/admin` para testes.
3. **`roblox/` (Luau)**: Ciclo 1 (*Caminho aos Céus* com 5 fases de céu), Ciclo 2 (*Tente Me Derrotar* Boss Rush de 15 min), IA com `PathfindingService` + fallback anti-travamento de 8s, mecânicas *Near-Miss* e efeito *Time Freeze* com meteoro Tuntun Sahur.

## Quick Start

### 1. Instalar dependências
```bash
npm run install:all
```

### 2. Iniciar Middleware (porta `3001`)
```bash
npm run dev:middleware
```

### 3. Iniciar OBS Overlay (porta `5173`)
```bash
npm run dev:overlay
```

- **OBS Studio (Browser Source)**: `http://localhost:5173/` (ou `http://localhost:5173/?chroma=1` para fundo verde).
- **Preview 9:16 no navegador**: `http://localhost:5173/?preview=1`
- **Painel Admin / Simulador de Presentes**: `http://localhost:5173/admin`

### 4. Roblox Studio
Os scripts Luau estão sincronizados diretamente no `Place1` do Roblox Studio e espelhados em `roblox/`.
Certifique-se de que **Allow HTTP Requests** está habilitado em `Game Settings -> Security` no Roblox Studio para que o `MiddlewareClient` consiga consultar `http://127.0.0.1:3001/api/roblox/poll`.
