## 📂 Dossiê de Produto: Projeto "Brainrot Auto-Live"

### 1. Refinamento de Game Design & Ciclos (Visão do PM)

O algoritmo do TikTok recompensa **alta rotatividade de interações por minuto**. Se o jogo ficar monótono, a live cai no shadowban.

* **Ciclo 1: Caminho aos Céus (Tug-of-War / Cabo de Guerra)**
* *Ajuste:* O objetivo de subir 5x é excelente, mas o espectador precisa ver progresso. A cada vez que o boneco reseta, o céu deve mudar de cor (ex: Dia -> Tarde -> Noite Escura -> Galáxia -> Céu Dourado).
* *Mecânica de Presentes:* **Dualidade extrema.** Presentes baratos ($0.01) dão empurrõezinhos. Presentes caros chamam um Brainrot gigante (ex: Tuntun Sahur desce do céu como um meteoro) e joga o boneco 50 blocos para cima ou para baixo.


* **Ciclo 2: Tente Me Derrotar (Sobrevivência)**
* *Ajuste Crítico:* **3 horas é tempo demais para o TikTok.** O pico de dopamina do usuário médio dura de 3 a 5 minutos.
* *Nova Regra:* O ciclo de sobrevivência deve durar **no máximo 15 minutos**. É um "Boss Rush". Se o boneco sobreviver 15 minutos, a IA "venceu" o chat (isso gera raiva/competitividade no chat, fazendo eles doarem mais na próxima). Se o chat matar a IA, toca uma música de vitória estrondosa, chovem efeitos na tela, e o chat se sente poderoso. Em seguida, volta pro Ciclo 1.



---

### 2. Estratégias de Retenção e Instigação (Monetização)

Para sugar a atenção (e os coins) do público, não basta o jogo ser colorido. Precisamos de engenharia de dopamina:

* **Efeito "Quase Lá" (Near-Miss):** A IA do protagonista deve ser programada para "fraquejar" propositalmente perto da linha de chegada no Ciclo 1, ou ficar com 1% de HP no Ciclo 2. Isso cria desespero no chat: *"Mandem cura, ele vai morrer!"* ou *"Mandem bomba, ele tá quase ganhando!"*.
* **Leaderboard em Tempo Real:** Uma UI gigante na tela (no OBS, não no Roblox) mostrando o "Top Sabotador" e o "Top Ajudante" daquela sessão. Pessoas com ego alto gastam fortunas para manter a foto no topo.
* **Fila de Execução (Queue System):** Para evitar poluição audiovisual, crie um algoritmo de peso.
* *Rosas (Baratos):* Disparam instantaneamente, som de "pop", o boneco toma um soquinho. Vários podem acontecer ao mesmo tempo.
* *Leão/Galáxia (Caros):* **Pausa o jogo inteiro por 2 segundos** (Time Freeze). A tela escurece, o TTS agradece o usuário com voz épica, toca um meme ensurdecedor, e o efeito devastador acontece. *Dar o palco inteiro para quem paga caro é a melhor forma de instigar novos pagantes.*



---

### 3. Resolução de Problemas e Gargalos

| Problema Mapeado | Solução do PO/PM |
| --- | --- |
| **Roblox censurando Áudios/Memes (Direitos Autorais)** | **Desacoplamento.** Não coloque os memes em vídeo e os áudios gerados por TTS *dentro* do Roblox. O Roblox é muito chato com moderação de assets. Faça os efeitos audiovisuais e o TTS rodarem numa camada HTML/React transparente sobreposta no OBS Studio (via Browser Source). O Roblox renderiza apenas o 3D. |
| **A IA (Protagonista) travando no cenário** | Crie um script de `Pathfinding fallback` no Roblox. Se as coordenadas XYZ do protagonista não mudarem em 8 segundos, ele sofre um "micro-teleporte" pra frente com uma desculpa visual (ex: um raio cai nele e ele dá um dash). |
| **Caos sonoro com TTS e Memes juntos** | Implemente um **Audio Manager no Middleware**. Se um som de meme estiver tocando, o TTS abaixa automaticamente (Ducking). Limite o TTS a ler nomes até 15 caracteres (evita nomes de spam gigantes) e filtre palavrões. |

---

### 4. Sourcing: Onde achar os Assets

Para não perder tempo modelando, siga o caminho pragmático:

1. **Personagens Brainrot:**
* *Roblox Toolbox:* Busque por "Skibidi", "Nextbot", "Meme". Já existem milhares prontos e com rigs.
* *Sketchfab (Filtro Downloadable):* Você acha modelos bizarros de graça. Jogue no Blender, simplifique os polígonos e importe pro Roblox Studio.


2. **Músicas e SFX Imersivos:**
* *Freesound.org:* Efeitos de impacto, socos, explosões.
* *Myinstants.com:* É a mina de ouro para os áudios dos memes brasileiros e globais curtos.
* *Trilha Sonora:* YouTube Audio Library (músicas eletrônicas sem copyright) ou gere algo em loop frenético usando o **Suno AI** ou **Udio** (peça prompts como: *Hyperpop, breakcore, fast-paced gaming background, no vocals, high energy*).


3. **Animações do Protagonista:**
* *Mixamo (da Adobe):* Baixe animações de corrida, esquiva, tomar porrada e cair. Existe um plugin fácil de achar chamado *Mixamo to Roblox* para importar os esqueletos direto pro Studio.



---

### 5. Arquitetura de Software Sugerida (Para seu Stack)

Dado que você usa Python, Node/TS, React e gerencia VPS (Docker), não tente fazer o Roblox cuidar de tudo. O Roblox não lida bem com WebSockets externos nativamente sem truques de polling. Faça uma arquitetura de 3 camadas:

#### **A. O "Cérebro" (Middleware na VPS ou Localhost via Node.js/Python)**

Você precisa de um script rodando (recomendo Node.js pela biblioteca de TikTok ser excelente em JS) que atua como o maestro.

* **Módulo TikTok:** Usa a biblioteca `tiktok-live-connector` para escutar a live. Quando chega um presente, ele formata o dado `{"user": "joao", "gift": "rose", "value": 1}` e joga num Redis ou numa Queue em memória.
* **Módulo TTS:** Dispara a geração de voz em tempo real. Pode usar ElevenLabs (via API) ou, para economizar no longo prazo, rodar um **Edge TTS** (Python) que é gratuito e tem latência baixíssima.

#### **B. O Jogo (Roblox Studio / Luau)**

* O Roblox vai fazer um *Long Polling* (usando `HttpService:RequestAsync`) a cada 1 segundo no seu servidor Middleware perguntando: *"Tem ação nova?"*.
* O servidor responde com o array de presentes na fila: `[{"action": "spawn_boss_tuntun", "target": "player1"}, {"action": "push_back", "amount": 10}]`.
* O script Luau do Roblox executa as funções no jogo (spawna o bicho, dá dano, joga o player pra trás).
* A IA do jogador no Roblox usa o `PathfindingService` nativo do Roblox para andar do Ponto A ao Ponto B constantemente, reagindo fisicamente ao mundo.

#### **C. A Camada de Vídeo (React/Vite + OBS Studio)**

Como falei, colocar vídeos de meme e TTS dentro do Roblox é pedir para ser banido pela moderação deles.

* Crie uma página web simples em React (com fundo verde transparente).
* Essa página se conecta via WebSocket ao seu "Cérebro" (Middleware).
* Quando o Middleware avisa "Chegou uma Galáxia do João", a tela do React mostra a animação do meme explodindo, renderiza o nome do usuário na tela e toca o áudio do TTS/Meme no navegador.
* No OBS Studio, você captura a janela do Roblox (fundo) e coloca essa página React como *Browser Source* por cima (Overlays). O OBS transmite isso para o TikTok via TikTok Live Studio ou chave de stream.
