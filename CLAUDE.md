# Token Diet MCP — Regras Obrigatórias para Claude Code & Copilot

> Configurado para Claude Code, Antigravity Pro (Argon, Carbon, Hydrogen, 3.8 Flash), Cursor e GitHub Copilot via MCP (`token-diet`).
> Compatibilidade universal: Antigravity Pro (Argon, Carbon, Hydrogen, 3.8 Flash), Cursor, Claude Code e GitHub Copilot.

## Protocolo Obrigatório de Economia de Tokens

Este projeto utiliza o servidor MCP **token-diet** (`.vscode/mcp.json`). Você DEVE seguir rigorosamente as 6 regras abaixo em TODAS as tarefas para reduzir entre 60% e 90% do consumo de tokens de entrada e evitar poluição da janela de contexto:

### REGRA 1 — Memória Persistente do Projeto (Início Obrigatório)
- **REGRA 1:** Sempre inicie qualquer tarefa chamando a tool MCP `diet_project_memory` com `action="read"` antes de listar pastas ou buscar arquivos.
- Passe o caminho raiz absoluto do projeto em `projectRoot`. Isso carrega a stack, arquivos-chave e decisões arquiteturais em menos de 150 tokens, evitando scans exploratórios caros.

### REGRA 2 — Leitura Cirúrgica por AST (Proibida Leitura Integral)
- **REGRA 2:** É estritamente proibido ler arquivos de código inteiros (>80 linhas) diretamente. Sempre chame `diet_read_skeleton` primeiro para ver as assinaturas e depois `diet_read_symbol` apenas no método/classe que precisa alterar.
- Use o intervalo de linhas (`[Lstart-Lend]`) e as linhas numeradas retornadas por `diet_read_symbol` para aplicar edições precisas sem carregar código morto ou irrelevante.

### REGRA 3 — Cache de Sessão e Prevenção de Releitura
- **REGRA 3:** Nunca releia um arquivo que já foi lido na mesma sessão.
- As tools `diet_read_skeleton` e `diet_read_symbol` mantêm cache por hash SHA-256 e retornam `[CACHE HIT - UNCHANGED]` ou diffs compactos quando você solicita algo já presente na janela de contexto. Confie no conteúdo já carregado e use `forceRefresh: true` apenas quando estritamente necessário.

### REGRA 4 — Filtragem Inteligente de Terminal, Builds e Testes
- **REGRA 4:** Para executar builds, testes ou linters (`dotnet build`, `npm run build`, `npx tsc`, `pytest`), use obrigatoriamente a tool `diet_smart_exec` para filtrar logs verbosos.
- Em execuções bem-sucedidas (Exit 0), o log verboso é suprimido automaticamente; em falhas (Exit != 0), apenas erros reais e até 5 linhas de stack trace são enviados ao modelo.

### REGRA 5 — Compressão Semântica de Dados e Documentos
- **REGRA 5:** Para ler JSONs grandes, dumps SQL ou documentações longas, use `diet_compress_file`.
- Informe `queryFocus` sempre que estiver procurando uma tabela, endpoint, configuração ou regra específica para extrair somente os trechos relevantes e o schema estrutural.

### REGRA 6 — Atualização Contínua do Mapa Arquitetural
- **REGRA 6:** Ao concluir alterações arquiteturais ou criar arquivos importantes, atualize o mapa chamando `diet_project_memory` com `action="upsert"`.
- Registre novos `keyFiles`, atualize `stack` se houver mudança relevante e adicione `decision` concisas para preservar o contexto entre sessões.

---

## Diretriz Operacional (CLAUDE.md)
- Evite comandos shell diretos para leitura (`cat`, `Get-Content`) ou builds não filtrados sempre que uma tool `diet_*` equivalente estiver disponível no servidor MCP `token-diet`.
- Para auditar o total de tokens economizados na sessão ou no projeto, utilize `diet_token_report` ou execute `token-diet stats` no terminal.
