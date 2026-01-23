# Claude Learning Capture

A Claude Code SessionEnd hook that detects learning/explanation content in your sessions and helps you save it before it's lost.

## Features

- **Zero token cost** - Uses regex pattern matching, not LLM calls
- **Non-blocking**: Hook runs after session ends
- **Configurable** - Notification-only or auto-export
- **Smart detection** - Recognizes teaching patterns like "let me explain", "under the hood", "for example"
- **Markdown export** - Saves sessions as readable Markdown files
- **macOS notifications** - Native system notifications when learning content is detected

## Requirements

- `jq` for JSON parsing
- Claude Code with hooks support
- macOS `osascript` (required for notification mode, optional for auto-export mode)

## Installation

### Quick Install

The hook files are located in `~/.claude/hooks/`. Run the interactive installer:

```bash
~/.claude/hooks/install-claude-learning-capture.sh
```

### Manual Install

1. **Ensure hook files exist:**
   ```
   ~/.claude/hooks/claude-learning-capture.sh      # Main hook script
   ~/.claude/hooks/install-claude-learning-capture.sh  # Installer
   ~/.claude/claude-learning-capture-config.json   # Configuration
   ```

2. **Make executable:**
   ```bash
   chmod +x ~/.claude/hooks/claude-learning-capture.sh
   ```

3. **Add to `~/.claude/settings.json`:**
   ```json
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
   ```

## Configuration

Edit `~/.claude/claude-learning-capture-config.json`:

```json
{
  "mode": "auto-export",
  "export_dir": "~/claude_learning",
  "min_score": 2
}
```

| Option | Values | Description |
|:-------|:-------|:------------|
| `mode` | `notification` / `auto-export` | Notify only, or auto-save to file |
| `export_dir` | Path | Where to save exported sessions |
| `min_score` | Number | Minimum pattern matches to trigger (recommended: 2) |

### Switching Modes

Use the toggle script for easy mode switching:

```bash
# Toggle between modes
~/.claude/hooks/claude-learning-capture-toggle.sh

# Or set specific mode
~/.claude/hooks/claude-learning-capture-toggle.sh auto-export
~/.claude/hooks/claude-learning-capture-toggle.sh notification
```

**Optional:** Add an alias to your shell config (`~/.zshrc` or `~/.bashrc`):
```bash
alias clc-toggle='~/.claude/hooks/claude-learning-capture-toggle.sh'
```
Then just use `clc-toggle` from anywhere.

## Customizing Patterns

You can customize detection patterns by editing `~/.claude/claude-learning-capture-config.json`. Patterns are organized into groups, each with configurable weight and enable/disable settings.

### Pattern Group Structure

```json
{
  "mode": "auto-export",
  "export_dir": "~/claude_learning",
  "min_score": 2,
  "pattern_groups": {
    "explanation_indicators": {
      "enabled": true,
      "weight": 1,
      "patterns": [
        "let me explain",
        "i'll explain",
        "here's how"
      ]
    },
    "custom": {
      "enabled": true,
      "weight": 2,
      "patterns": [
        "your custom pattern here",
        "another pattern"
      ]
    }
  }
}
```

### Pattern Group Options

| Option | Description |
|:-------|:------------|
| `enabled` | Set to `false` to disable an entire pattern group |
| `weight` | Score added when a pattern matches (default: 1) |
| `patterns` | Array of regex patterns to match (case-insensitive) |

### Available Pattern Groups

| Group | Description | Default Patterns |
|:------|:------------|:-----------------|
| `explanation_indicators` | Phrases indicating explanations | "let me explain", "here's how", "this works by", etc. |
| `teaching_patterns` | Educational language | "for example", "conceptually", "under the hood", etc. |
| `user_requests` | User asking for explanations | "can you explain", "teach me", "walk me through", etc. |
| `language_specific` | Programming language mentions | "in python", "in typescript", "in rust", etc. |
| `custom` | Your own patterns | Empty by default |

### Customization Examples

**Disable language-specific detection:**
```json
"language_specific": {
  "enabled": false,
  "weight": 1,
  "patterns": [...]
}
```

**Increase weight for teaching patterns:**
```json
"teaching_patterns": {
  "enabled": true,
  "weight": 3,
  "patterns": [...]
}
```

**Add custom patterns:**
```json
"custom": {
  "enabled": true,
  "weight": 2,
  "patterns": [
    "eli5",
    "explain like i'm five",
    "step by step",
    "deep dive into"
  ]
}
```

**Add new pattern groups:**
You can add entirely new groups:
```json
"my_patterns": {
  "enabled": true,
  "weight": 2,
  "patterns": [
    "custom pattern 1",
    "custom pattern 2"
  ]
}
```

### Pattern Matching Rules

- All patterns are **case-insensitive**
- Patterns support **regex syntax** (e.g., `how does.*work`)
- Spaces in patterns must be escaped in regex (automatically handled)
- Each match adds the group's `weight` to the total score
- Session triggers when total score >= `min_score`

## Usage

### Auto-Export Mode (default)

1. Have a Claude Code session with explanations/learning content
2. Exit the session (`/exit`, Ctrl+C, etc.)
3. File automatically saved to `~/claude_learning/learning_YYYYMMDD_HHMMSS.md`
4. Notification shows the saved file path

### Notification Mode

1. Set `"mode": "notification"` in config (or use toggle script)
2. Have a learning session
3. Exit the session
4. Receive macOS notification: "Learning Content Detected"

> **Note**: In notification mode, the session has already ended when you see the notification. To export, you'd need to manually locate the transcript file.

## Detection Patterns

The hook analyzes the **actual conversation content** (what you and Claude said), not Claude Code settings like `/output-style`. It looks for these patterns in your session transcript (each match adds +1 to score):

**Explanation indicators:**
- "let me explain", "i'll explain", "here's how"
- "this works by", "how it works", "the reason is"
- "the difference between", "what is a"
- Language-specific patterns (see table below)

### Supported Languages

| Language | Pattern Detected |
|:---------|:-----------------|
| Python | "in python" |
| TypeScript | "in typescript" |
| JavaScript | "in javascript" |
| Kotlin | "in kotlin" |
| Rust | "in rust" |
| Go | "in go" |
| Java | "in java" |
| Swift | "in swift" |
| C++ | "in c++" |

**Teaching patterns:**
- "for example", "basic example", "simple example"
- "here's a", "think of it like", "conceptually"
- "under the hood", "behind the scenes"
- "fundamentally", "key concept"

**User learning requests:**
- "can you explain", "how does...work"
- "what is the difference", "why does"
- "teach me", "walk me through"

A session triggers the hook when score >= `min_score` (recommended: 2).

### Choosing the Right min_score

| min_score | Behavior |
|:---------:|:---------|
| **2** | Triggers more easily, catches shorter explanations |
| **3** | More strict, likely genuine learning content |

**Examples:**

| Session Content | Score | Triggers at 2? | Triggers at 3? |
|:----------------|:-----:|:--------------:|:--------------:|
| "Can you explain this? For example..." | 2 | Yes | No |
| "Here's how it works, let me explain" | 2 | Yes | No |
| "Let me explain how this works. For example, under the hood..." | 3 | Yes | Yes |
| "Fix the bug in Python" + Claude says "in Python, the issue is..." | 1 | No | No |
| Full tutorial with examples, explanations, concepts | 5+ | Yes | Yes |

**Recommendation**: Start with `min_score: 2` to catch more content. Increase to 3 if you get too many false positives.

## Export Format

Exported files are formatted as Markdown:

```markdown
# Claude Learning Session

> Exported: 2026-01-17 21:30:00
> Session ID: abc123

---

## User

How do Python decorators work?

---

## Assistant

Let me explain how decorators work...

---
```

## Edge Cases & Error Handling

The hook is designed to **fail silently** and never interrupt your session exit. Here's how edge cases are handled:

| Scenario | Behavior |
|:---------|:---------|
| `jq` not installed | Hook exits silently (no crash) |
| Malformed transcript | Hook exits silently |
| Empty/missing input | Hook exits silently |
| Export directory not writable | Falls back to `~/.claude/exports/` |
| Fallback dir not writable | Falls back to `/tmp/claude_learning/` |
| Markdown conversion fails | Shows error notification, exits gracefully |

### Directory Fallback Chain

When auto-exporting, the hook tries directories in this order:

```
1. Configured export_dir (e.g., ~/claude_learning)
      ↓ (if not writable)
2. ~/.claude/exports/
      ↓ (if not writable)
3. /tmp/claude_learning/
```

The notification will show the actual path where the file was saved.

### Why Not Export to Current Working Directory?

We intentionally avoid exporting to CWD because:
- Could pollute project directories with `learning_*.md` files
- Files might accidentally get committed to git
- Exports would be scattered across different projects
- CWD might be `/`, `/tmp`, or somewhere unexpected

A dedicated export directory keeps all learning sessions organized in one place.

### Resumed Sessions

When you resume a session using `claude --resume <session-id>`, the hook will analyze the **entire transcript** (original content + new messages) when the resumed session ends.

**Important behavior:**

| Scenario | Result |
|:---------|:-------|
| Original session had score ≥ min_score | Export created on first exit |
| Resume that session, add messages, exit | Another export created (analyzes full transcript again) |
| Multiple resume/exit cycles | Multiple exports (one per exit) with different timestamps |

**Why this happens:**
- The hook doesn't track which sessions were previously exported
- Each SessionEnd event triggers fresh analysis of the complete transcript
- Resumed sessions append to the same transcript file

**Is this a problem?**
- **No** - Exports are timestamped (`learning_YYYYMMDD_HHMMSS.md`), so duplicates are easy to identify
- You can manually delete duplicate exports if needed
- If this becomes an issue, consider increasing `min_score` to be more selective

## Troubleshooting

**Hook not triggering?**
- Check `~/.claude/settings.json` has the SessionEnd hook configured
- Verify script is executable: `ls -la ~/.claude/hooks/claude-learning-capture.sh`
- Ensure `jq` is installed: `brew install jq`

**No notification appearing?**
- macOS notifications must be enabled for Terminal/iTerm
- Check System Preferences > Notifications

**Export saved to unexpected location?**
- Check if your configured `export_dir` is writable
- Look in fallback locations: `~/.claude/exports/` or `/tmp/claude_learning/`

**Want to debug the hook?**

Enable debug mode by editing the script:
```bash
# Open the script
nano ~/.claude/hooks/claude-learning-capture.sh

# Change DEBUG="false" to DEBUG="true" (near the top of the file)
DEBUG="true"
```

Then check the debug log after a session:
```bash
cat ~/.claude/hooks/claude-learning-capture-debug.log
```

Test hook manually with a transcript:
```bash
echo '{"session_id":"test","transcript_path":"/path/to/transcript.jsonl"}' | ~/.claude/hooks/claude-learning-capture.sh
```

Remember to set `DEBUG="false"` when done to avoid log file growth.

## File Locations

| File | Location |
|:-----|:---------|
| Main hook | `~/.claude/hooks/claude-learning-capture.sh` |
| Toggle script | `~/.claude/hooks/claude-learning-capture-toggle.sh` |
| Installer | `~/.claude/hooks/install-claude-learning-capture.sh` |
| Config | `~/.claude/claude-learning-capture-config.json` |
| Debug log | `~/.claude/hooks/claude-learning-capture-debug.log` |
| Exports | `~/claude_learning/` (configurable) |

## Future Enhancements

- Support Linux notifications (notify-send)
- Add "snooze" option to notification
- Track export history
- Integration with note-taking apps (Obsidian, Notion)

## License

MIT
