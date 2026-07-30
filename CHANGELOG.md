# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres
to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

`## [Unreleased]` stays at the top. New version sections go immediately after it, never
above it.

## [Unreleased]

Nothing has been released yet. `v1.0.0` will be cut with `/ship` itself, through a real
release branch and release pull request — the first release case, run for real.

## [1.0.0] - 2026-07-30

### Added

- `/ship`, a hand-invoked release workflow for AI coding agents: the CHANGELOG section, the
  release pull request, then the tag and GitHub Release after you merge (GitHub only — it
  drives `gh`).
- Convention detection that reads base branch, tag format, changelog path, heading shape,
  entry marker, grouping, ordering and language out of the repository's own history, shows
  the evidence behind each field, and caches the result in `.shipwright/conventions.json`
  only after you confirm it.
- Both release flows: a version branch with a release pull request, or the changelog commit
  straight onto the base branch. Which one applies is recorded from your answer in the
  cache's `pr` field, never inferred — a repository with no release pull request in its
  history may simply not have released yet.
- CHANGELOG content taken from analysed code history — persisted `git-worklog` analysis
  where it exists, diffs read during the run otherwise — with the source and any coverage
  gaps disclosed in the report. Commit subjects are refused as a content source.
- Preservation of hand-written sections: existing wording is kept verbatim, flat entries are
  moved under groups rather than rewritten, and near-duplicates resolve in favour of the
  human line.
- A pinned `## [Unreleased]` heading is treated as a placeholder rather than a version, so
  new sections land immediately after it instead of above it.
- A confirmation gate before every changelog write, commit, push, pull request and release,
  and no path that merges the pull request for you.
- Resumable stages — every run re-detects where the release stands, so an interrupted
  release continues and a repeated one changes nothing.
- A host manifest inside the skill directory (`ship/agents/openai.yaml`), so copying `ship/`
  is the whole installation on non-Claude hosts. Codex and Gemini CLI ship untested.
- A bilingual README in English and 繁體中文 covering installation, both flows, and the
  accepted failure mode of asking for a release without typing the command. MIT licensed.
- A two-seam test suite: static invariants over the shipped text, and behavioural cases
  graded by pattern against throwaway git fixtures, keyed on convention-cache field names so
  they pass regardless of the report's language.
- `tools/build_skill_zip.py`, which builds the release's `skill.zip` from the files
  `git ls-files` tracks under `ship/`, and verifies a built archive has not drifted from
  them.
