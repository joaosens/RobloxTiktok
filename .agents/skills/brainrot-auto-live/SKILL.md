---
name: brainrot-auto-live
description: Arquitetura, regras de negócio, catálogo de presentes, fluxo de dados 3 camadas e comandos de execução do projeto Brainrot Auto-Live (Roblox + TikTok Live + OBS Overlay).
---

# Skill: Brainrot Auto-Live (Sens Labs)

## Visão Geral da Arquitetura (3 Camadas)

1. **Layer A — Middleware (`middleware/`, TypeScript + Node.js)**
   - Orquestrador central na porta `3001` (HTTP + WebSocket `/ws`).
   - Conecta na live do TikTok via `tiktok-live-connector` (`WebcastPushConnection`) e também aceita simulações via `/api/simulate/gift` e `/api/simulate/cycle`.
   - Mantém **Fila Ponderada** (`queueManager.ts`):
     - Presentes baratos (`tier: "cheap"`, ex: Rosa, GG, Sorvete, Coração): entram imediatamente para polling do Roblox e disparam toasts simultâneos no OBS Overlay.
     - Presentes caros (`tier: "expensive"`, ex: Galáxia, Leão, Universo): têm prioridade máxima na fila do Roblox e passam por fila VIP serializada no OBS Overlay para evitar sobreposição audiovisual durante o **Time Freeze de 2 segundos**.
   - **Audio/TTS Manager (`ttsManager.ts`)**:
     - Sanitiza nomes de usuário limitando rigorosamente a **15 caracteres** e aplica filtro de palavrões (PT-BR + EN).
     - Gera áudio TTS com Edge TTS (`msedge-tts`, timeout 3s) enviando `audioBase64` ou fallback automático para Web Speech API no navegador.
   - **Long Polling Roblox**:
     - `GET /api/roblox/poll?timeout=1000` entrega ações pendentes (`push_back`, `push_forward`, `mini_slap`, `mini_bomb`, `mini_heal`, `spawn_minibot`, `spawn_boss_tuntun`, `angel_boost`, `force_cycle`).
     - `POST /api/roblox/state` recebe telemetria em tempo real do Roblox (`cycle`, `stage`, `skyName`, `progressPct`, `hp`, `maxHp`, `timeRemainingSec`, `isNearMiss`, `isTimeFrozen`, `winner`) e transmite via WebSocket para o OBS Overlay.

2. **Layer B — Jogo Roblox (`roblox/`, Luau + Roblox Studio)**
   - **Ciclo 1: Caminho aos Céus (Tug-of-War / 5 Fases)**:
     - 100 blocos de subida (`SkyPath`). A cada vez que o protagonista chega ao topo, o ciclo avança de fase (1 a 5) alterando iluminação/céu (`Dia` -> `Tarde` -> `Noite Escura` -> `Galáxia` -> `Céu Dourado`). Ao concluir a fase 5, entra no Ciclo 2.
     - **Near-Miss ("Quase Lá")**: entre 85% e 95% de progresso na subida, o protagonista reduz propositalmente a velocidade e vacila para gerar urgência no chat.
   - **Ciclo 2: Tente Me Derrotar (Boss Rush — máx. 15 minutos / 900s)**:
     - Arena suspensa (`BossArena`). Se a IA sobreviver 15 min, a IA vence; se o chat zerar o HP, o chat vence com celebração e o jogo volta para o Ciclo 1 (Fase 1).
     - **Near-Miss 1% HP Clutch**: ao receber dano fatal pela primeira vez na rodada, trava em `1 HP` (1%) por 5 segundos antes de permitir morte.
   - **Anti-Stuck Pathfinding Fallback**: se o deslocamento XYZ do protagonista for `< 3` studs por `>= 8` segundos (fora de Time Freeze), cai um raio visual e o protagonista dá um dash/micro-teleporte para frente.
   - **Time Freeze (2 segundos)**: presentes caros congelam o protagonista, escurecem a iluminação, acionam zoom de câmera e invocam o meteoro gigante **Tuntun Sahur** (sabotagem) ou **Feixe Angelical** (ajuda).

3. **Layer C — Camada de Vídeo OBS (`overlay/`, React + TypeScript + Vite + Tailwind)**
   - Fundo transparente nativo (`?chroma=1` para Chroma Key verde `#00FF00`; `?preview=1` para frame 9:16 de teste).
   - Exibe **Leaderboard em Tempo Real** (`Top Sabotador` e `Top Ajudante`), barra de status do ciclo (`Caminho aos Céus` / `Boss Rush`), alerta pulsante `QUASE LÁ!!`, feed rápido de presentes baratos e takeover de tela inteira de 2s no Time Freeze.
   - **Audio Manager com Ducking**: ao tocar qualquer som de meme/SFX, reduz automaticamente o volume do TTS para `0.15` e restaura para `1.0` ao finalizar. Se o usuário ainda não colocou `.mp3` customizados em `assets/sounds/`, sintetiza SFX via Web Audio API.
   - Console administrativo em `/admin` para conectar ao `@username` da live e simular presentes/ciclos.

## Comandos Rápidos

```bash
# Instalar dependências (raiz)
npm run install:all

# Rodar Middleware (porta 3001) e Overlay (porta 5173)
npm run dev:middleware
npm run dev:overlay

# Build & Typecheck
npm run build:all
```

- **OBS Browser Source**: `http://localhost:5173/` (1080x1920 vertical ou 1920x1080)
- **Painel Admin / Simulador**: `http://localhost:5173/admin`
- **Preview 9:16 no Navegador**: `http://localhost:5173/?preview=1`
