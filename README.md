# Agent skills

Skills in the open [Agent Skills](https://agentskills.io) format (`skills/<name>/SKILL.md`).
They work in Claude Code and in other agents that read `SKILL.md` files.

## Skills

| Skill | What it does |
| --- | --- |
| [`gh-comments`](skills/gh-comments/SKILL.md) | Work through the open comments on the current branch's GitHub PR: fix and resolve valid ones, reply to wrong or unclear ones and leave them open. Scope: `mine` or `all`. Needs `gh` and `jq`. |

## Install

### Claude Code

```
/plugin marketplace add Tobias314/skills
/plugin install tobi-skills@tobi-skills
```

To get updates later: `/plugin marketplace update tobi-skills`.

### Other agents (Codex, Cursor, Gemini CLI, GitHub Copilot, …)

```
npx skills add Tobias314/skills
```

### By hand

Copy a folder from `skills/` into your agent's skills folder, for example
`~/.claude/skills/` for Claude Code or `.agents/skills/` in a project.

## Adding a skill

1. Create `skills/<name>/SKILL.md`. The folder name must equal `name` in the
   frontmatter (lowercase letters, digits, hyphens).
2. Add a row to the table above.
3. Raise `version` in `.claude-plugin/plugin.json` so Claude Code users get the update.
