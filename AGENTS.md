# AGENTS.md

Conventions for AI coding agents working in this repo.

`CLAUDE.md` is a symlink to this file — one set of conventions, read by every agent.

**Scope: this file is about maintaining _this repository_.** It is not how the
`shipwright` skill reaches non-Claude hosts — that is `shipwright/agents/openai.yaml`, which
travels with the skill directory when a user copies it. See
`docs/plans/2026-07-30-init-plan.md` §10.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on `g761007/shipwright-skill`, managed with the `gh` CLI.
Until this working copy is a git clone, pass `--repo g761007/shipwright-skill` explicitly.
See `docs/agents/issue-tracker.md`.

### Triage labels

The five canonical triage roles, using the default label strings
(`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`).
See `docs/agents/triage-labels.md`.

### Domain docs

Single-context — `CONTEXT.md` and `docs/adr/` at the repo root.
See `docs/agents/domain.md`.
