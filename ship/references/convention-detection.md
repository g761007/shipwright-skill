# Convention detection

How to learn a project's release conventions from its own history, what each cached field
means, and the shape of `.shipwright/conventions.json`.

Run this once per project. Everything below is **evidence-gathering**: each field must come
from something the repo actually did. A field detection cannot establish is asked about,
never guessed.

---

## 1. The detection pass

Cheap, read-only, and all of it runs before anything is written.

### 1.1 Base branch and PR shape

```bash
gh pr list --state merged --limit 10 \
  --json number,title,baseRefName,headRefName,mergedAt
```

Release PRs stand out: their head branch is a version (`v4.4.0`, `release/2.1`) and their
titles repeat a pattern. Read the most recent one in full — the body is the template for
every future release PR:

```bash
gh pr view <number> --json title,body,baseRefName,headRefName
```

From this you get `base_branch`, `pr.title`, `pr.body_header`, `pr.entry_marker`, and
whether the body carries group headings.

If no release PR exists, fall back to the repository default
(`gh repo view --json defaultBranchRef`) for `base_branch` and **say that it is a fallback**.
The absence of a release PR does *not* settle the `pr` field — see §1.6.

**One sample is one sample.** Real repositories are inconsistent: a project can ship one
version through a dedicated release PR and the next by tagging after an ordinary feature
branch merged. If the history disagrees with itself, say what you found, say which one you
propose to follow, and let the user pick.

### 1.2 Tags and releases

```bash
git tag --sort=-creatordate | head -5
gh release list --limit 5
gh release view <latest-tag> --json name,tagName,targetCommitish,body
```

Compare tag to version to release title. A tag `V4.4.0` against a title `4.4.0 (2026.07.03)`
yields `tag_format: "V{version}"` and `release.title: "{version} ({date})"`, and shows the
date format.

Note whether the release body repeats the version-and-date line. It frequently does **not**,
while the PR body does — record the two separately rather than assuming they match.

### 1.3 The changelog file and its layout

```bash
ls CHANGELOG.md docs/CHANGELOG.md HISTORY.md CHANGES.md 2>/dev/null
grep -n "^#\+ \|^\*\*" CHANGELOG.md | head -25
sed -n '1,40p' CHANGELOG.md
```

Read the **newest two or three sections**, not just one, and derive:

- `path`
- `heading` — the exact shape, e.g. `## {version} ({date})`
- `date_format` — from the heading, e.g. `yyyy.MM.dd`
- `entry_marker` — copy it verbatim. A file where every line literally starts `1. ` is
  deliberate (Markdown renders the sequence); do not "fix" it to `-`.
- `grouped` — whether sections carry group headings, and `group_heading` shape
- `order` — newest-first or oldest-first
- `blank_lines_between_sections`
- `language` — the language the entries are written in

**Watch for a pinned placeholder heading.** Files following Keep a Changelog open with
`## [Unreleased]`, and some projects use a localised equivalent. It is not a version
section: it stays at the top and new versions are inserted *after* it. Read the second
heading, not the first, when deriving `heading` and `date_format` from such a file —
the placeholder has no version and no date, and taking it as the template yields a
heading shape that matches nothing.

**Older sections often disagree with newer ones.** When they do, the newest wins and the
difference is recorded as legacy: the skill writes the current convention and never rewrites
existing sections. Say so during confirmation, so the user knows the old shape was seen and
deliberately not adopted.

If there is no changelog file at all, ask where it should live and what shape it takes. Do
not create one at the repository root on a default.

### 1.4 Version source

Compare the release PR head branches to the versions shipped. `v4.4.0` → `4.4.0` gives
`version_source: "branch"` with a `branch_pattern`. If versions do not track branch names,
use `"ask"` and the skill asks each time.

### 1.5 Changelog commit message

```bash
git log --oneline -8 -- CHANGELOG.md
```

Take the prevailing style, including any emoji and language, into `commit_message` with
`{version}` substituted.

### 1.6 The release flow — evidence, then a question

This is the one field where absence of evidence is **not** evidence.

| What the history shows | What it means |
|---|---|
| One or more release PRs, consistent with each other | Propose the pull-request flow, with the shape from §1.1 |
| Tags and changelog sections, but no release PR ever | **Unresolved.** Ask. |
| Nothing at all (first release) | **Unresolved.** Ask. |

A repository with no release pull request in its history is not a repository that has
decided against them — a project's first release has no PR history either. Concluding "this
project does not use release PRs" from an empty search means never helping anyone open their
first one. Present both flows in one short exchange:

- **Pull-request flow** — a version branch, a release PR into the base branch, you merge, the
  release is cut from the merge commit.
- **Direct flow** — the changelog commit goes straight onto the base branch and the release
  is cut from that commit. No PR.

Then write the answer as an object or an explicit `null` (§3), and record *how* it was
settled in `detected_from`, e.g. `"release flow: stated by user — no release PR in history"`.

Sanity check: `version_source: "branch"` together with `pr: null` means a version branch
with no pull request. Unusual but legal — surface it, do not forbid it.

---

## 2. Confirm, then cache

Show every inferred field with the evidence behind it, in one compact table — what was read,
what was concluded. List separately the fields detection could not establish, and what you
are asking. A wrong convention here is repeated on every future release.

Then write `.shipwright/conventions.json`, and tell the user it exists and can be committed
(team-wide) or gitignored (personal). Do not decide that for them.

---

## 3. Schema

Only `changelog.path`, `heading`, `entry_marker`, `base_branch`, `tag_format`, `language` and
`pr` are required. Omit what does not apply; `null` means "this project does not do that".

**`pr` is the exception to omission.** It must be present, and it must be either an object or
an explicit `null`. Omitted means "not established", which is a state the cache may never be
written in — see §1.6.

```json
{
  "version_source": "branch",
  "branch_pattern": "^v(\\d+\\.\\d+\\.\\d+)$",
  "base_branch": "master",
  "tag_format": "V{version}",
  "language": "zh-TW",
  "commit_message": "docs(changelog): 📝 新增 {version} 版本 CHANGELOG 條目",

  "changelog": {
    "path": "CHANGELOG.md",
    "heading": "## {version} ({date})",
    "date_format": "yyyy.MM.dd",
    "entry_marker": "1. ",
    "order": "newest-first",
    "blank_lines_between_sections": 2,
    "grouped": true,
    "group_heading": "**{name}**",
    "engineering_group_last": true,
    "legacy_notes": "4.4.0 and older are flat and ungrouped; pre-4.4.0 headings use a single #. Never rewritten."
  },

  "pr": {
    "title": "V{version}",
    "body_header": "{version} ({date})",
    "entry_marker": "- [x] ",
    "grouped": true
  },

  "release": {
    "title": "{version} ({date})",
    "notes_header": null,
    "entry_marker": "- [x] ",
    "grouped": true
  },

  "content_source": "git-worklog",
  "detected_at": "2026-07-22",
  "detected_from": ["PR #157", "PR #156", "release V4.4.0", "CHANGELOG.md 4.4.0/4.3.9"]
}
```

`notes_header: null` is the common asymmetry: the PR body opens with the version-and-date
line, the release notes do not.

A direct-flow project looks the same minus stage 2:

```json
{
  "version_source": "ask",
  "base_branch": "main",
  "tag_format": "v{version}",
  "language": "en",
  "commit_message": "docs: add {version} changelog entries",
  "changelog": { "path": "CHANGELOG.md", "heading": "## [{version}] - {date}", "date_format": "yyyy-MM-dd", "entry_marker": "- ", "order": "newest-first", "grouped": true, "group_heading": "### {name}" },
  "pr": null,
  "release": { "title": "v{version} — {summary}", "notes_header": null, "entry_marker": "- ", "grouped": true },
  "content_source": "diff",
  "detected_at": "2026-08-01",
  "detected_from": ["release flow: stated by user — no release PR in history", "tags v0.9.0/v0.8.0", "CHANGELOG.md 0.9.0/0.8.0"]
}
```

Keep `detected_from` — when a convention later looks wrong, it says what the inference was
built on, and for `pr` it says whether the user was asked.

**`.claude/ship.json` is not a fallback path.** It was the pre-v1.0 location and is not read.
If one exists, mention it and offer to re-detect; do not parse it.

---

## 4. Re-detection

Re-run detection when the user says the conventions changed, when a required cached path no
longer exists, or when the user asks. A cache is a memo of what the repo did, not a contract:
if the project visibly moved on, re-read it rather than forcing the old shape onto a file
that no longer matches.

Re-detection asks about the release flow again only if the user requests it or if the
evidence now contradicts the cached value — for example, a `pr: null` project that has since
opened a release PR.
