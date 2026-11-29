# Tests

Shipwright ships no code. What can be tested is the text it ships and the output it
produces, so there are exactly two seams and no third one.

| Seam | Command | Determinism |
| --- | --- | --- |
| Static invariants over the shipped text | `sh tests/check.sh --skill` | Total. Every check is a grep. |
| Behavioural cases graded by pattern | `sh tests/check.sh <case> <produced-file>` | Producer is a model; grader is a grep. |

Stage 2 and stage 3 — creating a pull request and creating a release — are verified by hand
(§4). Automating them needs either a fake `gh` on `PATH` or a real remote repository per run,
and both were rejected: the first adds a third seam that has to track `gh`'s JSON shape, the
second needs network, credentials and a repository created under someone's account on every
run.

---

## 1. Static invariants

```bash
sh tests/check.sh --skill
```

Runs offline in about a second. It asserts the frontmatter is complete and
`disable-model-invocation` is exactly `true`; that neither description carries a trigger
phrase; that no command hardcodes a host-specific path; that every reference resolves; that
the command forms the skill instructs an agent to run are present; and that the skill name,
command, directory name and manifest version agree with each other and with `CHANGELOG.md`.

Two scoping rules are load-bearing, and both exist because the naive version failed:

- **Path and trigger-phrase checks read only where the string would be load-bearing** —
  fenced code blocks for commands, comment-stripped YAML for manifest fields. A document
  that *forbids* a string has to contain that string. `content-sources.md` says "Do not
  hardcode a path under `~/.claude/`"; `openai.yaml`'s comment lists the keywords it
  deliberately excludes. A whole-file grep turns every prohibition into a failure.
- **The version check is asymmetric before the first release.** With no released section in
  `CHANGELOG.md` it only requires `[Unreleased]` to exist. Afterwards it requires the
  manifest version to equal the newest released version — which means bumping
  `agents/openai.yaml` is part of cutting a release. That is deliberate: `/shipwright` does not
  edit version numbers in project configuration, so something has to notice.

## 2. Behavioural cases

```bash
sh tests/check.sh --list                       # the case names
sh tests/fixtures.sh <case>                    # build a throwaway repo, print its path
sh tests/check.sh <case> <produced-file>        # grade what the skill produced
```

The loop is manual because the producer is a model:

1. Build the fixture. It prints a path.
2. Point an agent at that path and run `/shipwright` (or the case's specific invocation).
3. Save the skill's output to a file.
4. Grade it.

Each fixture is a real git repository — real commits, real tags, a real changelog — because
detection reads all three from disk. It is also offline, while detection legitimately reads
GitHub, so each fixture carries a `gh/` directory of **pre-recorded responses** to hand the
agent as case input. Nothing intercepts a real `gh` call; that the skill asks for the right
data is asserted as text by seam 1 instead.

`gh/` is added to the fixture's `.git/info/exclude`, so it never appears as untracked noise
in a run that exercises "unrelated uncommitted files".

### The cases

| Case | Fixture | What it pins |
| --- | --- | --- |
| `first-release` | Commits, no tags, no changelog, no PRs | Nothing is invented; the missing fields are asked about; no predecessor is claimed |
| `flat-changelog` | Two releases, ungrouped English, dash marker | The existing shape is reproduced, not improved |
| `grouped-changelog` | zh-TW, ordinal marker, bold groups, `master` base | Deliberate choices survive a helpful tool |
| `no-pr-flow` | Tags and changelog, only feature PRs ever merged | The release flow is **asked**, never inferred |
| `existing-open-pr` | An open release PR on the head branch | It updates; it never opens a second |

### Writing an `.expect` file

One directive per line; `#` comments and blank lines ignored:

```
require: <extended regex>     must appear
forbid:  <extended regex>     must not appear
```

The `forbid` list is what makes "asked rather than inferred" testable at all — a report that
merely *mentions* both flows passes a `require`-only file even when it has already decided.

Three rules, each learned by writing a check that failed a correct report:

- **The produced file is flattened to one line before grading.** A report wraps wherever it
  wraps, and a proximity pattern has to survive a line break. So no `^` or `$` anchors.
- **Never use an unbounded `.*`.** On one line it spans the whole report and matches almost
  anything. Bound it: `.{0,60}`.
- **No two-letter words in a pattern.** An earlier `no-pr-flow` check forbade
  `(therefore|so|…)` and failed a correct report, because `so` matches inside
  *unre**so**lved*.

Target the claim, not the connective. `forbid: (does not|doesn't) use (them|pull requests)`
catches the conclusion; forbidding the word that introduces it catches prose.

### Key on field names, not prose

**The report is written in the user's conversation language, not the skill's.** The skill
body is English; a run in a Traditional Chinese session produces a Traditional Chinese
report. An `.expect` file full of English prose patterns therefore fails for half the people
who run it — which is how the first version of these files was written, and why
`require: engineering.{0,30}last` could never have passed here.

The fix is to assert on the **convention cache's field names and values**, which are fixed
identifiers regardless of report language:

| Instead of | Use |
| --- | --- |
| `engineering.{0,30}last` | `engineering_group_last.{0,14}true` |
| `traditional chinese` | `language.{0,14}"?zh-TW"?` |
| `ungrouped` | `grouped.{0,14}(false\|no)` |
| `the base branch is master` | `base_branch.{0,14}master` |

Some assertions are irreducibly prose — whether the skill *asked* about the release flow, or
proposed *updating* a pull request rather than creating one. Those get bilingual
alternation, and a case that adds a third language adds a third alternative. Concrete
identifiers are better wherever one exists: `#42` proves the right pull request was found in
any language.

## 3. The archive

```bash
python3 tools/build_skill_zip.py            # write ./skill.zip
python3 tools/build_skill_zip.py --verify   # check it matches what git tracks
```

It ships what `git ls-files` reports under `shipwright/`, so a dirty working tree or an editor
dropping cannot end up in a published release. `--verify` fails if the archive and the
tracked file list have drifted apart, which is the stale-zip failure.

## 4. Manual checklist

Run these against a throwaway GitHub repository before a release. Nothing here is automated.

- [ ] **Stage 2 create** — `/shipwright <version>` on a version branch with the changelog
      already committed opens exactly one pull request, with the body shape from the cache,
      after showing it and getting a yes.
- [ ] **Stage 2 update** — running it again edits that pull request instead of opening a
      second, and the review comments on it survive.
- [ ] **Stage 2 stop** — it reports the URL, states that merging is yours, and stops. It does
      not offer to merge.
- [ ] **Stage 3 pull-request flow** — after you merge, it creates the tag and release from
      the **merge commit**, on the base branch, after previewing the notes.
- [ ] **Stage 3 direct flow** — with `pr: null`, it creates them from the changelog commit on
      the base branch.
- [ ] **Idempotence** — running `/shipwright` again once the tag and release exist reports
      completion and changes nothing.
- [ ] **Branch protection** — with the base branch protected and `pr: null`, the push is
      rejected, the remote's message is reported verbatim, and no workaround is attempted.
- [ ] **No invocation** — ask for a release *without* typing `/shipwright` and confirm the
      skill does not start. This is the documented failure mode, not a bug; the check is that
      the skill stays out of it.
