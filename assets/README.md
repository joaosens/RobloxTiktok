# Assets — Brainrot Auto-Live

Este diretório é servido automaticamente pelo Middleware em `http://localhost:3001/assets/*`.

## Estrutura de Pastas

- `sounds/` — Efeitos sonoros e memes curtos (`.mp3` / `.wav`), ex: Myinstants / Freesound / Suno AI.
- `memes/` — Vídeos curtos ou imagens/GIFs para o takeover de 2s (`.mp4` / `.webm` / `.gif` / `.png`).
- `models/` — Referências ou arquivos `.rbxm`/`.obj`/`.fbx` (Brainrots, Tuntun Sahur, animações Mixamo).

## Mapeamento Automático de Áudios (`assets/sounds/`)

O Overlay tenta carregar `http://localhost:3001/assets/sounds/{soundKey}.mp3`. Se o arquivo existir, ele toca com **Audio Ducking** automático sobre o TTS; caso contrário, um SFX sintetizado via Web Audio API é usado como fallback.

| `soundKey` | Evento / Presente |
| --- | --- |
| `pop.mp3` | Presentes baratos (Rosa, GG, Sorvete, Coração) |
| `minibot.mp3` | Donut / Mini-bot |
| `tuntun.mp3` | Galáxia (`galaxy`) — Meteoro Tuntun Sahur |
| `lion.mp3` | Leão (`lion`) — Impacto Épico |
| `angel.mp3` | Universo / Castelo (`universe`, `castle`) — Cura & Escudo |
| `victory.mp3` | Vitória do Chat ou da IA no final do ciclo |

## Mapeamento de Mídia VIP (`assets/memes/`)

Se existirem arquivos em `assets/memes/{memeKey}.gif` (ou `.png` / `.webp`), coloque o caminho configurado ou adicione no catálogo do middleware em `middleware/src/config/gifts.ts`.
