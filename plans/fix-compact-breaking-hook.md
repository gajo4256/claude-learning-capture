# Plan: Fix learning capture hook to survive /compact

## Context

The `claude-learning-capture` hook only runs at `SessionEnd`, but `/compact` (manual or auto) rewrites the transcript, replacing detailed explanations with summaries. This causes the pattern-matching to miss learning content that was already discussed.

**Evidence**: Session `6f964357` (contract-sentinel, Feb 15) — the first exit scored only 1 despite having backoff explanations, HTTPS Q&A, per-user key explanations, etc. The `/compact` at turn 290 had already condensed the learning content into summaries that didn't match patterns like "for example", "here's how", "can you explain".

## Root Cause

- Hook is registered only as `SessionEnd`
- `/compact` rewrites transcript JSONL, replacing verbose explanations with condensed summaries
- Pattern-matching ("for example", "here's how", "can you explain", etc.) fails on summarized text

## Solution: Add `PreCompact` hook + sidecar score cache

### 1. Update `~/.claude/settings.json`

Register the hook for `PreCompact` in addition to `SessionEnd`:

```json
"hooks": {
  "PreCompact": [
    {
      "hooks": [
        {
          "type": "command",
          "command": "~/.claude/hooks/claude-learning-capture.sh"
        }
      ]
    }
  ],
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
```

### 2. Update `~/.claude/hooks/claude-learning-capture.sh`

Add sidecar score accumulation logic:

- On every hook invocation, compute the learning score as today
- Write `max(current_score, cached_score)` to a sidecar file: `~/.claude/hooks/.score-cache/<session_id>.score`
- At `PreCompact`: scan full transcript (still intact), cache score, and if above threshold **export immediately** (content is about to be lost)
- At `SessionEnd`: use `max(current_score, cached_score)` — so even if transcript was compacted, the pre-compact score is preserved
- Clean up sidecar files older than 24 hours

### Files to modify
- `~/.claude/settings.json` — add `PreCompact` hook registration
- `~/.claude/hooks/claude-learning-capture.sh` — add sidecar score logic + handle `PreCompact` event

## Available Hook Events (Reference)

Claude Code supports these hooks that could be useful:

| Event | When | Notes |
|-------|------|-------|
| `PreCompact` | Before `/compact` or auto-compact | Last chance to scan before content is lost |
| `Stop` | After each Claude response | Could do incremental capture (async) |
| `UserPromptSubmit` | On each user message | Could detect learning questions early |
| `SessionEnd` | Session exit | Current hook point |

## Verification

1. Start a session, ask an explanation question ("can you explain X with example?")
2. Run `/compact`
3. Exit the session
4. Check debug log — `PreCompact` should fire with a high score, and `SessionEnd` should use the cached score
5. Verify the export was created in the export directory
