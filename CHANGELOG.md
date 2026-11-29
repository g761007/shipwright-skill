# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres
to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

`## [Unreleased]` stays at the top. New version sections go immediately after it, never
above it.

## [Unreleased]

## [2.0.0] - 2026-11-29

### Added

- Installation through the skills CLI (`npx skills add g761007/shipwright-skill`), now the
  recommended path, for a project, globally, or as a list-only preview. The README keeps
  the CLI's 75+ agent reach apart from the hosts Shipwright has actually been tested on.
- Upgrade notes for 1.x installs in both README languages: where each install method left
  the old `ship` directory, and the pasted release rule in `CLAUDE.md` or `AGENTS.md` that
  still names `/ship`.
- A static check that fails if the retired `/ship` command reappears in the skill.

### Changed

- **Breaking:** the command is now `/shipwright` and the install directory `shipwright/`,
  because Claude Code added a built-in `/ship`. Installing 2.0.0 does not remove a 1.x copy
  under `ship/`; delete it by hand, or two commands answer to `/ship`.
- `ship` is no longer a keyword in the host manifest, so ordinary talk about shipping is
  less likely to start a release on hosts that can auto-trigger skills.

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
