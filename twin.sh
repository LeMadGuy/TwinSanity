#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if Docker is installed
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

# Check if user is in docker group
check_docker_permissions() {
  if ! groups | grep -q docker; then
    echo -e "${YELLOW}⚠ Warning: User not in docker group. Commands may require sudo.${NC}"
  fi
}

# Handle each command option
handle_command() {
  case $1 in 
    1)
      # Initialize action
      echo -e "${YELLOW}→ Initializing...${NC}"
      if docker compose up -d; then
        echo -e "${GREEN}✓ Containers started successfully${NC}"
      else
        echo -e "${RED}✗ Failed to start containers${NC}"
        return 1
      fi
      ;;
    2)
      # Stop action
      echo -e "${YELLOW}→ Stopping...${NC}"
      if docker compose down; then
        echo -e "${GREEN}✓ Containers stopped successfully${NC}"
      else
        echo -e "${RED}✗ Failed to stop containers${NC}"
        return 1
      fi
      ;;
    3)
      # Restart action
      echo -e "${YELLOW}→ Restarting...${NC}"
      if docker compose restart; then
        echo -e "${GREEN}✓ Containers restarted successfully${NC}"
      else
        echo -e "${RED}✗ Failed to restart containers${NC}"
        return 1
      fi
      ;;
    4)
      # Run action - open in browser
      echo -e "${YELLOW}→ Opening localhost:3000 in browser...${NC}"
      if command -v firefox &> /dev/null; then
        firefox localhost:3000 &
        echo -e "${GREEN}✓ Firefox opened${NC}"
      elif command -v google-chrome &> /dev/null; then
        google-chrome localhost:3000 &
        echo -e "${GREEN}✓ Chrome opened${NC}"
      elif command -v chromium &> /dev/null; then
        chromium localhost:3000 &
        echo -e "${GREEN}✓ Chromium opened${NC}"
      else
        echo -e "${RED}✗ No browser found. Please open http://localhost:3000 manually${NC}"
        return 1
      fi
      ;;
    5) 
      # Setup action
      echo -e "${YELLOW}→ Setting up Docker environment...${NC}"
      
      if ! command -v pacman &> /dev/null; then
        echo -e "${RED}✗ This setup script only supports Arch Linux (pacman)${NC}"
        echo "Please install Docker and Docker Compose manually for your system"
        return 1
      fi
      
      echo "Installing Docker and Docker Compose..."
      sudo pacman -S --noconfirm docker docker-compose-plugin
      
      echo "Enabling Docker service..."
      sudo systemctl enable --now docker
      
      echo "Adding user to docker group..."
      sudo usermod -aG docker "$USER"
      
      echo -e "${GREEN}✓ Setup completed. Please log out and log back in for group changes to take effect.${NC}"
      ;;
    6)
      # Install LLM action

      # qwen 2.5: 7b
      echo -e "${YELLOW}→ Installing LLM...${NC}"
      if docker exec ollama ollama pull qwen2.5:7b; then
        echo -e "${GREEN}✓ LLM installed successfully${NC}"
      else  
        echo -e "${RED}✗ Failed to install LLM${NC}"
        return 1
      fi

      # qwen 2.5 coder: 7b
      echo -e "${YELLOW}→ Installing LLM...${NC}"
      if docker exec ollama ollama pull qwen2.5-coder:7b; then
        echo -e "${GREEN}✓ LLM installed successfully${NC}"
      else  
        echo -e "${RED}✗ Failed to install LLM${NC}"
        return 1
      fi
      
      # qwen 2.5 coder: 3b (lower VRAM option)
      echo -e "${YELLOW}→ Installing LLM...${NC}"
      if docker exec ollama ollama pull qwen2.5-coder:3b; then
        echo -e "${GREEN}✓ LLM installed successfully${NC}"
      else  
        echo -e "${RED}✗ Failed to install LLM${NC}"
        return 1
      fi

      # phi4-mini: 3b (lower VRAM option)
      echo -e "${YELLOW}→ Installing LLM...${NC}"
      if docker exec ollama ollama pull phi4-mini; then  
        echo -e "${GREEN}✓ LLM installed successfully${NC}"
      else  
        echo -e "${RED}✗ Failed to install LLM${NC}"
        return 1
      fi    
      ;;
    7)
      # Install Web Search action
      echo -e "${YELLOW}→ Installing Web Search...${NC}"
      if docker compose up -d searxng; then
        echo -e "${GREEN}✓ Web Search installed successfully${NC}"
      else
        echo -e "${RED}✗ Failed to install Web Search${NC}"
        return 1
      fi

      if docker exec searxng sed -i 's/- html/- html\n  - json/' /etc/searxng/settings.yml; then
        echo -e "${GREEN}✓ Web Search configured successfully${NC}"
      else
        echo -e "${RED}✗ Failed to configure Web Search${NC}"
        return 1
      fi

      if docker compose restart searxng; then
        echo -e "${GREEN}✓ Web Search restarted successfully${NC}"
      else
        echo -e "${RED}✗ Failed to restart Web Search${NC}"
        return 1
      fi
      ;;
    8)
      # Exit action
      echo -e "${YELLOW}→ Exiting...${NC}"
      exit 0
      ;;
    *)
      echo -e "${RED}✗ Invalid command option (1-7)${NC}"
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
  # Check prerequisites
  if ! check_docker; then
    echo -e "${RED}Docker is required to run this script${NC}"
    exit 1
  fi
  
  check_docker_permissions
  
  # Menu loop
  while true; do
    show_menu
    echo -n "Enter your choice (1-7): "
    read -r choice
    
    if handle_command "$choice"; then
      echo -e "${GREEN}Action completed successfully.${NC}"
    else
      echo -e "${RED}Action failed. Please try again.${NC}"
    fi
  done
}

# Run main function
main