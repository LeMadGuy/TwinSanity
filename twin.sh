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

# Open the WebUI URL in the available browser
open_browser() {
  local url="http://localhost:3000"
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

# Handle each command option
handle_command() {
  local action="${1:-}"
  local current_user
  local model
  local -a default_models=(
    "qwen2.5:7b"
    "qwen2.5-coder:7b"
    "qwen2.5-coder:3b"
    "phi4-mini"
  )

  case "${action}" in
    1)
      check_docker || return 1
      echo -e "${YELLOW}→ Initializing...${NC}"
      if docker compose up -d; then
        echo -e "${GREEN}✓ Containers started successfully${NC}"
      else
        echo -e "${RED}✗ Failed to start containers${NC}"
        return 1
      fi
      ;;
    2)
      check_docker || return 1
      echo -e "${YELLOW}→ Stopping...${NC}"
      if docker compose down; then
        echo -e "${GREEN}✓ Containers stopped successfully${NC}"
      else
        echo -e "${RED}✗ Failed to stop containers${NC}"
        return 1
      fi
      ;;
    3)
      check_docker || return 1
      echo -e "${YELLOW}→ Restarting...${NC}"
      if docker compose restart; then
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
      echo -e "${YELLOW}→ Setting up Docker environment...${NC}"

      if ! command -v pacman &> /dev/null; then
        echo -e "${RED}✗ This setup script only supports Arch Linux (pacman)${NC}"
        echo "Please install Docker and Docker Compose manually for your system"
        return 1
      fi

      current_user="${USER:-$(id -un)}"

      echo "Installing Docker and Docker Compose..."
      sudo pacman -S --noconfirm docker docker-compose-plugin || return 1

      echo "Enabling Docker service..."
      sudo systemctl enable --now docker || return 1

      echo "Adding user to docker group..."
      sudo usermod -aG docker "${current_user}" || return 1

      echo -e "${GREEN}✓ Setup completed. Please log out and log back in for group changes to take effect.${NC}"
      ;;
    6)
      check_docker || return 1
      for model in "${default_models[@]}"; do
        pull_model "${model}" || return 1
      done
      ;;
    7)
      check_docker || return 1
      echo -e "${YELLOW}→ Installing Web Search...${NC}"
      if docker compose up -d searxng; then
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

      if docker compose restart searxng; then
        echo -e "${GREEN}✓ Web Search restarted successfully${NC}"
      else
        echo -e "${RED}✗ Failed to restart Web Search${NC}"
        return 1
      fi
      ;;
    8)
      echo -e "${YELLOW}→ Exiting...${NC}"
      exit 0
      ;;
    *)
      echo -e "${RED}✗ Invalid command option (1-8)${NC}"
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
  echo "5) Setup (install Docker - Arch Linux only)"
  echo "6) Install LLM"
  echo "7) Install Web Search"
  echo "8) Exit"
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
    echo -n "Enter your choice (1-8): "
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
