---
name: shipwright
description: >-
  Evidence-driven releases in a GitHub repository — changelog, release pull
  request, tag and GitHub Release.
disable-model-invocation: true
argument-hint: "a version (4.4.1), optionally a release date, or nothing to inspect the current state"
---

# Shipwright — ship a release

Three stages — CHANGELOG, pull request, release — plus a zeroth one that matters more than
the rest: **learning how this particular project ships**. Conventions differ per repository
and are never assumed; §1 reads them out of the repo's own history and caches them.

Always enter through §1 and §2, never at a fixed stage. Every stage is independently
resumable.

**The user invokes this skill; you never invoke it yourself.** The frontmatter carries
`disable-model-invocation: true`, so on Claude Code the only way in is the user typing
`/shipwright`. Hosts with no equivalent field get the same rule in prose — here and in
`agents/openai.yaml`. Someone asking about a release, naming a version, or saying "ship it"
is not an invocation. Wait for the command.

**What the invocation carries.** A version (`4.4.1`), optionally a release date
(`4.4.1 2026-08-01`), free-form natural language ("continue last time's release"), or
nothing at all. A date given on the invocation line still counts as the user giving it.
With no arguments, §2 reports where the release stands and stops — which is also how "check
the release status" is served. There is no separate mode for it.

---

## 0. Golden rules

- **The user invokes this skill; you never invoke it yourself.** See above. This is the one
  rule that cannot be relaxed for convenience: it is what makes the rest of these rules
  reachable at all.
- **Ambiguity stops the run.** When the intent, the version, the flow or a convention is
  genuinely unclear, say what is unclear, offer a recommendation, and wait. Never proceed
  on a guess and never resolve an ambiguity silently in passing.
- **The conventions belong to the project, not to this skill.** Base branch, tag prefix,
  heading shape, entry marker, language, whether there is a release pull request at all —
  all of it is read from what the repo already did (§1). Never impose a house style, and
  never carry another project's conventions into this one.
- **The release date is always the user's to give.** Never fill it from today's date, a
  commit date, or the previous release's cadence. Ask and wait, unless it came in on the
  invocation line.
- **Never merge the pull request.** Open it, update it, report its URL, stop. Merging is the
  user's action. Stage 3 runs only after the merge happened — or, in the direct flow (§1.1),
  only after the changelog commit is on the base branch.
- **Never invent CHANGELOG entries.** Every line traces to analysed code history or to a
  line the user wrote. Commit messages alone are not a source (§4.3).
- **Preserve human-written entries.** An existing version section is the user's work: add
  to it, never overwrite it (§4.5).
- **Preview before writing, pushing, or creating anything.** Show the exact diff, PR body or
  release notes and get an explicit yes.
- **Read before appending.** Read the changelog file before editing it — the section for
  this version may already exist.

---

## 1. Load or learn this project's conventions

**Installing into another project:** copy `shipwright/` — this file, its `references/` and its
`agents/` — and **nothing else**. Never carry over another project's
`.shipwright/conventions.json`. That file is a detection *result*, not a template, and §1
trusts a cache it finds rather than re-detecting; an imported one therefore imposes the
wrong repository's base branch, tag prefix, entry marker, grouping and language without
ever announcing it. A first run in a new repo is *supposed* to be a cache miss.

Look for the cache:

```bash
cat .shipwright/conventions.json 2>/dev/null
```

That is the only path. `.claude/ship.json` was the pre-v1.0 location and is **not read** —
if a repo still has one, say so and offer to re-detect, but do not parse it.

**Cache hit** — use it, but sanity-check the cheap parts (the base branch still exists, the
changelog file is still there). Report which conventions are in play in one line so a stale
cache is visible before it does damage.

**Cache miss** — learn them by reading this repository's history, then show what was
inferred *with the evidence behind each field*, get a yes, and write the cache. Detection
procedure, every field's meaning, and the JSON schema:
`references/convention-detection.md`.

Never guess a convention that detection could not establish — ask. A repo with no prior
release has no conventions to read, and inventing them silently is how the first release
ends up inconsistent with every one after it.

The cache is a project file. Mention that it can be committed (so the team shares one
convention) or gitignored (personal), and let the user decide — do not silently commit it.

### 1.1 The release flow is a convention too, and it is asked about

Two flows exist:

| Cache `pr` | Flow | Stage 2 |
| --- | --- | --- |
| an object | Version branch → release pull request → merge → release | runs (§5) |
| `null` | Changelog commit lands on the base branch; release cut from that commit | skipped |

`pr` **may not be omitted.** It is either an object or an explicit `null`, and the value is
set by the user, not by inference. A repository with no release pull request in its history
is *not* evidence that the project does not use them — a project's first release has no PR
history either, and quietly concluding "you don't do pull requests" means never helping
anyone open their first one. When there is no evidence either way, present both flows and
ask which applies.

`version_source: "branch"` together with `pr: null` is a suspicious pair — a version branch
with no pull request. Surface it during confirmation; do not forbid it.

---

## 2. Detect the state, report it, then route

```bash
git branch --show-current
git status --porcelain
git tag --sort=-creatordate | head -3
gh pr list --head "$BRANCH" --state all --limit 5 --json number,state,url,baseRefName,title
gh release list --limit 3
```

All read-only. **Then report and stop:** the version, the branch, whether conventions came
from cache or fresh detection, which state was detected, and which stage that routes to.
Wait for a yes before any analysis begins — code-history analysis is the expensive part of
this skill and the user should choose to spend it.

**Resolve the version** per the cache's `version_source`. When it comes from the branch name
and the branch does not match the pattern, stop and ask which version is being released —
never fall back to a build-config or changelog guess.

| State | Go to |
|---|---|
| No section for this version in the changelog, or a section with no date | §4 |
| Changelog done, `pr` is an object, no PR for this branch | §5 |
| An **open** PR exists for this branch | §5.2 — update it, never open a second |
| Changelog done, `pr` is `null` | §6 — direct flow |
| PR **merged**, no tag/release for this version | §6 |
| Tag and release both exist | Report and stop |

Stating the state before acting is what makes a wrong reading correctable for free.

**A note on why this is not a menu.** The sibling `git-worklog` skill prints a fixed menu on
a bare invocation and refuses to read the repository until an option is picked, because
there the scan *is* the work. Shipwright does the opposite: it detects first, then proposes.
The branch here is decided by repository state rather than by user preference, so a menu
would ask the user to answer something this skill can determine — and a recommendation made
without looking at the state carries no information. Detection is a handful of read-only
commands; the confirmation gate above is what protects the expensive part.

---

## 3. Uncommitted work

If §2 showed unrelated uncommitted or untracked files, they are not part of this release.
Stage only what this skill writes, and say what was left alone.

Files produced by a worklog run the user made on this skill's advice (§4.3) are a different
case — surface them and ask whether they belong in this release.

---

## 4. Stage 1 — the CHANGELOG section

### 4.1 Ask for the release date

Ask for the exact publication date, unless it arrived on the invocation line. Offer no
default. Format it per the cache's `changelog.date_format`. Everything downstream —
heading, PR body header, release title — reuses this one value.

### 4.2 Resolve the commit range

Previous release tag → tip of the branch being released:

```bash
PREV_TAG=$(git tag --sort=-creatordate | head -1)
```

Confirm it is genuinely the predecessor of the version being released. For a first release
there is no predecessor — say so plainly, since "everything since the project began" is a
very different scope.

### 4.3 Get the content from analysed code history

Content comes from **analysed diffs**, never from commit subjects. Which source is available
depends on the project — the decision procedure, how to locate `git-worklog`, its call
contract, the gap handoff, and the fallback when no worklog exists:
`references/content-sources.md`.

Three things there are load-bearing and easy to skip past: `git-worklog` is located by
contract, never by a hardcoded path; a worklog **gap** is handed back to the user, because
this skill cannot fill it — git-worklog is user-invoked too, so there is no call to make;
and when reading diffs directly, a **deleted** file's content lives in the **parent**
commit, since the deleting commit's tree no longer holds it.

### 4.4 Write the entries

The report is prose; a changelog is a shipping list. Rewrite, do not paste.

- Language: the cache's `language` (i.e. what this changelog is already written in), not the
  language of the analysis material.
- One line per change, using the cache's `changelog.entry_marker` verbatim.
- Lead with the verb the project already uses for that kind of change; take the vocabulary
  from existing sections rather than inventing a register.
- Parenthetical clarification after the headline where it helps a reader who did not write
  the code.
- Outcomes, not implementation. No file paths, symbols or hashes — except in the engineering
  group, where naming the module is what makes the line meaningful.
- Omit what a user cannot perceive and the project has never listed: build-number bumps,
  debug-only tooling, and any entry that would describe this release's own changelog commit.

**Grouping** — only when the cache says this project groups (`changelog.grouped`):

- Group headings use the cache's `changelog.group_heading` shape (bold text, not a Markdown
  heading, unless the project's own history shows otherwise — a `#` inside a version section
  breaks the file outline).
- Group names are chosen per release from what actually shipped; reuse names the project has
  used before rather than coining synonyms. Smallest honest set, and never an empty group.
- User-facing groups first, new capabilities leading.
- Engineering work last when `changelog.engineering_group_last` is set: refactors, tests,
  docs, CI, dependencies, tooling — included, never ahead of what a user can see.

### 4.5 Merge with what is already there

Usually nothing is there. When a section for this version **does** exist, it is the user's
work:

1. Keep every existing line's wording verbatim.
2. If the project groups, place existing flat lines under the right group — a move, not a
   rewrite. Never leave a section half flat and half grouped.
3. Add the release date to the heading if missing.
4. Append only what is not already covered — judge by meaning, not string equality; on a
   near-duplicate keep the human line.
5. Report the merge: how many kept, how many added, which were dropped.

### 4.6 Preview, commit, push

Newest version at the top unless the project's file says otherwise. **A placeholder heading
is not a version and does not move** — a file whose first heading is `## [Unreleased]`,
`## 未發布` or similar keeps it first, and the new section goes immediately after it. Insert
above it and the placeholder ends up describing the release that just shipped.

Show the exact diff, get a yes, then commit with the cache's `commit_message`. Confirm again
before pushing.

**Where the commit lands depends on the flow (§1.1).** In the pull-request flow it goes to
the version branch, as usual. In the direct flow it goes to the **base branch**, and the
push confirmation must say so in those words — the absence of a pull request is a choice
worth re-stating at the moment it takes effect.

If the push is rejected by branch protection, report exactly what the remote said and stop.
Do not look for a way around it; the rule was set on purpose.

---

## 5. Stage 2 — the pull request

**Skipped entirely when the cache says `pr: null`** — go to §6.

### 5.1 Check for an existing PR first

```bash
gh pr list --head "$BRANCH" --base "$BASE" --state open --json number,url,title,body
```

Non-empty → §5.2. Never open a second PR for the same branch.

### 5.2 Create or update

```bash
gh pr create --base "$BASE" --head "$BRANCH" --title "<pr.title>" --body-file <file>
gh pr edit <number> --body-file <file>          # existing PR: preserves review discussion
```

Body follows the cache's `pr` shape — header line, marker, and whether groups are carried
over. Show it and get a yes before either call.

### 5.3 Stop here

Report the URL. State plainly that merging is the user's to do, and that running this skill
again after the merge cuts the tag and release. Do not merge, and do not offer to.

---

## 6. Stage 3 — tag and release

Verify before anything else — what to verify depends on the flow (§1.1):

| Pull-request flow | Direct flow |
|---|---|
| PR state is `MERGED` | The changelog commit is on the base branch |
| The merge commit exists | That commit is pushed |
| Base branch is up to date | Base branch is up to date |
| The target tag does not exist | The target tag does not exist |
| The GitHub Release does not exist | The GitHub Release does not exist |

```bash
gh pr view <number> --json state,mergedAt,mergeCommit    # pull-request flow only
git fetch origin "$BASE" && git fetch --tags
git tag -l "<tag>"
gh release view "<tag>"
```

In the pull-request flow, if the PR is still open, say so and return to §5.3 rather than
tagging something that has not landed.

Cut it on the **base branch**, never on the version branch. The target is the merge commit
in the pull-request flow, and the changelog commit in the direct flow:

```bash
gh release create "<tag>" --target <commit> \
  --title "<release.title>" --notes-file <file>
```

`gh release create` creates the tag; no separate `git tag` / `git push --tags`. Preview the
notes, confirm, report the URL.

Note the asymmetry the cache records: many projects put a version-and-date line at the top
of the PR body but **not** in the release notes, because the release title already carries
it and repeating it renders as a duplicate heading.

Version-number bumps in build config are the project's own tooling job and are deliberately
outside this skill.

---

## 7. Reporting

Close each stage with what actually happened:

- which conventions were used, and whether they came from cache or fresh detection;
- **which flow was used, and whether it was asked about this run or read from the cache**;
- the commit range and the previous tag;
- how many entries came from analysis versus were kept from an existing section;
- which content source was used — worklog report, direct diff analysis, or a mix — and any
  dates the analysis did not cover;
- the URL produced.

If anything was skipped or assumed, say so — a release note that quietly omits work is
worse than one that admits the gap.
