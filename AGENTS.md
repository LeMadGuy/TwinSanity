# AGENTS.md — Contexto e Regras do Projeto

## 1. Visão Geral e Stack
- **Projeto:** TwinSanity — ambiente local e simplificado para rodar LLMs em CPU (Ollama, Open WebUI e SearXNG via Docker Compose), gerenciado pelo script interativo `twin.sh` e focado em PCs modestos.
- **Stack:** Bash (POSIX/GNU) + Docker / Docker Compose
- **Ambiente alvo:** Linux (Arch/Debian/etc.)

## 2. Comandos de Validação (Obrigatórios)
Antes de considerar qualquer tarefa pronta, o Executor deve rodar:
- **Sintaxe Bash:** `bash -n twin.sh` (e `scripts/*.sh`, se existir)
- **Lint Bash:** `shellcheck twin.sh` (se instalado)
- **Validação Compose:** `docker compose --env-file .env.example config --quiet` (ou `docker compose config --quiet`)
- **Build de teste:** `docker compose build` (quando houver serviços com `build:` ou `Dockerfile`)

## 3. Workflow de Git
- **Branch por feature:** Nunca edite na `main`. Crie branches curtas a partir da `main`:
  - `feat/<nome-curto>`, `fix/<nome-curto>`, `chore/<nome-curto>`
- **Commits:** Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`).
- **Proibido:** `git push --force`, merge na `main` ou deletar branches sem autorização.

## 4. Regras de Segurança (Crítico)
- **Comandos destrutivos proibidos sem confirmação:** `docker system prune`, `docker volume rm`, `docker compose down -v`, `rm -rf` fora de diretórios temporários controlados.
- **Credenciais:** Nunca commitar `.env` com segredos reais; use `.env.example`.

## 5. Convenções de Código
### Bash
- Sempre iniciar scripts com `#!/usr/bin/env bash` e `set -euo pipefail`.
- Sempre envolver variáveis em aspas duplas (`"$VAR"`) para evitar word splitting.
- Manter permissão de execução (`chmod +x`) nos scripts executáveis.
- Usar funções pequenas e `local` para variáveis internas.

### Docker
- Fixar versões das imagens base (evitar `:latest` sempre que possível).
- Agrupar comandos `RUN` para reduzir camadas e limpar caches na mesma camada.
- Manter `.dockerignore` atualizado para não copiar lixo (`.git`, `.env`, logs) para o build.

## 6. Papéis dos Agentes
### Orquestrador (Neon)
- Ler `AGENTS.md` e mapear os scripts, Dockerfiles e `compose.yaml` existentes.
- Quebrar o pedido do usuário em demandas pequenas, independentes e ordenadas.
- Propor a lista de demandas e o nome da branch para aprovação antes de delegar.
- Delegar uma subtarefa por vez ao Carbon com arquivos-alvo e critérios de validação.

### Executor (Carbon)
- Implementar estritamente o escopo da subtarefa delegada.
- Rodar os comandos da seção **2. Comandos de Validação** após cada edição.
- Reportar erros de build ou lint ao Neon em vez de contornar com gambiarras.