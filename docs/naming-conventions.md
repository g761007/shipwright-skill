# Naming Conventions

The canonical names for this project. Anything that names the product, the skill, the
command, or a data directory must match this document. Where this file and `CONTEXT.md`
overlap, this file wins.

## Product

| | |
| --- | --- |
| Brand name | **Shipwright** |
| Repository | `shipwright-skill` (`github.com/g761007/shipwright-skill`) |

Write the brand as `Shipwright` in prose. Never `shipwright`, `Ship-Wright`, or
`ShipWright` outside of an identifier that requires the slug form.

The repository carries a `-skill` suffix and the brand does not. That is deliberate:
`Shipwright` is a crowded name on GitHub, and two of the projects holding it —
`shipwright-io/build` and `6si/shipwright` — sit in the same build-and-ship semantic space.
`shipwright-skill` disambiguates without giving up the brand.

## Skill

| | |
| --- | --- |
| Skill directory | `ship/` |
| Skill `name` (SKILL.md frontmatter) | `ship` |
| Display name (`agents/openai.yaml`) | `Shipwright` |
| Invocation | `/ship` |

**The directory name is the invocation name.** In Claude Code, a skill installed at
`~/.claude/skills/<dir>/SKILL.md` takes its command name from `<dir>`; the frontmatter
`name` is only the display name shown in skill listings and [defaults to the directory
name][skills-docs]. Renaming one without the other does not rename the command — it just
makes the docs lie. The two must move together, in the same commit.

(The one exception is a plugin-root `SKILL.md`, where `name` does set the command name
because there is no skill directory to take it from. That is not how this skill ships, and
the plugin channel is out of scope for v1.)

[skills-docs]: https://code.claude.com/docs/en/skills

### The brand and the command differ on purpose

`Shipwright` is the product; `ship` is the command. A short verb is what a release command
should be, and it matches the sibling `commit-skill` → `/commit` shape. The cost is that a
directory named `ship/` in someone's skills folder does not announce where it came from, so
the brand is carried *inside* the directory instead: the skill body's title and the host
manifest's `display_name` both say `Shipwright`.

## Directories and files

| | |
| --- | --- |
| Install unit | `ship/` — this whole directory is the skill |
| Skill entrypoint | `ship/SKILL.md` |
| Host manifest | `ship/agents/openai.yaml` |
| On-demand references | `ship/references/` |
| Convention cache (in a user's repo) | `.shipwright/conventions.json` |
| Release archive | `skill.zip`, attached to each GitHub Release |

The cache directory is `.shipwright`, not `.claude` and not `.ship`. It belongs to
Shipwright rather than to any agent, and the brand slug is what makes that legible.

There is **no** user-level state directory and **no** environment variable. Everything
Shipwright remembers is the one per-repository cache file; anything machine-specific — such
as where `git-worklog` is installed — is resolved fresh on each run rather than persisted,
because the cache is a file teams are invited to commit.

## Retired names

| Name | Status |
| --- | --- |
| `.claude/ship.json` | The pre-v1.0 cache path. **Not read, not migrated.** The skill was never published, so the only holder of an old cache is the author. |
| `skills/ship/` | Never existed as a real path. An early install instruction named it; corrected to `ship/`. |

Neither is a compatibility surface. If you find a reference to either, it is a bug.

## Versions

| | |
| --- | --- |
| Product / release version | `agents/openai.yaml` `version:`, git tags, `CHANGELOG.md` |
| Tag format | `v{version}` — lowercase `v` |
| Release title | `v{version} — <descriptive summary>` |

These three must agree. A static test asserts it, because a rename or a version bump that
lands in only some of them is invisible until someone downloads the wrong thing.

Note the asymmetry with the convention cache: `tag_format` in a *user's* cache is whatever
*their* repository does — frequently `V{version}` with a capital `V`, or no prefix at all.
The table above is Shipwright's own convention for its own releases, and must never be
imposed on a repository being released.

## Form summary

| Context | Form | Example |
| --- | --- | --- |
| Prose / display | Title Case | `Shipwright` |
| Repository | kebab-case | `shipwright-skill` |
| Skill directory, command, cache dir | lowercase | `ship`, `/ship`, `.shipwright` |
