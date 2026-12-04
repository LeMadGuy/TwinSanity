#!/usr/bin/env bash

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if Docker and Docker Compose are installed
check_docker() {
  if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker is not installed${NC}"
    return 1
  fi

  if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
    echo -e "${RED}✗ Docker Compose is not installed${NC}"
    return 1
  fi

  return 0
}

# Check if current user belongs to the docker group
check_docker_permissions() {
  local user_groups
  user_groups="$(groups)"
  if [[ " ${user_groups} " != *" docker "* ]]; then
    echo -e "${YELLOW}⚠ Warning: User not in docker group. Commands may require sudo.${NC}"
  fi
}

# Read a variable from .env with fallback default
get_env_value() {
  local key="$1"
  local default="${2:-}"
  local value=""

  if [[ -f ".env" ]]; then
    value="$(grep -E "^${key}=" ".env" | tail -n 1 | cut -d '=' -f 2- || true)"
    value="${value%$'\r'}"
    value="${value%\"}"
    value="${value#\"}"
    value="${value%\'}"
    value="${value#\'}"
  fi

  echo "${value:-${default}}"
}

# Generate .env from .env.example on first run, tuning OLLAMA_NUM_THREAD via nproc
ensure_env_file() {
  local cores=4
  local threads=1

  if [[ ! -f ".env" ]] && [[ -f ".env.example" ]]; then
    cp ".env.example" ".env"
    cores="$(nproc 2>/dev/null || echo 4)"
    if [[ "${cores}" =~ ^[0-9]+$ ]] && (( cores > 1 )); then
      threads=$(( cores - 1 ))
    else
      threads=1
    fi

    if grep -q '^OLLAMA_NUM_THREAD=' ".env"; then
      sed -i "s/^OLLAMA_NUM_THREAD=.*/OLLAMA_NUM_THREAD=${threads}/" ".env"
    else
      echo "OLLAMA_NUM_THREAD=${threads}" >> ".env"
    fi

    echo -e "${GREEN}✓ Created .env from .env.example (OLLAMA_NUM_THREAD=${threads})${NC}"
  fi
}

# Run docker compose with optional GPU override when USE_GPU=true
compose_cmd() {
  local use_gpu
  use_gpu="$(get_env_value "USE_GPU" "false")"

  if [[ "${use_gpu}" == "true" ]] && [[ -f "docker-compose.gpu.yml" ]]; then
    docker compose -f docker-compose.yml -f docker-compose.gpu.yml "$@"
  else
    docker compose -f docker-compose.yml "$@"
  fi
}

# Install Docker and Docker Compose across supported Linux distros
setup_docker() {
  local current_user
  current_user="${USER:-$(id -un)}"

  echo -e "${YELLOW}→ Setting up Docker environment...${NC}"

  if command -v pacman &> /dev/null; then
    echo "Installing Docker and Docker Compose via pacman (Arch Linux)..."
    sudo pacman -S --noconfirm docker docker-compose-plugin || return 1
  elif command -v apt-get &> /dev/null; then
    echo "Installing Docker and Docker Compose via apt-get (Debian/Ubuntu)..."
    sudo apt-get update || return 1
    sudo apt-get install -y docker.io docker-compose-v2 || sudo apt-get install -y docker.io docker-compose-plugin || return 1
  elif command -v dnf &> /dev/null; then
    echo "Installing Docker and Docker Compose via dnf (Fedora/RHEL)..."
    sudo dnf install -y docker docker-compose-plugin || sudo dnf install -y moby-engine docker-compose || return 1
  else
    echo -e "${RED}✗ Unsupported package manager. Supported: pacman (Arch), apt-get (Debian/Ubuntu), dnf (Fedora/RHEL)${NC}"
    echo "Please install Docker and Docker Compose manually for your system"
    return 1
  fi

  echo "Enabling Docker service..."
  sudo systemctl enable --now docker || return 1

  echo "Adding user to docker group..."
  sudo usermod -aG docker "${current_user}" || return 1

  echo -e "${GREEN}✓ Setup completed. Please log out and log back in for group changes to take effect.${NC}"
}

# Pull a single Ollama model inside the running ollama container
pull_model() {
  local model="$1"
  echo -e "${YELLOW}→ Installing LLM (${model})...${NC}"
  if docker exec ollama ollama pull "${model}"; then
    echo -e "${GREEN}✓ LLM (${model}) installed successfully${NC}"
  else
    echo -e "${RED}✗ Failed to install LLM (${model})${NC}"
    return 1
  fi
}

# Pull a list of Ollama models sequentially
pull_models() {
  local model
  for model in "$@"; do
    pull_model "${model}" || return 1
  done
}

# Open the WebUI URL in the available browser
open_browser() {
  local port
  local url
  port="$(get_env_value "WEBUI_PORT" "3000")"
  url="http://localhost:${port}"
  echo -e "${YELLOW}→ Opening ${url} in browser...${NC}"

  if command -v xdg-open &> /dev/null; then
    xdg-open "${url}" >/dev/null 2>&1 &
    echo -e "${GREEN}✓ Browser opened via xdg-open${NC}"
  elif command -v firefox &> /dev/null; then
    firefox "${url}" >/dev/null 2>&1 &
    echo -e "${GREEN}✓ Firefox opened${NC}"
  elif command -v google-chrome &> /dev/null; then
    google-chrome "${url}" >/dev/null 2>&1 &
    echo -e "${GREEN}✓ Chrome opened${NC}"
  elif command -v chromium &> /dev/null; then
    chromium "${url}" >/dev/null 2>&1 &
    echo -e "${GREEN}✓ Chromium opened${NC}"
  else
    echo -e "${RED}✗ No browser found. Please open ${url} manually${NC}"
    return 1
  fi
}

# Submenu for installing, listing, and removing Ollama models
manage_models() {
  local model_choice=""
  local custom_model=""
  local remove_model=""

  while true; do
    echo ""
    echo "─── Model Manager (Ollama) ───"
    echo "1) Perfil Ultra-leve (4-8 GB RAM): phi4-mini, qwen2.5-coder:3b"
    echo "2) Perfil Equilibrado (8-16 GB RAM): qwen2.5:7b, qwen2.5-coder:7b"
    echo "3) Embeddings para RAG local: nomic-embed-text, all-minilm"
    echo "4) Instalar modelo customizado"
    echo "5) Listar modelos instalados"
    echo "6) Remover modelo"
    echo "0) Voltar"
    echo -n "Escolha uma opção (0-6): "
    read -r model_choice || return 0

    case "${model_choice}" in
      1)
        pull_models "phi4-mini" "qwen2.5-coder:3b" || true
        ;;
      2)
        pull_models "qwen2.5:7b" "qwen2.5-coder:7b" || true
        ;;
      3)
        pull_models "nomic-embed-text" "all-minilm" || true
        ;;
      4)
        echo -n "Nome do modelo (ex: llama3.2:3b): "
        read -r custom_model || return 0
        if [[ -z "${custom_model}" ]]; then
          echo -e "${RED}✗ Nome de modelo inválido${NC}"
        else
          pull_model "${custom_model}" || true
        fi
        ;;
      5)
        echo -e "${YELLOW}→ Listing installed models...${NC}"
        docker exec ollama ollama list || echo -e "${RED}✗ Failed to list models${NC}"
        ;;
      6)
        echo -n "Nome do modelo a remover: "
        read -r remove_model || return 0
        if [[ -z "${remove_model}" ]]; then
          echo -e "${RED}✗ Nome de modelo inválido${NC}"
        elif docker exec ollama ollama rm "${remove_model}"; then
          echo -e "${GREEN}✓ Model (${remove_model}) removed${NC}"
        else
          echo -e "${RED}✗ Failed to remove model (${remove_model})${NC}"
        fi
        ;;
      0)
        return 0
        ;;
      *)
        echo -e "${RED}✗ Invalid option (0-6)${NC}"
        ;;
    esac
  done
}

# Start an optional service under its Compose profile
start_profile_service() {
  local profile="$1"
  local service="$2"
  local label="$3"

  ensure_env_file
  echo -e "${YELLOW}→ Starting ${label} (${service}, profile: ${profile})...${NC}"
  if compose_cmd --profile "${profile}" up -d "${service}"; then
    echo -e "${GREEN}✓ ${label} started successfully${NC}"
  else
    echo -e "${RED}✗ Failed to start ${label}${NC}"
    return 1
  fi
}

# Submenu for optional extensions (Voice STT/TTS & MCP proxy)
manage_extensions() {
  local ext_choice=""

  while true; do
    echo ""
    echo "─── Optional Extensions ───"
    echo "1) Start Voice (STT/TTS - speaches, profile: voice)"
    echo "2) Start MCP Proxy (mcpo, profile: mcp)"
    echo "0) Back"
    echo -n "Enter your choice (0-2): "
    read -r ext_choice || return 0

    case "${ext_choice}" in
      1)
        start_profile_service "voice" "speaches" "Voice (STT/TTS)" || true
        ;;
      2)
        start_profile_service "mcp" "mcpo" "MCP Proxy" || true
        ;;
      0)
        return 0
        ;;
      *)
        echo -e "${RED}✗ Invalid option (0-2)${NC}"
        ;;
    esac
  done
}

# Handle each command option
handle_command() {
  local action="${1:-}"
  local -a all_profiles=(--profile search --profile voice --profile mcp)

  case "${action}" in
    1)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Initializing...${NC}"
      if compose_cmd up -d; then
        echo -e "${GREEN}✓ Containers started successfully${NC}"
      else
        echo -e "${RED}✗ Failed to start containers${NC}"
        return 1
      fi
      ;;
    2)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Stopping...${NC}"
      if compose_cmd "${all_profiles[@]}" down; then
        echo -e "${GREEN}✓ Containers stopped successfully${NC}"
      else
        echo -e "${RED}✗ Failed to stop containers${NC}"
        return 1
      fi
      ;;
    3)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Restarting...${NC}"
      if compose_cmd restart; then
        echo -e "${GREEN}✓ Containers restarted successfully${NC}"
      else
        echo -e "${RED}✗ Failed to restart containers${NC}"
        return 1
      fi
      ;;
    4)
      open_browser || return 1
      ;;
    5)
      setup_docker || return 1
      ;;
    6)
      check_docker || return 1
      manage_models || return 1
      ;;
    7)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Installing Web Search...${NC}"
      if compose_cmd --profile search up -d searxng; then
        echo -e "${GREEN}✓ Web Search started successfully${NC}"
      else
        echo -e "${RED}✗ Failed to install Web Search${NC}"
        return 1
      fi

      if ! docker exec searxng grep -qE '^[[:space:]]*-[[:space:]]*json([[:space:]]|$)' /etc/searxng/settings.yml; then
        if docker exec searxng sed -i 's/- html/- html\n  - json/' /etc/searxng/settings.yml; then
          echo -e "${GREEN}✓ Web Search configured successfully${NC}"
        else
          echo -e "${RED}✗ Failed to configure Web Search${NC}"
          return 1
        fi
      else
        echo -e "${GREEN}✓ Web Search JSON format already configured${NC}"
      fi

      if compose_cmd --profile search restart searxng; then
        echo -e "${GREEN}✓ Web Search restarted successfully${NC}"
      else
        echo -e "${RED}✗ Failed to restart Web Search${NC}"
        return 1
      fi
      ;;
    8)
      check_docker || return 1
      manage_extensions || return 1
      ;;
    9)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Checking container status and resources...${NC}"
      compose_cmd "${all_profiles[@]}" ps || return 1
      echo ""
      docker stats --no-stream || return 1
      ;;
    10)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Showing container logs (Ctrl+C to exit)...${NC}"
      compose_cmd "${all_profiles[@]}" logs --tail=50 -f || true
      ;;
    11)
      check_docker || return 1
      ensure_env_file
      echo -e "${YELLOW}→ Updating container images...${NC}"
      if compose_cmd pull && compose_cmd up -d; then
        echo -e "${GREEN}✓ Containers updated successfully${NC}"
      else
        echo -e "${RED}✗ Failed to update containers${NC}"
        return 1
      fi
      ;;
    12)
      echo -e "${YELLOW}→ Exiting...${NC}"
      exit 0
      ;;
    *)
      echo -e "${RED}✗ Invalid command option (1-12)${NC}"
      return 1
      ;;
  esac
}

# Display the menu
show_menu() {
  echo ""
  echo "╔════════════════════════════════════════╗"
  echo "║       TwinSanity Docker Manager        ║"
  echo "╚════════════════════════════════════════╝"
  echo "1) Initialize (start containers)"
  echo "2) Stop (stop containers)"
  echo "3) Restart (restart containers)"
  echo "4) Run (open in browser)"
  echo "5) Setup (install Docker - Arch/Debian/Fedora)"
  echo "6) Manage Models (LLM & RAG)"
  echo "7) Install Web Search"
  echo "8) Optional Extensions (Voice / MCP)"
  echo "9) Status & Recursos"
  echo "10) Logs"
  echo "11) Update"
  echo "12) Exit"
  echo ""
}

# Main loop
main() {
  local choice=""

  if ! check_docker > /dev/null 2>&1; then
    echo -e "${YELLOW}⚠ Warning: Docker is not installed. Use option 5 (Setup) to install it.${NC}"
  else
    check_docker_permissions
  fi

  # Menu loop
  while true; do
    show_menu
    echo -n "Enter your choice (1-12): "
    read -r choice || break

    if handle_command "${choice}"; then
      echo -e "${GREEN}Action completed successfully.${NC}"
    else
      echo -e "${RED}Action failed. Please try again.${NC}"
    fi
  done
}

# Run main function
main
