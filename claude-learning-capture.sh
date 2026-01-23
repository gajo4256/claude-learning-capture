#!/bin/bash

# Claude Learning Capture - SessionEnd Hook for Claude Code
# Detects learning/explanation content and prompts to export or auto-exports
# Version: 1.1.0

# IMPORTANT: Do not use 'set -e' as we want graceful failures
set -uo pipefail

#######################################
# DEBUG MODE
# Set to "true" to enable logging, "false" to disable
# Log file: ~/.claude/hooks/claude-learning-capture-debug.log
#######################################
DEBUG="true"
DEBUG_LOG="$HOME/.claude/hooks/claude-learning-capture-debug.log"

debug_log() {
  if [ "$DEBUG" = "true" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$DEBUG_LOG"
  fi
}

debug_log "=== Hook triggered ==="

#######################################
# DEFENSIVE CHECKS
#######################################

# Check if jq is installed (required for JSON parsing)
if ! command -v jq &> /dev/null; then
  # Fail silently - don't break session exit
  exit 0
fi

# Read input from stdin (JSON from Claude Code)
input=$(cat 2>/dev/null) || exit 0

debug_log "Raw input: $input"
# Also dump all available keys
all_keys=$(echo "$input" | jq -r 'keys | join(", ")' 2>/dev/null || echo "failed to parse keys")
debug_log "Available keys: $all_keys"

# Validate we got input
if [ -z "$input" ]; then
  debug_log "No input received, exiting"
  exit 0
fi

# Parse input with fallbacks
session_id=$(echo "$input" | jq -r '.session_id // "unknown"' 2>/dev/null) || session_id="unknown"
transcript_path=$(echo "$input" | jq -r '.transcript_path // ""' 2>/dev/null) || transcript_path=""
reason=$(echo "$input" | jq -r '.reason // "unknown"' 2>/dev/null) || reason="unknown"

debug_log "Parsed - session_id: $session_id, transcript_path: $transcript_path, reason: $reason"

# Load config
CONFIG_FILE="$HOME/.claude/claude-learning-capture-config.json"
if [ -f "$CONFIG_FILE" ]; then
  MODE=$(jq -r '.mode // "notification"' "$CONFIG_FILE")
  EXPORT_DIR=$(jq -r '.export_dir // "~/claude_learning"' "$CONFIG_FILE")
  MIN_SCORE=$(jq -r '.min_score // 3' "$CONFIG_FILE")
  # Check if pattern_groups exists in config
  HAS_PATTERN_GROUPS=$(jq -r 'has("pattern_groups")' "$CONFIG_FILE")
else
  MODE="notification"
  EXPORT_DIR="~/claude_learning"
  MIN_SCORE=3
  HAS_PATTERN_GROUPS="false"
fi

# Expand tilde in export dir
EXPORT_DIR="${EXPORT_DIR/#\~/$HOME}"

# Fallback directory if primary is not writable
FALLBACK_EXPORT_DIR="$HOME/.claude/exports"

# Function to check for learning patterns in transcript
check_learning_content() {
  local transcript_file="$1"
  local score=0

  # Check if transcript file exists
  if [ ! -f "$transcript_file" ]; then
    echo 0
    return
  fi

  # Extract all message content from the transcript (JSONL format)
  # Content can be either a string or an array of objects with .text fields
  local content
  content=$(jq -rs '
    [.[] | .message?.content // null |
      if type == "string" then .
      elif type == "array" then [.[] | .text // .thinking // empty] | join(" ")
      else ""
      end
    ] | join(" ")
  ' "$transcript_file" 2>/dev/null || echo "")

  # HIGH PRIORITY: Explicit learning mode commands (instant trigger)
  if [[ "$content" =~ /output-style[[:space:]]+(explanatory|learning) ]]; then
    echo 10
    return
  fi

  # Pattern matching (case-insensitive approach using lowercase conversion)
  local content_lower
  content_lower=$(echo "$content" | tr '[:upper:]' '[:lower:]')

  # Use patterns from config if available
  if [ "$HAS_PATTERN_GROUPS" = "true" ] && [ -f "$CONFIG_FILE" ]; then
    debug_log "Using patterns from config file"

    # Get all pattern group names
    local groups
    groups=$(jq -r '.pattern_groups | keys[]' "$CONFIG_FILE" 2>/dev/null)

    # Iterate through each pattern group
    while IFS= read -r group; do
      # Check if group is enabled
      local enabled
      enabled=$(jq -r ".pattern_groups.\"$group\".enabled // false" "$CONFIG_FILE")

      if [ "$enabled" = "true" ]; then
        local weight
        weight=$(jq -r ".pattern_groups.\"$group\".weight // 1" "$CONFIG_FILE")

        # Get all patterns in this group
        local patterns
        patterns=$(jq -r ".pattern_groups.\"$group\".patterns[]" "$CONFIG_FILE" 2>/dev/null)

        # Check each pattern
        while IFS= read -r pattern; do
          if [ -n "$pattern" ]; then
            # Replace spaces with regex space pattern for matching
            local pattern_regex
            pattern_regex=$(echo "$pattern" | sed 's/ /\\ /g')

            if [[ "$content_lower" =~ $pattern_regex ]]; then
              ((score += weight)) || true
              debug_log "Matched pattern '$pattern' in group '$group' (weight: $weight, new score: $score)"
            fi
          fi
        done <<< "$patterns"
      else
        debug_log "Pattern group '$group' is disabled"
      fi
    done <<< "$groups"
  else
    # Fallback to hardcoded patterns (backwards compatibility)
    debug_log "Using hardcoded patterns (no pattern_groups in config)"

    # Explanation indicators
    [[ "$content_lower" =~ let\ me\ explain ]] && ((score++)) || true
    [[ "$content_lower" =~ i\'ll\ explain ]] && ((score++)) || true
    [[ "$content_lower" =~ here\'s\ how ]] && ((score++)) || true
    [[ "$content_lower" =~ this\ works\ by ]] && ((score++)) || true
    [[ "$content_lower" =~ how\ it\ works ]] && ((score++)) || true
    [[ "$content_lower" =~ the\ reason\ is ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ python ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ typescript ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ javascript ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ kotlin ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ rust ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ go ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ java ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ swift ]] && ((score++)) || true
    [[ "$content_lower" =~ in\ c\+\+ ]] && ((score++)) || true
    [[ "$content_lower" =~ the\ difference\ between ]] && ((score++)) || true
    [[ "$content_lower" =~ what\ is\ a ]] && ((score++)) || true

    # Teaching patterns
    [[ "$content_lower" =~ for\ example ]] && ((score++)) || true
    [[ "$content_lower" =~ basic\ example ]] && ((score++)) || true
    [[ "$content_lower" =~ simple\ example ]] && ((score++)) || true
    [[ "$content_lower" =~ here\'s\ a ]] && ((score++)) || true
    [[ "$content_lower" =~ think\ of\ it\ like ]] && ((score++)) || true
    [[ "$content_lower" =~ conceptually ]] && ((score++)) || true
    [[ "$content_lower" =~ under\ the\ hood ]] && ((score++)) || true
    [[ "$content_lower" =~ behind\ the\ scenes ]] && ((score++)) || true
    [[ "$content_lower" =~ fundamentally ]] && ((score++)) || true
    [[ "$content_lower" =~ key\ concept ]] && ((score++)) || true

    # User learning requests
    [[ "$content_lower" =~ can\ you\ explain ]] && ((score++)) || true
    [[ "$content_lower" =~ how\ does.*work ]] && ((score++)) || true
    [[ "$content_lower" =~ what\ is\ the\ difference ]] && ((score++)) || true
    [[ "$content_lower" =~ why\ does ]] && ((score++)) || true
    [[ "$content_lower" =~ teach\ me ]] && ((score++)) || true
    [[ "$content_lower" =~ walk\ me\ through ]] && ((score++)) || true
  fi

  echo $score
}

# Function to convert transcript to markdown
convert_to_markdown() {
  local transcript_file="$1"
  local output_file="$2"

  {
    echo "# Claude Learning Session"
    echo ""
    echo "> Exported: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "> Session ID: $session_id"
    echo "> Exit Reason: $reason"
    echo ""
    echo "---"
    echo ""

    # Parse JSONL transcript and format as markdown
    while IFS= read -r line; do
      local msg_type content_raw content
      msg_type=$(echo "$line" | jq -r '.type // ""')

      # Only process user and assistant message types
      if [ "$msg_type" = "user" ]; then
        content_raw=$(echo "$line" | jq -r '.message?.content // ""')
        # User content is typically a string
        if [ -n "$content_raw" ] && [ "$content_raw" != "null" ]; then
          # Skip meta messages (local commands, etc.)
          if [[ "$content_raw" != *"<local-command"* ]] && [[ "$content_raw" != *"<command-name>"* ]]; then
            echo "## User"
            echo ""
            echo "$content_raw"
            echo ""
            echo "---"
            echo ""
          fi
        fi
      elif [ "$msg_type" = "assistant" ]; then
        # Assistant content is an array - extract text fields only
        content=$(echo "$line" | jq -r '
          .message?.content // [] |
          if type == "array" then
            [.[] | select(.type == "text") | .text] | join("\n\n")
          elif type == "string" then
            .
          else
            ""
          end
        ')
        if [ -n "$content" ] && [ "$content" != "null" ] && [ "$content" != "" ]; then
          echo "## Assistant"
          echo ""
          echo "$content"
          echo ""
          echo "---"
          echo ""
        fi
      fi
    done < "$transcript_file"
  } > "$output_file"
}

# Main logic
if [ -z "$transcript_path" ] || [ "$transcript_path" = "null" ]; then
  debug_log "No transcript_path available, exiting"
  exit 0
fi

debug_log "Checking learning content in: $transcript_path"
score=$(check_learning_content "$transcript_path")
debug_log "Learning score: $score (min required: $MIN_SCORE)"

if [ "$score" -ge "$MIN_SCORE" ]; then
  debug_log "Score threshold met, triggering action (mode: $MODE)"
  timestamp=$(date +%Y%m%d_%H%M%S)

  if [ "$MODE" = "auto-export" ]; then
    # Mode D: Auto-export as Markdown
    # Try primary export dir, fallback if not writable
    if ! mkdir -p "$EXPORT_DIR" 2>/dev/null; then
      EXPORT_DIR="$FALLBACK_EXPORT_DIR"
      mkdir -p "$EXPORT_DIR" 2>/dev/null || {
        # Last resort: use /tmp
        EXPORT_DIR="/tmp/claude_learning"
        mkdir -p "$EXPORT_DIR"
      }
    fi

    # Verify directory is writable
    if [ ! -w "$EXPORT_DIR" ]; then
      EXPORT_DIR="/tmp/claude_learning"
      mkdir -p "$EXPORT_DIR"
    fi

    export_file="$EXPORT_DIR/learning_${timestamp}.md"

    # Convert transcript to readable Markdown
    if ! convert_to_markdown "$transcript_path" "$export_file"; then
      # Conversion failed, notify user
      if command -v osascript &> /dev/null; then
        osascript -e 'display notification "Failed to export learning session" with title "Export Error" sound name "Basso"' 2>/dev/null || true
      fi
      exit 0
    fi

    # Notify with path (macOS)
    if command -v osascript &> /dev/null; then
      osascript -e "display notification \"Saved to: $export_file\" with title \"Learning Exported\" sound name \"Glass\"" 2>/dev/null || true
    fi
  else
    # Mode C: Notification only (macOS)
    if command -v osascript &> /dev/null; then
      debug_log "Sending notification via osascript"
      osascript -e 'display notification "This session contained learning content. Consider exporting it." with title "Learning Content Detected" sound name "Glass"' 2>/dev/null || true
      debug_log "Notification sent"
    else
      debug_log "osascript not available"
    fi
  fi
else
  debug_log "Score below threshold, no action taken"
fi

debug_log "=== Hook completed ==="
exit 0
