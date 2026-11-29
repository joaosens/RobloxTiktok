# Brainrot Auto-Live (TikTok Live + Middleware Node.js + OBS Overlay + Roblox)

Experiência interativa *Tug-of-War* para TikTok Live onde **Ajudantes (BEM)** e **Sabotadores (MAL)** disputam em tempo real o destino de um protagonista R15 escalando uma espiral **Rainbow Road de 7.500 blocos** no Roblox Studio.

---

## 1. Visão Geral da Arquitetura (3 Camadas)

```mermaid
flowchart LR
    TT["TikTok Live API"] -->|"WebcastEvent Gift"| MW["Middleware Node.js / TS (:3001)"]
    MW -->|"GET /api/roblox/poll + POST /api/roblox/state"| RBX["Roblox Studio Luau"]
    MW -->|"WebSocket /ws (init, gift, state, leaderboard)"| OBS["OBS Overlay React / Vite (:5173)"]
    MCP["ParticleFX Studio MCP"] -->|"Flipbooks PNG 1024x1024"| VFX["ReplicatedStorage.BrainrotVFX"]
    VFX --> RBX
```

1. **Layer A — Middleware ([middleware/](file:///C:/Sens/Projects/RobloxTiktok/middleware)) — Node.js + TypeScript + Express + WebSocket**
   - Conecta ao chat da live via `tiktok-live-connector` com reconexão automática (*Exponential Backoff + Jitter* configurável no `.env`).
   - **Fila Ponderada (`queueManager.ts`):** presentes baratos (`tier: "cheap"`) entram imediatamente no stream; presentes VIP (`tier: "expensive"`) disparam fila VIP serializada no overlay sem atropelar o **Time Freeze de 2s**.
   - **Edge TTS (`ttsManager.ts`):** sanitiza nomes de usuário (máx. 15 chars), filtra palavrões PT-BR/EN e gera MP3 em worker serializado com fallback automático para Web Speech API. **Regra de Leitura:** o TTS lê exclusivamente o **nome completo do Brainrot** (`"[NomeDoUsuario] enviou [NomeCompletoDoBrainrot]!"`), nunca o nome do presente do TikTok:
     - **BEM:** `heart_me` → `brr brr patapim` | `finger_heart` → `Trippi_Troppi` | `ice_cream` → `tralalero tralala` | `doughnut` → `chimpanzini bananini` | `universe`/`lion` → `bombardino crocodilo`
     - **MAL:** `rose` → `garamararam` | `gg` → `boneca ambalabu` | `corgi` → `lirili larila` | `money_gun` → `bombombini guzini` | `galaxy` → `tung tung sahur`
   - **Mock Generator (`mockGenerator.ts`):** modo "Teste Parasita" controlado por `ENABLE_MOCK_TEST` e `ENABLE_MOCK_TTS` no `.env` para injetar presentes aleatórios e falas TTS sem live ativa.
   - Serve estaticamente `assets/` em `http://localhost:3001/assets/*`.

2. **Layer B — Jogo Roblox ([roblox/](file:///C:/Sens/Projects/RobloxTiktok/roblox)) — Luau**
   - **Ciclo 1 (Caminho aos Céus — Loop Infinito):** 3 estágios de céu (`Dia` → `Tarde` → `Noite Neon`) × 1.500 blocos por caminho. Ao concluir a Fase 3, o protagonista celebra (`Holy-Pillar`, `Fatality` + `PowerUp`) e reinicia continuamente para o Bloco 0 da Fase 1.
   - **Fila Estrita, Solda Mágica & Física Real:** `EffectsManager.luau` serializa presentes em fila FIFO estrita, clona os modelos pré-escalados de `ReplicatedStorage.Brainrots3D` com `WeldConstraint` na `PrimaryPart` e aplica movimentação On-Rails + `PlatformStand` no capotamento. Volumes de grupos/sons são sincronizados dinamicamente via `.env` (`VOL_MEMES`, `VOL_AMBIENT`, `VOL_SFX`, `VOL_*`).

3. **Layer C — Camada de Vídeo OBS ([overlay/](file:///C:/Sens/Projects/RobloxTiktok/overlay)) — React + Vite + Tailwind**
   - **Overlay Limpo 9:16 Transparente & HUD por Imagem (`.env`):** os antigos componentes HTML/CSS do topo ("TOP SABOTADOR" / "TOP AJUDANTE" e barras de status) foram removidos para deixar a tela livre e com fundo estritamente transparente (`bg-transparent`, `/?chroma=1` para Chroma Key `#00FF00`, `/?preview=1` para frame 9:16). Quando `VITE_HUD_IMAGE_URL` está configurada no `.env`, o overlay exibe apenas a imagem estática do HUD no topo centralizado (`top-[12%]`, abaixo da safe-zone do perfil do TikTok).
   - **Suporte a Emojis em VPS Ubuntu (Linux):** `overlay/index.html` e `overlay/src/index.css` carregam a fonte **Noto Color Emoji** via Google Fonts com pilha de fallback (`"Inter", "Noto Color Emoji", "Apple Color Emoji", "Segoe UI Emoji", sans-serif`) para evitar blocos não reconhecidos (*tofu boxes*) em navegadores headless/OBS rodando em servidores Ubuntu sem fontes de emoji nativas.
   - Mantém reprodução de áudio/TTS com *Audio Ducking* (`0.15` durante memes) e painel administrativo em `/admin`.

---

## 2. Tabela Completa de Balanceamento (Presentes vs Brainrots)

### Catálogo Oficial 5×5 (7.500 blocos)

| Lado | Gift ID (TikTok) | Brainrot 3D (`Brainrot3D`) | Passos (Ciclo 1) | HP (Ciclo 2) | Time Freeze | VFX Flipbook (`BrainrotVFX`) | Arrays de Áudio (`SoundManager`) |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- | :--- |
| **BEM** | `heart_me` | `Patapim` | `+120` | `+15` | `—` | `Anime-Dash` | `{"Tuoin"}` |
| **BEM** | `finger_heart` | `Trippi_Troppi` | `+150` (+Speed 5s) | `+10` | `—` | `Anime-Dash` | `{"RUIIII", "CAVALO"}` |
| **BEM** | `ice_cream` | `Tralalero` | `+250` (+Aliado 8s) | `+15` | `—` | `Anime-Dash` | `{"SIUUU", "Muchas-Gracias-Aficion", "QUE-LINDO-CARA"}` |
| **BEM** | `doughnut` | `Chimpanzini` | `+750` | `+30` (+Escudo 6s) | `—` | `Anime-Charging-Rush` | `{"67-Estourado", "20-20-20-7"}` |
| **BEM** | `universe` / `lion` | `Bombardino` | `+3000` (pula contagem 12s) | `+100` (limpa arena) | `2000ms` | `Anime-Charging-Rush` | `{"De-Copao-Na-Mao-Estourado", "AURA"}` |
| **MAL** | `rose` | `Ramar` | `-75` | `-6` | `—` | `Anime-Dash` | `{"Dry-Fart", "Bruh", "Arroganti-Neymar"}` |
| **MAL** | `gg` | `Boneca` | `-100` | `-8` | `—` | `Anime-Dash` | `{"Faah", "Vine-Boom", "Arroganti-Neymar"}` |
| **MAL** | `corgi` | `Lirili` | `-750` | `-22` | `—` | `Anime-Dash` | `{"AH-Echo", "Auuuugh", "Arroganti-Neymar"}` |
| **MAL** | `money_gun` | `Bombombini` | `-1250` | `-32` | `—` | `Anime-Charging-Rush` | `{"Ai-ai-ai-Waves", "Burning-Memory"}` |
| **MAL** | `galaxy` | `Sahur` | `-2250` | `-50` | `2000ms` | `Anime-Charging-Rush` + **`Anime-Heavy-Punch`** | `{"AIIIIIII-Estourado"}` |

### Fallback Automático para Presentes Sazonais (Não Listados)

| Faixa de Coins | Ação (BEM) | Ação (MAL) | Time Freeze |
| :--- | :--- | :--- | :---: |
| `>= 1000` | `+3000` passos / `+100` HP | `-2250` passos / `-50` HP | `2000ms` |
| `200 .. 999` | `+750` passos / `+30` HP | `-750` passos / `-22` HP | `—` |
| `10 .. 199` | `+250` passos / `+15` HP | `-250` passos / `-12` HP | `—` |
| `< 10` | `+120` passos / `+15` HP | `-75` passos / `-6` HP | `—` |

### Overrides Condicionais e Áudios de Física (`SoundManager.luau`)

- **O Desespero dos 300 Passos:** faltando `< 300` passos para `1500` no Ciclo 1 e entrando `Ramar`, `Boneca` ou `Lirili` → sobrescreve com `{"Ele-Nao-Vai-Nao", "Acaba-Pelo-Amor-De-Deus"}`.
- **Combo do Caos:** na 4ª sabotagem consecutiva (`MAL`) → sobrescreve com `{"Sad-Chaves", "Nao-Sobrou-Nada", "Foi-Quando-Gyro"}`.
- **Spammer:** mesmo usuário doando 3 ou mais presentes consecutivos (qualquer presente) → dispara `{"Ele-Fez-Denovo-Incansavel"}` em paralelo.
- **BGM & Eventos:** Ciclo 1 → `Kawaii-Mix` | Ciclo 2 → `Phonk-Mix` | Degrau `+1` → `Arcade-UX-Up` | Degrau `-1` → `Arcade-UX-Down` | Fim dos 1.500 blocos → `Respect-GTA` + `Holy-Pillar` | Loop de Arrastamento → alterna `Cartoon-Running-Loop` / `SuperSayan-Aura-Loop` | Queda em Ragdoll → `AIIIIIII-Estourado` (atenuado 3D pela distância).

---

## 3. Guia de Configuração (`.env` e `GameConfig.luau`)

### A. Variáveis de Ambiente (`.env` na raiz / [middleware/.env.example](file:///C:/Sens/Projects/RobloxTiktok/middleware/.env.example))

Copie [`.env.example`](file:///C:/Sens/Projects/RobloxTiktok/.env.example) para `.env` na raiz do repositório. O carregador central [env.ts](file:///C:/Sens/Projects/RobloxTiktok/middleware/src/config/env.ts) lê `.env` da raiz automaticamente (e permite override em `middleware/.env`).

| Grupo | Variável | Default | Descrição |
| :--- | :--- | :--- | :--- |
| **Servidor** | `PORT` | `3001` | Porta HTTP/WS do Middleware Node.js |
| **Servidor** | `WS_PATH` | `/ws` | Caminho do endpoint WebSocket do Overlay |
| **Servidor** | `CORS_ORIGIN` | `*` | Origem permitida pelo CORS |
| **Overlay** | `OVERLAY_PORT` | `5173` | Porta do Vite Dev/Preview do Overlay React |
| **Overlay** | `VITE_API_URL` | `http://localhost:3001` | URL HTTP usada pelo React/AdminPanel |
| **Overlay** | `VITE_WS_URL` | `ws://localhost:3001/ws` | URL WebSocket usada pelo `useMiddlewareSocket.ts` |
| **Overlay** | `VITE_HUD_IMAGE_URL` | `""` | URL/caminho da imagem estática do HUD (exibida em `top-[12%]`; vazio = oculto) |
| **TikTok** | `TIKTOK_USERNAME` | `""` | `@username` para auto-conectar no boot (opcional) |
| **TikTok** | `TIKTOK_RECONNECT_BASE_DELAY_MS` | `2000` | Backoff base da reconexão após queda do socket |
| **TikTok** | `TIKTOK_RECONNECT_MAX_DELAY_MS` | `60000` | Teto máximo de espera entre reconexões |
| **TikTok** | `TIKTOK_RECONNECT_MAX_ATTEMPTS` | `12` | Máximo de tentativas automáticas |
| **Filas & Live** | `ROBLOX_MAX_QUEUE_SIZE` | `100` | Capacidade máxima de ações pendentes para o Roblox |
| **Filas & Live** | `ROBLOX_ACTION_TTL_MS` | `30000` | Expiração de ações antigas não consumidas |
| **Filas & Live** | `ROBLOX_MAX_POLL_BATCH` | `20` | Lote máximo entregue por poll do Roblox |
| **Filas & Live** | `VIP_MAX_QUEUE_SIZE` | `15` | Tamanho máximo da fila serializada VIP no Overlay |
| **Filas & Live** | `VIP_TTL_MS` | `60000` | Expiração de itens VIP antigos no Overlay |
| **Filas & Live** | `STEP_MULTIPLIER_HELP` | `1.0` | Multiplicador de passos de presentes BEM (`blocksDelta`) |
| **Filas & Live** | `STEP_MULTIPLIER_SABOTAGE` | `1.0` | Multiplicador de passos de presentes MAL (`blocksDelta`) |
| **Filas & Live** | `HP_MULTIPLIER` | `1.0` | Multiplicador de cura/dano (`hpDelta`) no Ciclo 2 |
| **Filas & Live** | `CHEAP_GIFT_MAX_COMBO_STACK` | `5` | Limite máximo de combo por pacote barato (`count`) |
| **TTS** | `TTS_ENABLED` | `true` | Ativa/desativa Edge TTS no Middleware |
| **TTS** | `TTS_VOICE` | `pt-BR-AntonioNeural` | Voz neural usada pelo `msedge-tts` |
| **TTS** | `TTS_TIMEOUT_MS` | `3000` | Timeout máximo de síntese por mensagem |
| **TTS** | `TTS_MAX_QUEUE_SIZE` | `15` | Backlog máximo de jobs TTS na fila serial |
| **TTS** | `TTS_MAX_USERNAME_LEN` | `15` | Limite de caracteres no nome sanitizado |
| **Volumes Roblox** | `VOL_MEMES` / `VOL_AMBIENT` / `VOL_SFX` | `1.0` / `0.5` / `0.8` | Volumes por grupo injetados no `/api/roblox/poll` (`VOL_<SOM>` para override individual, ex: `VOL_FATALITY=1.2`) |
| **Mock / Debug** | `ENABLE_MOCK_TEST` | `false` | Ativa o gerador automático de presentes falsos (`mockGenerator.ts`) |
| **Mock / Debug** | `ENABLE_MOCK_TTS` | `false` | Gera áudio Edge TTS no mock (`"[Nome] enviou [Brainrot]!"`); `false` envia sem gerar MP3 |
| **Mock / Debug** | `MOCK_TEST_INTERVAL_MS` | `5000` | Intervalo em ms entre injeções do mock generator |
| **MCP VFX** | `API_KEY_PARTICLEFX` | `""` | Chave Bearer do MCP ParticleFX Studio (`.mcp.json` é ignorado no Git) |

---

### B. Tuning & Inserção de Asset IDs no [GameConfig.luau](file:///C:/Sens/Projects/RobloxTiktok/roblox/ReplicatedStorage/Shared/GameConfig.luau)

Todas as constantes ajustáveis do Roblox estão centralizadas em `roblox/ReplicatedStorage/Shared/GameConfig.luau`:

- **Rede & Avatar:** `MIDDLEWARE_URL`, `POLL_INTERVAL`, `MAX_POLL_BACKOFF`, `STATE_REPORT_INTERVAL`, `PROTAGONIST_USER_ID`, `BASE_WALK_SPEED`, `NEAR_MISS_WALK_SPEED`, `CYCLE2_WALK_SPEED`.
- **Multiplicadores no Roblox (`GameConfig.MULTIPLIERS`):** `GLOBAL_STEPS`, `HELP_STEPS`, `SABOTAGE_STEPS`, `HP` e `KNOCKBACK_IMPULSE`.
- **Física & Ragdoll (`GameConfig.PHYSICS`):** forças do `LinearVelocity` (`DRAG_MAX_FORCE`, `DRAG_GAIN`, `DRAG_MAX_VELOCITY`) e do `VectorForce` (`RAGDOLL_DOWNHILL_GAIN`, `RAGDOLL_CENTER_SPRING`, `RAGDOLL_MAX_SPEED`, `RAGDOLL_UPWARD_POP`, etc.), cooldowns de placa/recesso e durações de buffs.
- **Câmera (`GameConfig.CAMERA`):** offsets frontal-diagonais (`FORWARD_OFFSET`, `SIDE_OFFSET`, `HEIGHT_OFFSET`), `VELOCITY_LEAD_SEC`, curva de `FieldOfView` dinâmico (`BASE_FOV`, `MIN_FOV`, `MAX_FOV`, `FOV_SPEED_MULTIPLIER`) e `TIME_FREEZE_FOV`.
- **VFX Spritesheets (`GameConfig.VFX_SPRITESHEETS`):** já pré-configurado com os Asset IDs reais enviados ao Roblox (`Anime-Charging-Rush`: `119335528488165`, `Anime-Dash`: `76570302392091`, `Anime-Heavy-Punch`: `120327222290554`, `Holy-Pillar`: `100473154484676`).
- **Inserir Áudios (`GameConfig.AUDIO.SOUNDS` ou Studio):**
  1. Suba os `.mp3` de `assets/sfx/`, `assets/memes/` e `assets/ambient/` no Creator Hub / Asset Manager do Roblox Studio.
  2. Cole `"rbxassetid://<ID>"` no campo `assetId` da chave correspondente em `GameConfig.AUDIO.SOUNDS` **ou** diretamente na propriedade `SoundId` dos objetos dentro de `ReplicatedStorage.BrainrotAudio` (`Ambient`, `SFX`, `Memes`). Enquanto estiver vazio (`""`), chaves com `fallbackId` usam o SFX padrão e chaves sem upload são ignoradas silenciosamente sem gerar erros no console.
  > **Atenção ao limite do Roblox Audio Upload:** o Roblox limita arquivos de áudio a **7 minutos** e **20 MB**. As trilhas longas `assets/ambient/Kawaii-Mix-1-Hour-NoCopyright.mp3` e `assets/ambient/Phonk-Mix-1-Hour-NoCopyright.mp3` devem ser recortadas/comprimidas para um trecho loopável de até 7 min (<20 MB) antes do upload — o `SoundManager` já executa ambas com `Looped = true`.
- **Modelos 3D (`ReplicatedStorage.Brainrot3D`):** coloque as malhas 3D dentro das respectivas pastas/modelos (`Patapim`, `Trippi_Troppi`, `Tralalero`, `Chimpanzini`, `Bombardino`, `Ramar`, `Boneca`, `Lirili`, `Bombombini`, `Sahur`). A função `EffectsManager.ScaleBrainrot(model, targetSize)` ajusta automaticamente a escala via `GetExtentsSize()`.

---

## 4. Comandos de Instalação, Build e Execução

```powershell
# 1. Instalar dependências (Middleware + Overlay)
npm run install:all

# 2. Build completo & checagem TypeScript (Middleware tsc + Overlay Vite)
npm run build:all

# 3. Rodar servidores de desenvolvimento (em terminais separados)
npm run dev:middleware
npm run dev:overlay
```

### Links OBS Studio & Simulador
- **OBS Browser Source (fundo transparente):** `http://localhost:5173/` (`1080x1920` ou `1920x1080`)
- **OBS Chroma Key (verde `#00FF00`):** `http://localhost:5173/?chroma=1`
- **Preview 9:16 no navegador:** `http://localhost:5173/?preview=1`
- **Painel Admin / Simulador HTTP:** `http://localhost:5173/admin`

### Roblox Studio
1. Ative **Allow HTTP Requests** em `Game Settings → Security`.
2. Durante o Playtest, use as teclas **`1` a `0`** (ou clique no HUD inferior esquerdo `BrainrotGiftSimHud`) para simular os 10 presentes mesmo com o Middleware desligado.
