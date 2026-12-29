# vim9-skills

Vim9script skills for Codex and Claude Code. Each [skill](skills/) works across projects on Windows, macOS, and Linux.

## Skills

| Skill | Use it to |
| --- | --- |
| [vim9-projects](skills/vim9-projects/SKILL.md) | Audit a Vim9 plugin against the project standard, or bring a repository up to that standard. The helper is `skills/vim9-projects/scripts/audit.sh`. Check the helper with `sh skills/vim9-projects/tests/run.sh`. |

## Install with your agent

Paste this into **Codex or Claude Code** on each machine.

```text
Install all skills from https://github.com/DanBradbury/vim9-skills
for my user account in both Codex and Claude Code.
Follow the README's installation steps. Preserve existing skills,
verify each installation, and report what you installed or skipped.
```

For one agent, replace `both Codex and Claude Code` with `Codex only` or `Claude Code only`. For one skill, replace `all skills` with its folder name.

## Installation steps for agents

1. Read the latest `main` branch. List directories matching `skills/*/SKILL.md`. If none match the request, report that and stop.
2. Check each requested destination below. Use the current user's home directory (`$HOME` in PowerShell, Bash, and Zsh). Respect custom agent configuration paths.
3. Copy each complete skill directory to each missing destination. Include supporting files. Skip existing directories and links. If their contents differ, report the differences and ask before replacing anything.
4. Verify the installed files against the source. Report each skill, agent, destination, and status. If discovery needs a fresh session, say so.

| Agent | Default destination | Invoke |
| --- | --- | --- |
| [Codex](https://developers.openai.com/codex/skills/) | `~/.agents/skills/<name>/` | `$<name>` |
| [Claude Code](https://code.claude.com/docs/en/skills) | `~/.claude/skills/<name>/` | `/<name>` |

## Install from a terminal

For a **fresh install** with Node.js and npm, run the [Skills CLI](https://github.com/vercel-labs/skills) in PowerShell, Bash, or Zsh.

```sh
npx skills add DanBradbury/vim9-skills -g -a codex claude-code --skill '*' --copy -y
```

`--copy` avoids symlink permissions on Windows. **Rerunning this command can replace local edits and remove extra files in matching skill folders.** For updates, use the prompt above to check for differences first.

## Add a skill

Create `skills/<name>/SKILL.md` with a matching lowercase, hyphenated name and a description that tells the agent when to use it. For example, `skills/vim9-readme/SKILL.md` could start with

```markdown
---
name: vim9-readme
description: Create or update a README for a Vim9script plugin.
---

Inspect the plugin's commands, mappings, and configuration before documenting them.
```

Keep templates, references, and scripts inside the skill folder. Use relative paths so the same files work on every machine.
