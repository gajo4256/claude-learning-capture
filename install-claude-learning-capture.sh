#!/bin/bash

# Claude Learning Capture - Installation Script
# Configures the learning capture hook for Claude Code

set -euo pipefail

echo ""
echo "============================================"
echo "  Claude Learning Capture Setup"
echo "============================================"
echo ""
echo "This hook detects learning/explanation content"
echo "in your Claude Code sessions and helps you save it."
echo ""
echo "Choose your preferred mode:"
echo ""
echo "  1) Auto-export (recommended)"
echo "     Automatically saves learning sessions as Markdown"
echo "     and notifies you where the file was saved."
echo ""
echo "  2) Notification only"
echo "     Shows a macOS notification when learning content"
echo "     is detected. You decide whether to export."
echo ""
read -p "Enter choice [1/2] (default: 1): " choice

case $choice in
  2) MODE="notification" ;;
  *) MODE="auto-export" ;;
esac

echo ""
read -p "Export directory [~/claude_learning]: " EXPORT_DIR
EXPORT_DIR=${EXPORT_DIR:-~/claude_learning}

echo ""
read -p "Minimum pattern score to trigger (default: 3): " MIN_SCORE
MIN_SCORE=${MIN_SCORE:-3}

# Validate MIN_SCORE is a number
if ! [[ "$MIN_SCORE" =~ ^[0-9]+$ ]]; then
  echo "Invalid score, using default: 3"
  MIN_SCORE=3
fi

# Create config file
CONFIG_FILE="$HOME/.claude/claude-learning-capture-config.json"
cat > "$CONFIG_FILE" << EOF
{
  "mode": "$MODE",
  "export_dir": "$EXPORT_DIR",
  "min_score": $MIN_SCORE,
  "patterns": [
    "let me explain",
    "here's how",
    "this works by",
    "the reason is",
    "for example",
    "conceptually",
    "under the hood",
    "behind the scenes",
    "can you explain",
    "how does.*work",
    "what is the difference",
    "why does",
    "teach me"
  ]
}
EOF

echo ""
echo "Config saved to: $CONFIG_FILE"

# Make hook script executable
HOOK_SCRIPT="$HOME/.claude/hooks/claude-learning-capture.sh"
if [ -f "$HOOK_SCRIPT" ]; then
  chmod +x "$HOOK_SCRIPT"
  echo "Hook script marked executable: $HOOK_SCRIPT"
else
  echo "WARNING: Hook script not found at $HOOK_SCRIPT"
  echo "Please ensure claude-learning-capture.sh exists in ~/.claude/hooks/"
fi

# Update settings.json
SETTINGS_FILE="$HOME/.claude/settings.json"
TEMP_FILE=$(mktemp)

if [ -f "$SETTINGS_FILE" ]; then
  # Merge with existing settings using jq
  # Check if hooks.SessionEnd already exists
  has_hooks=$(jq 'has("hooks")' "$SETTINGS_FILE")

  if [ "$has_hooks" = "true" ]; then
    has_session_end=$(jq '.hooks | has("SessionEnd")' "$SETTINGS_FILE")
    if [ "$has_session_end" = "true" ]; then
      echo ""
      echo "NOTE: SessionEnd hook already exists in settings.json"
      echo "Please manually add the learning-export hook if needed."
      echo ""
      echo "Add this to your hooks.SessionEnd array:"
      echo '  {"hooks": [{"type": "command", "command": "~/.claude/hooks/claude-learning-capture.sh"}]}'
    else
      # Add SessionEnd to existing hooks
      jq '.hooks.SessionEnd = [{"hooks": [{"type": "command", "command": "~/.claude/hooks/claude-learning-capture.sh"}]}]' "$SETTINGS_FILE" > "$TEMP_FILE" && mv "$TEMP_FILE" "$SETTINGS_FILE"
      echo "Added SessionEnd hook to existing settings."
    fi
  else
    # Add hooks section
    jq '. + {"hooks": {"SessionEnd": [{"hooks": [{"type": "command", "command": "~/.claude/hooks/claude-learning-capture.sh"}]}]}}' "$SETTINGS_FILE" > "$TEMP_FILE" && mv "$TEMP_FILE" "$SETTINGS_FILE"
    echo "Added hooks section to settings."
  fi
else
  # Create new settings file
  cat > "$SETTINGS_FILE" << 'EOF'
{
  "hooks": {
    "SessionEnd": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/claude-learning-capture.sh"
          }
        ]
      }
    ]
  }
}
EOF
  echo "Created new settings.json with hook configuration."
fi

# Create export directory if using auto-export
if [ "$MODE" = "auto-export" ]; then
  expanded_dir="${EXPORT_DIR/#\~/$HOME}"
  mkdir -p "$expanded_dir"
  echo "Created export directory: $expanded_dir"
fi

echo ""
echo "============================================"
echo "  Installation Complete!"
echo "============================================"
echo ""
echo "  Mode:        $MODE"
echo "  Export dir:  $EXPORT_DIR"
echo "  Min score:   $MIN_SCORE"
echo ""
echo "To change settings later, edit:"
echo "  $CONFIG_FILE"
echo ""
echo "The hook will trigger when you exit Claude Code"
echo "sessions that contain learning/explanation content."
echo ""
