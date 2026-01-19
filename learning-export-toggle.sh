#!/bin/bash

# Learning Export Hook - Mode Toggle
# Usage: learning-export-toggle.sh [notification|auto-export]

CONFIG_FILE="$HOME/.claude/learning-export-config.json"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "Config file not found: $CONFIG_FILE"
  exit 1
fi

current_mode=$(jq -r '.mode' "$CONFIG_FILE")

if [ -n "$1" ]; then
  # Set specific mode
  new_mode="$1"
  if [ "$new_mode" != "notification" ] && [ "$new_mode" != "auto-export" ]; then
    echo "Invalid mode. Use: notification or auto-export"
    exit 1
  fi
else
  # Toggle mode
  if [ "$current_mode" = "notification" ]; then
    new_mode="auto-export"
  else
    new_mode="notification"
  fi
fi

jq --arg mode "$new_mode" '.mode = $mode' "$CONFIG_FILE" > /tmp/learning-config-tmp.json && mv /tmp/learning-config-tmp.json "$CONFIG_FILE"

echo "Mode switched: $current_mode -> $new_mode"
