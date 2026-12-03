# TwinSanity

> **Easy Local LLM for Toasters and Potatoes** 🥔🔥

O **TwinSanity** é um ambiente simplificado para rodar **LLMs localmente usando apenas CPU**, pensado especialmente para PCs de baixo custo / sem GPU dedicada ("torradeiras e batatas").

Ele combina **Ollama** (motor de inferência), **Open WebUI** (interface web de chat) e **SearXNG** (busca web privada local) via Docker Compose, tudo gerenciado por um menu interativo em Shell Script ([`twin.sh`](twin.sh)).

---

## Arquitetura e Como Funciona

O projeto é composto por dois arquivos principais:

- **[`docker-compose.yml`](docker-compose.yml)** — Define e orquestra os três serviços em containers e seus volumes persistentes.
- **[`twin.sh`](twin.sh)** — Gerenciador interativo via terminal para instalar o Docker (Arch Linux), controlar os containers, baixar modelos de IA e configurar a busca na web.

```
┌─────────────────────────────────────────────────────────────┐
│                        Host Linux                           │
│                                                             │
│  Navegador ──▶ http://localhost:3000 ──▶ ┌──────────────┐   │
│                                          │  open-webui  │   │
│                                          └──────┬───────┘   │
│                                    rede interna │           │
│                              ┌──────────────────┴────────┐  │
│                              ▼                           ▼  │
│                    ┌──────────────────┐        ┌──────────┐ │
│  localhost:11434 ──▶│      ollama      │        │ searxng  │◀── localhost:8888
│                    │  (CPU-only LLM)  │        │ (Search) │ │
│                    └────────┬─────────┘        └────┬─────┘ │
│                             ▼                       ▼       │
│                       ollama_data             searxng_data  │
└─────────────────────────────────────────────────────────────┘
```

### Serviços (`docker-compose.yml`)

| Serviço | Imagem | Porta (Host → Container) | Volume | Função |
| :--- | :--- | :--- | :--- | :--- |
| **`ollama`** | `ollama/ollama:latest` | `11434` → `11434` | `ollama_data:/root/.ollama` | Motor de inferência local para executar os modelos LLM em CPU. |
| **`open-webui`** | `ghcr.io/open-webui/open-webui:main` | `3000` → `8080` | `webui_data:/app/backend/data` | Interface web (estilo ChatGPT) conectada ao Ollama via `http://ollama:11434`, com autenticação ativada (`WEBUI_AUTH=true`). |
| **`searxng`** | `searxng/searxng:latest` | `8888` → `8080` | `searxng_data:/etc/searxng` | Metabuscador local privado usado para dar acesso à pesquisa na web aos modelos. |

Todos os serviços utilizam `restart: unless-stopped`, garantindo que voltem a subir automaticamente caso o Docker seja reiniciado (exceto quando parados manualmente).

### Otimizações para Hardware Modesto (CPU-only)

No serviço `ollama` do [`docker-compose.yml`](docker-compose.yml), o ambiente já vem pré-configurado para economizar memória RAM e evitar travamentos em máquinas sem GPU:

| Variável | Valor padrão | O que faz |
| :--- | :---: | :--- |
| `OLLAMA_NUM_THREAD` | `4` | Quantidade de threads/núcleos de CPU usados na inferência. Ajuste conforme o seu processador. |
| `OLLAMA_NUM_PARALLEL` | `2` | Limite de requisições processadas em paralelo. |
| `OLLAMA_MAX_LOADED_MODELS` | `1` | Mantém apenas **1 modelo carregado na RAM por vez**. |
| `OLLAMA_KEEP_ALIVE` | `5m` | Descarrega o modelo da memória automaticamente após 5 minutos de inatividade. |

### Volumes Persistentes

Mesmo ao parar os containers (`docker compose down`), seus dados são preservados nos volumes gerenciados pelo Docker:

- **`ollama_data`**: modelos baixados pelo Ollama.
- **`webui_data`**: contas de usuário, histórico de conversas e configurações do Open WebUI.
- **`searxng_data`**: arquivos de configuração do SearXNG (incluindo o suporte a saída JSON).

---

## Pré-requisitos

- **Linux** com **Docker** e **Docker Compose** (`docker compose` ou `docker-compose`).
- A opção automática de setup do Docker (`5) Setup`) é **exclusiva para Arch Linux e derivadas** (usa `pacman`). Em outras distros, basta instalar o Docker manualmente e usar normalmente todas as demais opções do `twin.sh`.
- Recomendado: usuário adicionado ao grupo `docker` para rodar os comandos sem `sudo`.

---

## Como Usar (Passo a Passo)

1. **Clone o repositório e entre na pasta:**
   ```bash
   git clone <URL-do-repositorio>
   cd TwinSanity
   ```

2. **Dê permissão de execução ao script (se necessário) e execute-o:**
   ```bash
   chmod +x twin.sh
   ./twin.sh
   ```

   Ao iniciar, o `twin.sh` verifica automaticamente se o Docker e o Docker Compose estão instalados e avisa caso o seu usuário não esteja no grupo `docker`.

3. **Fluxo recomendado na primeira execução:**
   - *(Somente Arch Linux, se ainda não tiver Docker)* Instale o Docker com `sudo pacman -S docker docker-compose-plugin` ou usando a opção **5) Setup** (requer logout/login após adicionar o usuário ao grupo `docker`).
   - Escolha **1) Initialize** para baixar as imagens e subir os containers.
   - Escolha **6) Install LLM** para baixar os modelos padrão no Ollama.
   - *(Opcional)* Escolha **7) Install Web Search** para subir e configurar o SearXNG com resposta em JSON.
   - Escolha **4) Run** (ou acesse `http://localhost:3000` manualmente) para abrir o Open WebUI, criar sua conta local e começar a conversar.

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
5) Setup (install Docker - Arch Linux only)
6) Install LLM
7) Install Web Search
8) Exit
```

| Opção | Comando / Ação executada | Descrição |
| :---: | :--- | :--- |
| **1** | `docker compose up -d` | Inicializa todos os containers (`ollama`, `open-webui` e `searxng`) em segundo plano. |
| **2** | `docker compose down` | Para e remove os containers (os volumes de dados permanecem intactos). |
| **3** | `docker compose restart` | Reinicia todos os containers em execução. |
| **4** | `firefox` / `google-chrome` / `chromium` | Abre `http://localhost:3000` automaticamente no primeiro navegador encontrado no sistema. |
| **5** | `pacman -S docker docker-compose-plugin` + `systemctl` + `usermod` | *(Apenas Arch Linux)* Instala o Docker e o plugin Compose, ativa o serviço e adiciona seu usuário ao grupo `docker`. |
| **6** | `docker exec ollama ollama pull ...` | Baixa o pacote padrão de modelos leves para o container `ollama`. |
| **7** | `docker compose up -d searxng` + `sed` + `restart` | Inicia o SearXNG, habilita o formato `json` em `/etc/searxng/settings.yml` e reinicia o serviço para integração com o Open WebUI. |
| **8** | `exit 0` | Encerra o gerenciador. |

---

## Modelos Instalados por Padrão (Opção 6)

Ao executar a opção **6) Install LLM**, o script baixa quatro modelos pensados para rodar bem em máquinas modestas:

| Modelo | Perfil | Indicação |
| :--- | :--- | :--- |
| `qwen2.5:7b` | Uso geral (7B) | Conversação geral, resumos e raciocínio com bom equilíbrio. |
| `qwen2.5-coder:7b` | Código (7B) | Auxílio em programação, debugging e refatoração. |
| `qwen2.5-coder:3b` | Código leve (3B) | Alternativa mais rápida e com menor consumo de RAM para programação. |
| `phi4-mini` | Uso geral leve (~3.8B) | Modelo compacto da Microsoft ideal para máquinas com pouca RAM. |

### Baixando outros modelos

Você pode baixar qualquer modelo disponível na [biblioteca do Ollama](https://ollama.com/library) diretamente pelo terminal (com o container `ollama` rodando):

```bash
docker exec ollama ollama pull <nome-do-modelo>
```

Ou adicioná-lo diretamente no bloco da opção `6)` dentro de [`twin.sh`](twin.sh).

---

## Integrando a Busca Web (SearXNG) no Open WebUI

A opção **7) Install Web Search** já habilita o formato `- json` no arquivo `/etc/searxng/settings.yml` do container `searxng`, que é exigido pelo Open WebUI.

Para ativar a busca na interface:
1. Acesse o Open WebUI em `http://localhost:3000`.
2. Vá em **Admin Panel → Settings → Web Search**.
3. Ative **Enable Web Search**, selecione **SearXNG** como mecanismo de busca e configure a URL interna do Docker:
   ```text
   http://searxng:8080/search?q=<query>
   ```
4. Salve as alterações. O SearXNG também pode ser acessado diretamente pelo navegador em `http://localhost:8888`.

---

## Personalização

- **Ajustar núcleos de CPU / memória:** edite as variáveis `OLLAMA_NUM_THREAD`, `OLLAMA_NUM_PARALLEL`, `OLLAMA_MAX_LOADED_MODELS` e `OLLAMA_KEEP_ALIVE` em [`docker-compose.yml`](docker-compose.yml) e execute a opção **1) Initialize** novamente para recriar o container com as novas configurações.
- **Desativar tela de login no Open WebUI:** altere `WEBUI_AUTH=true` para `WEBUI_AUTH=false` em [`docker-compose.yml`](docker-compose.yml).
- **Nota sobre a opção 5 (Setup):** como o `twin.sh` verifica se o Docker já existe logo no início (`check_docker`), caso você ainda não tenha o Docker instalado no Arch Linux, instale-o primeiro ou ajuste a verificação antes de rodar a opção `5`.
