#!/bin/bash



command_option=$1

# Handle each command option
handle_command() {
  case $1 in 
    0)
      # Quit action
      echo "Quiting..."
      break
      ;;
    1)
      # Initialize action
      echo "Initializing..."
      docker compose up -d
      ;;
    2)
      # Stop action
      echo "Stopping..."
      docker compose down
      ;;
    3)
      # Restart action
      echo "Restarting..."
      docker compose restart
      ;;
    4)
      # Restart action
      echo "Running..."
      firefox localhost:3000
      ;;
    5)
      # Exit action
      echo "Quiting..."
      exit 0
      ;;
    *)
      echo "Invalid command option. (i, p, r, s)"
      exit 1
      ;;
  esac
}

# Display the menu and get user input
echo "Menu:"
echo "1) Initialize"
echo "2) Stop"
echo "3) Restart"
echo "4) Run"
echo "5) Exit"
echo -n "Enter your choice: "
read choice

# Execute the chosen command option
handle_command "$choice"


echo "Action completed."