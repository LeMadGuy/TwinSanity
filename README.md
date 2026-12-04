# TwinSanity

> **Easy Local LLM for Toasters and Potatoes** 🥔🔥

O **TwinSanity** é um ambiente local, modular e simplificado para rodar **LLMs em CPU**, pensado para PCs modestos / sem GPU dedicada ("torradeiras e batatas") — com suporte opcional a GPU, busca web privada, RAG com embeddings, voz local (STT/TTS) e ferramentas via MCP.

Ele combina **Ollama**, **Open WebUI** e serviços opcionais via Docker Compose `profiles`, tudo gerenciado pelo script interativo [`twin.sh`](twin.sh).

---

## Arquitetura e Como Funciona

O projeto é composto pelos seguintes arquivos principais:

- **[`docker-compose.yml`](docker-compose.yml)** — Define os serviços principais (`ollama`, `open-webui`), os serviços opcionais por `profiles` (`search`, `voice`, `mcp`) e os volumes persistentes.
- **[`docker-compose.gpu.yml`](docker-compose.gpu.yml)** — Override opcional para aceleração por GPU (NVIDIA Container Toolkit), ativado automaticamente quando `USE_GPU=true` no `.env`.
- **[`.env.example`](.env.example)** — Modelo de variáveis de ambiente (copiado automaticamente para `.env` na primeira execução do `twin.sh`, com ajuste automático de `OLLAMA_NUM_THREAD` via `nproc`).
- **[`twin.sh`](twin.sh)** — Gerenciador interativo via terminal para setup multi-distro do Docker, controle dos containers, gerenciamento de modelos por perfil de RAM, extensões opcionais e observabilidade.

```
┌────────────────────────────────────────────────────────────────────────┐
│                           Host Linux (127.0.0.1)                       │
│                                                                        │
│  Navegador ──▶ http://localhost:3000 ──▶ ┌──────────────┐              │
│                                          │  open-webui  │              │
│                                          └──────┬───────┘              │
│                        rede interna Docker      │                      │
│          ┌───────────────────────┬──────────────┴───────────┬────────┐ │
│          ▼                       ▼                          ▼        ▼ │
│  ┌──────────────┐        ┌──────────────┐          ┌──────────┐ ┌────┐ │
│  │    ollama    │        │   searxng    │          │ speaches │ │mcpo│ │
│  │ (CPU / GPU*) │        │[prof: search]│          │[p: voice]│ │[mcp] │
│  └──────┬───────┘        └──────┬───────┘          └────┬─────┘ └────┘ │
│  127.0.0.1:11434         127.0.0.1:8888          127.0.0.1:8000  :8001 │
│         ▼                       ▼                       ▼              │
│    ollama_data            searxng_data            speaches_data        │
└────────────────────────────────────────────────────────────────────────┘
```

### Serviços Principais (Perfil Padrão)

Subidos com a opção **1) Initialize** (`docker compose up -d`), com consumo reduzido de RAM e bind exclusivo em `127.0.0.1`:

| Serviço | Imagem padrão | Porta Localhost | Limite RAM padrão | Volume | Função |
| :--- | :--- | :--- | :---: | :--- | :--- |
| **`ollama`** | `ollama/ollama:0.6.5` | `127.0.0.1:11434` → `11434` | `6g` | `ollama_data:/root/.ollama` | Motor de inferência local (com `healthcheck` nativo). |
| **`open-webui`** | `ghcr.io/open-webui/open-webui:v0.5.20` | `127.0.0.1:3000` → `8080` | `1g` | `webui_data:/app/backend/data` | Interface web de chat (aguarda `ollama` saudável; login ativado por padrão e SearXNG pré-configurado). |

### Serviços Opcionais (`profiles`)

Ficam desligados no perfil padrão para poupar memória e só sobem quando ativados:

| Serviço | Profile | Imagem padrão | Porta Localhost | Limite RAM | Volume / Comando |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **`searxng`** | `search` | `searxng/searxng:latest` | `127.0.0.1:8888` → `8080` | `512m` | `searxng_data:/etc/searxng` — busca web privada para o Open WebUI. |
| **`speaches`** | `voice` | `ghcr.io/speaches-ai/speaches:0.7.0-cpu` | `127.0.0.1:8000` → `8000` | `2g` | `speaches_data:/home/ubuntu/.cache/huggingface` — voz local (STT/TTS em CPU). |
| **`mcpo`** | `mcp` | `ghcr.io/open-webui/mcpo:main` | `127.0.0.1:8001` → `8000` | `512m` | Proxy MCP para Open WebUI (`uvx mcp-server-time` por padrão). |

### Otimizações para Hardware Modesto (CPU-only)

Configuradas via [`.env.example`](.env.example) / `.env`:

| Variável | Valor padrão | O que faz |
| :--- | :---: | :--- |
| `OLLAMA_NUM_THREAD` | Auto (`nproc - 1`) | Núcleos de CPU usados pelo Ollama (detectado automaticamente ao criar `.env`). |
| `OLLAMA_NUM_PARALLEL` | `2` | Limite de requisições simultâneas. |
| `OLLAMA_MAX_LOADED_MODELS` | `1` | Mantém apenas **1 modelo carregado na RAM** por vez. |
| `OLLAMA_KEEP_ALIVE` | `5m` | Descarrega o modelo da RAM após 5 minutos sem uso. |
| `OLLAMA_FLASH_ATTENTION` | `1` | Ativa Flash Attention para menor consumo de memória. |
| `OLLAMA_KV_CACHE_TYPE` | `q8_0` | Quantiza o KV cache em 8 bits para economizar RAM no contexto. |
| `OLLAMA_MEM_LIMIT` / `WEBUI_MEM_LIMIT` | `6g` / `1g` | Evita que containers causem travamento por falta de memória (OOM) no host. |

---

## 📋 Pré-requisitos

- **Linux** (**Arch Linux / `pacman`**, **Debian / Ubuntu / `apt-get`** ou **Fedora / RHEL / `dnf`**).
- **Docker** e **Docker Compose** (ou utilize a opção **5) Setup** diretamente no `twin.sh` — o menu inicia normalmente mesmo antes de o Docker estar instalado).
- Recomendado: usuário no grupo `docker` para executar sem `sudo`.

---

## Como Usar (Passo a Passo)

1. **Clone o repositório e entre na pasta:**
   ```bash
   git clone <URL-do-repositorio>
   cd TwinSanity
   ```

2. **Execute o gerenciador:**
   ```bash
   chmod +x twin.sh
   ./twin.sh
   ```

3. **Fluxo recomendado na primeira execução:**
   - *(Se ainda não tiver Docker)* Escolha **5) Setup** para instalar Docker e Docker Compose na sua distro (requer logout/login após adicionar seu usuário ao grupo `docker`).
   - Escolha **1) Initialize** para gerar o arquivo `.env` automaticamente (ajustando `OLLAMA_NUM_THREAD` conforme seus núcleos de CPU) e subir `ollama` e `open-webui`.
   - Escolha **6) Manage Models (LLM & RAG)** e selecione o perfil ideal para a sua RAM (ex.: *Ultra-leve 4–8 GB* ou *Equilibrado 8–16 GB*, além de embeddings para RAG).
   - *(Opcional)* Escolha **7) Install Web Search** para subir o SearXNG com saída JSON configurada de forma idempotente.
   - *(Opcional)* Escolha **8) Optional Extensions (Voice / MCP)** para ativar voz local (`speaches`) ou proxy MCP (`mcpo`).
   - Escolha **4) Run** para abrir o Open WebUI no navegador (`http://localhost:3000` ou a porta definida em `WEBUI_PORT`).

---

## Opções do Menu (`twin.sh`)

```text
╔════════════════════════════════════════╗
║       TwinSanity Docker Manager        ║
╚════════════════════════════════════════╝
1) Initialize (start containers)
2) Stop (stop containers)
3) Restart (restart containers)
4) Run (open in browser)
5) Setup (install Docker - Arch/Debian/Fedora)
6) Manage Models (LLM & RAG)
7) Install Web Search
8) Optional Extensions (Voice / MCP)
9) Status & Recursos
10) Logs
11) Update
12) Exit
```

| Opção | Descrição |
| :---: | :--- |
| **1** | Gera `.env` (se não existir) e inicia os serviços principais (`ollama` e `open-webui`). |
| **2** | Para e remove os containers de todos os profiles (`search`, `voice`, `mcp`) preservando os volumes. |
| **3** | Reinicia os containers ativos. |
| **4** | Abre `http://localhost:${WEBUI_PORT}` via `xdg-open` (com fallback para `firefox`, `google-chrome` ou `chromium`). |
| **5** | Instala Docker + Compose e ativa o serviço automaticamente em distros com `pacman`, `apt-get` ou `dnf`. |
| **6** | Abre o submenu **Model Manager** para instalar perfis por RAM, embeddings RAG, modelos customizados, listar ou remover modelos. |
| **7** | Sobe o `searxng` (`profile: search`), garante `- json` em `/etc/searxng/settings.yml` sem duplicar entradas e reinicia o serviço. |
| **8** | Abre o submenu **Optional Extensions** para iniciar `speaches` (`profile: voice`) e `mcpo` (`profile: mcp`). |
| **9** | Exibe `docker compose ps` (incluindo profiles) e consumo instantâneo de CPU/RAM via `docker stats --no-stream`. |
| **10** | Acompanha os últimos logs dos containers (`logs --tail=50 -f`). |
| **11** | Atualiza as imagens (`pull`) e recria os containers principais (`up -d`). |
| **12** | Encerra o gerenciador. |

---

## Submenu de Modelos e RAG (Opção 6)

| Opção do Submenu | Conteúdo |
| :---: | :--- |
| **1) Perfil Ultra-leve (4-8 GB RAM)** | Baixa `phi4-mini` e `qwen2.5-coder:3b`. |
| **2) Perfil Equilibrado (8-16 GB RAM)** | Baixa `qwen2.5:7b` e `qwen2.5-coder:7b`. |
| **3) Embeddings para RAG local** | Baixa `nomic-embed-text` e `all-minilm` para indexação de documentos/PDFs no Open WebUI. |
| **4) Instalar modelo customizado** | Executa `ollama pull <modelo>` para qualquer modelo da [biblioteca Ollama](https://ollama.com/library). |
| **5) Listar modelos instalados** | Executa `ollama list`. |
| **6) Remover modelo** | Executa `ollama rm <modelo>` para liberar espaço em disco. |

---

## Integração das Extensões no Open WebUI

- **Busca Web (SearXNG — Opção 7):** o `open-webui` já vem pré-configurado com `ENABLE_RAG_WEB_SEARCH=true`, `RAG_WEB_SEARCH_ENGINE=searxng` e `SEARXNG_QUERY_URL=http://searxng:8080/search?q=<query>`. Basta subir o SearXNG pela opção **7** (interface direta opcional em `http://localhost:8888`).
- **Voz Local (`speaches` — Opção 8 → 1):** após iniciar o `speaches`, configure em **Admin Panel → Settings → Audio** no Open WebUI a URL compatível com OpenAI API apontando para `http://speaches:8000/v1` (tanto para STT quanto para TTS).
- **Ferramentas MCP (`mcpo` — Opção 8 → 2):** após iniciar o `mcpo`, adicione a URL `http://mcpo:8000` em **Admin Panel → Settings → Tools** no Open WebUI para expor ferramentas MCP (por padrão `mcp-server-time`, personalizável em [`docker-compose.yml`](docker-compose.yml)).

---

## Override Opcional de GPU

Para máquinas com GPU NVIDIA dedicada e **NVIDIA Container Toolkit** instalado:

1. Edite `.env` e altere `USE_GPU=false` para `USE_GPU=true` (o `twin.sh` aplicará automaticamente [`docker-compose.gpu.yml`](docker-compose.gpu.yml)).
2. Ou execute manualmente:
   ```bash
   docker compose -f docker-compose.yml -f docker-compose.gpu.yml up -d
   ```

Para GPUs AMD ROCm, consulte as notas em [`docker-compose.gpu.yml`](docker-compose.gpu.yml).

---

## Correção de erros

Podem ocorrer alguns erros devido ao docker não estar rodando corretamente, caso aconteça use isso: 

1. **Ativa o docker:**

```bash
sudo systemctl enable --now docker
```

3. **Adicionar seu usuário ao grupo docker:**
```bash
sudo usermod -aG docker "$USER"
```


5. **Aplicar o grupo na sessão atual (ou faça logout/login):**
```bash
newgrp docker
```

7. **Confirmar que funcionou:**
```bash
docker ps
```

---
