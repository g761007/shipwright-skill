# Content sources

Where a release section's content comes from, in order of preference, and the failure modes
each source has.

The rule behind all of it: **entries describe what the code actually did**. Commit subjects
are an index of the work, not a description of it — a subject can be wrong, can describe
intent rather than outcome, and routinely omits the part that matters to a user. A changelog
written from subjects looks identical in quality to one written from diffs, which is exactly
why the substitution has to be refused rather than judged case by case.

---

## 1. Choose the source

```bash
ls .git-worklog/days/ 2>/dev/null | tail -3
```

| Situation | Source |
|---|---|
| `.git-worklog/` exists and `git-worklog` can be located (§2) | §3 — worklog report mode |
| No worklog, but the range is small enough to read directly | §5 — direct diff analysis |
| No worklog and the range is large | §5, after telling the user what that costs and offering to build the worklog first |

Say which source is in use. The user should never have to work out whether a section came
from analysed diffs or from something thinner.

---

## 2. Locating git-worklog

Only worth doing once `.git-worklog/` exists — without a worklog directory there is no
material to read, and finding the tool changes nothing.

`git-worklog` ships as both a skill directory and an installable CLI, so try in this order:

```bash
# 1. The console script, present after `pip install`
command -v git-worklog

# 2. The module form, which runs straight from the skill directory with nothing installed
PYTHONPATH="$WORKLOG_SKILL_DIR" python3 -m git_worklog --help
```

If neither resolves, **ask the user once** where the skill directory is, and use the answer
for this run only. Nothing is persisted: `.shipwright/conventions.json` is a file teams are
invited to commit, and one developer's filesystem layout does not belong in it. If the user
does not have the tool, go to §5.

Two things not to do:

- **Do not hardcode a path under `~/.claude/`.** This skill runs on hosts that have never
  heard of that directory.
- **Do not use `GIT_WORKLOG_HOME` to find the skill.** It points at the tool's *user-level
  state* directory, not at its install location.

---

## 3. git-worklog report mode (preferred)

Read-only, no dry-run, no confirmation gate. A release is bounded by **commits**, so use the
ref scope:

```bash
# The console script, if `pip install` put it on PATH
git-worklog report \
  --from-ref "$PREV_TAG" --to-ref HEAD \
  --repo "$REPO_ROOT" --language <tag>

# The module form — same arguments, nothing installed
PYTHONPATH="$WORKLOG_SKILL_DIR" python3 -m git_worklog report \
  --from-ref "$PREV_TAG" --to-ref HEAD \
  --repo "$REPO_ROOT" --language <tag>
```

**Not `--tag`.** The tool also accepts a tag and finds its predecessor automatically, but
that mode is unusable here: the tag for the version being released does not exist yet — it
is created in stage 3, by `gh release create`. `--tag` is only for reporting on a release
that already shipped.

Why ref scope and not dates: converting a tag to a date span is wrong in both directions at
once — it pulls in other branches' commits from those days, and misses cherry-picks whose
author date sits outside the span.

### What comes back, and what to do with it

| Field | Action |
|---|---|
| `material[]` | The day files to read. **Read them yourself and synthesise** — do not spawn a subagent for synthesis; the day files are already digested analysis and another agent only adds paraphrase. |
| `reconciliation.out_of_range[]` | Committed on those days but belonging to a different release. **Leave out entirely.** |
| `reconciliation.unbacked[]` | In this release, described by no day file. Never present as analysed. |
| `gaps[]` | Days with commits and no day file → §4. |

A non-empty `out_of_range[]` is normal, not an error. Commits that only touch the worklog
directory are dropped as self-referential and legitimately appear as `unbacked` — recognise
them before reporting them as a coverage hole.

---

## 4. Gaps: hand them back to the user

When `gaps[]` is non-empty, show the dates with their commit counts and **recommend filling
them before writing the section**. A section stitched from commit messages violates the rule
above invisibly — the user cannot see the quality was diluted. Filling the gaps also
persists, so the next release over that period is free.

**You cannot do this yourself, and saying so is part of the handoff.** Filling a gap means
running git-worklog's generate pipeline, and git-worklog is user-invoked — it carries
`disable-model-invocation: true`, which removes it from the model's skill listing entirely.
There is no call to make. Ask the user to run it:

```
/git-worklog 2026-07-15
```

…naming only the gap dates. It runs its own prepare → analyse → preview → apply pipeline
with its own confirmations, and it owns the failure modes inside that pipeline — day sizing,
evidence validation, result collection. Do not reimplement any of it here and do not
second-guess its output.

Shipwright is resumable, so the handoff is cheap: the user fills the gaps, invokes `/shipwright`
again, and §2 picks the release up where it stood.

**If the user would rather not**, fall back to §5 for the gap dates only, and say in the
final report that those dates came from diffs read during this run while the rest came from
persisted analysis. A mixed-provenance section is fine; an undisclosed one is not.

---

## 5. Fallback: direct diff analysis

Read the actual patches — `git log` for the range, then `git show` per commit, expanding
into surrounding code where a diff alone does not explain the behaviour. Determine the **end
state**: work added and reverted within the range is not a shipped change.

**Deleted files need the parent commit.** A commit that deletes a file does not have it in
its tree, so to see what was removed, read the parent:

```bash
git rev-parse --short=9 <deleting-commit>^
git ls-tree -r <parent> --name-only | grep -F '<path>'   # must print the path
git show <parent>:<path>
```

Then say so in the report: the section was written from diffs read during this run, with no
persisted analysis behind it. Offer to build the worklog so the next release is cheaper.

The prohibition stands here too. If the range is too large to read honestly, that is a
reason to build the worklog or narrow the scope — not a reason to fall back to summarising
subjects.
