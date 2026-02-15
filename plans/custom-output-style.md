# Plan: Custom Output Style for Export-Friendly Learning

## Context

The learning capture hook exports sessions as Markdown files, but the exported content is raw conversation — inconsistent structure, context-dependent references, and varying depth. A custom output style would make Claude's responses structured and self-contained by default, so exports are immediately useful as standalone learning notes.

## Goal

Create a custom output style that produces responses optimized for the hook's Markdown export — consistent headings, always includes examples, and readable without conversation context.

## Approach

Create `.claude/output-styles/learning-capture.md` in the project with frontmatter + system prompt instructions.

### Style Rules

The style should instruct Claude to:

1. **Use consistent structure** for explanations:
   - `## Concept` — what it is, one paragraph max
   - `## Example` — always include a code example
   - `## Why it matters` — practical relevance, when you'd use this
2. **Be self-contained** — don't reference "as I mentioned above" or "the code we just wrote". Each explanation should make sense if read in isolation.
3. **Keep code examples minimal** — short, focused snippets that illustrate the concept, not full implementations
4. **Still do the work** — this is explanatory mode, not learning mode. Claude should complete tasks but structure explanations cleanly when teaching.
5. **Skip the structure for non-learning responses** — if the user asks "fix this bug" or "run tests", respond normally. Only use the structured format when explaining concepts.

### Example File Format

```markdown
---
name: Learning Capture
description: Export-friendly responses with consistent structure for learning capture hook
---

When explaining concepts, use this structure:

## Concept
Brief explanation (1-2 paragraphs max).

## Example
```language
// minimal, focused code example
```

## Why it matters
Practical relevance — when and why you'd use this.

Rules:
- Each explanation should be self-contained and readable without conversation context
- Always include a code example when explaining technical concepts
- Keep examples minimal — illustrate the concept, not a full implementation
- Only use this structure for explanations. For task execution (fix bugs, run tests, edit files), respond normally
- Do not reference prior conversation ("as mentioned above", "the code we wrote earlier")
```

### Files to Create/Modify

- **Create**: `.claude/output-styles/learning-capture.md` — the custom style definition
- **Modify**: `README.md` — document the custom style in usage section

### Verification

1. Start a session in this project
2. Run `/output-style` and verify "Learning Capture" appears in the list
3. Select it, then ask an explanation question (e.g., "explain jq filters")
4. Verify response follows the Concept / Example / Why it matters structure
5. Exit session, check that the exported markdown is clean and self-contained
