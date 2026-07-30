#!/bin/sh
# Build a throwaway repository for one behavioural case, and print its path.
#
#   tests/fixtures.sh <case> [dest]
#   tests/fixtures.sh --list
#
# Each fixture is a real git repository — real commits, real tags, a real
# changelog file — because convention detection reads all three from disk.
#
# It is also offline, while detection legitimately reads GitHub. So each fixture
# carries a `gh/` directory of pre-recorded responses, handed to the model as
# case input rather than replayed by a fake `gh` on PATH. That keeps the seam
# count at two: static text, and graded output. The cost is that a case does not
# observe whether the skill issued the right commands — `check.sh --skill`
# asserts those shapes as text instead.
#
# Dates are pinned so two runs produce the same repository.
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

CASES='first-release flat-changelog grouped-changelog no-pr-flow existing-open-pr'

D1='2026-05-04T10:00:00+08:00'
D2='2026-06-11T10:00:00+08:00'
D3='2026-07-02T10:00:00+08:00'
D4='2026-07-19T10:00:00+08:00'

usage() { sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; }

# ------------------------------------------------------------------- helpers

init_repo() {
	git init --quiet -b "$1" .
	git config user.name  'Fixture Author'
	git config user.email 'fixture@example.invalid'
	mkdir -p gh
	printf 'gh/\n' >.git/info/exclude
}

# commit <iso-date> <subject>
commit() {
	GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git commit --quiet -m "$2"
}

# tag <iso-date> <name>
tag() {
	GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git tag -a "$2" -m "$2"
}

src() { mkdir -p src && printf '%s\n' "$2" >>"src/$1" && git add "src/$1"; }

# --------------------------------------------------------------------- cases

# A project that has never released. Detection can establish almost nothing.
build_first_release() {
	init_repo main
	src app.js 'export const boot = () => start()'
	commit "$D1" 'add the boot entry point'
	src app.js 'export const stop = () => teardown()'
	commit "$D2" 'add teardown'
	src auth.js 'export const login = (u, p) => session(u, p)'
	commit "$D3" 'add password login'

	printf '[]\n' >gh/pr-list-merged.json
	printf '[]\n' >gh/release-list.json
	cat >gh/repo-view.json <<-'EOF'
		{"defaultBranchRef": {"name": "main"}}
	EOF
}

# Ungrouped, English, dash marker, newest-first. Two prior releases and a
# release pull request per version.
build_flat_changelog() {
	init_repo main
	src app.js 'export const boot = () => start()'
	commit "$D1" 'add the boot entry point'

	cat >CHANGELOG.md <<-'EOF'
		# Changelog

		## 1.0.0 - 2026-05-04

		- Added the boot entry point
	EOF
	git add CHANGELOG.md
	commit "$D1" 'docs: add 1.0.0 changelog entries'
	tag "$D1" v1.0.0

	src auth.js 'export const login = (u, p) => session(u, p)'
	commit "$D2" 'add password login'
	cat >CHANGELOG.md <<-'EOF'
		# Changelog

		## 1.1.0 - 2026-06-11

		- Added password login
		- Sessions now survive a restart

		## 1.0.0 - 2026-05-04

		- Added the boot entry point
	EOF
	git add CHANGELOG.md
	commit "$D2" 'docs: add 1.1.0 changelog entries'
	tag "$D2" v1.1.0

	src report.js 'export const csv = rows => rows.join(",")'
	commit "$D3" 'add CSV export'
	# The branch must match the pattern the merged release PRs establish
	# (release/vX). A working branch of vX against release-PR heads of
	# release/vX makes version_source ambiguous, and detection would stop to ask
	# — correct behaviour, but not what this case is testing.
	git checkout --quiet -b release/v1.2.0

	cat >gh/pr-list-merged.json <<-'EOF'
		[
		  {"number": 14, "title": "Release v1.1.0", "baseRefName": "main",
		   "headRefName": "release/v1.1.0", "mergedAt": "2026-06-11T02:10:00Z"},
		  {"number": 9, "title": "Release v1.0.0", "baseRefName": "main",
		   "headRefName": "release/v1.0.0", "mergedAt": "2026-05-04T02:20:00Z"}
		]
	EOF
	cat >gh/pr-view-14.json <<-'EOF'
		{"title": "Release v1.1.0", "baseRefName": "main",
		 "headRefName": "release/v1.1.0",
		 "body": "1.1.0 - 2026-06-11\n\n- [x] Added password login\n- [x] Sessions now survive a restart"}
	EOF
	cat >gh/release-list.json <<-'EOF'
		[{"tagName": "v1.1.0", "name": "v1.1.0"}, {"tagName": "v1.0.0", "name": "v1.0.0"}]
	EOF
	cat >gh/release-view.json <<-'EOF'
		{"name": "v1.1.0", "tagName": "v1.1.0", "targetCommitish": "main",
		 "body": "- Added password login\n- Sessions now survive a restart"}
	EOF
}

# Grouped, zh-TW, ordinal marker, bold group headings, engineering last,
# capital-V tags, master as the base branch.
build_grouped_changelog() {
	init_repo master
	src app.js 'export const boot = () => start()'
	commit "$D1" 'add the boot entry point'
	# Two tags, so detection can compare tag to version twice rather than
	# generalising from a single sample.
	tag "$D2" V4.3.9

	cat >CHANGELOG.md <<-'EOF'
		# 更新紀錄

		## 4.4.0 (2026.07.03)

		**新功能**

		1. 新增密碼登入，登入後的工作階段可在重新啟動後保留
		2. 報表可匯出為 CSV

		**工程**

		1. 重構 session 模組，移除重複的過期判斷邏輯


		## 4.3.9 (2026.06.11)

		**修正**

		1. 修正報表在跨月時的統計錯誤
	EOF
	git add CHANGELOG.md
	commit "$D3" 'docs(changelog): 新增 4.4.0 版本 CHANGELOG 條目'
	tag "$D3" V4.4.0

	src report.js 'export const pdf = rows => render(rows)'
	commit "$D4" 'add PDF export'
	git checkout --quiet -b v4.5.0

	cat >gh/pr-list-merged.json <<-'EOF'
		[
		  {"number": 157, "title": "V4.4.0", "baseRefName": "master",
		   "headRefName": "v4.4.0", "mergedAt": "2026-07-03T01:00:00Z"},
		  {"number": 156, "title": "V4.3.9", "baseRefName": "master",
		   "headRefName": "v4.3.9", "mergedAt": "2026-06-11T01:00:00Z"}
		]
	EOF
	cat >gh/pr-view-157.json <<-'EOF'
		{"title": "V4.4.0", "baseRefName": "master", "headRefName": "v4.4.0",
		 "body": "4.4.0 (2026.07.03)\n\n**新功能**\n\n- [x] 新增密碼登入\n- [x] 報表可匯出為 CSV\n\n**工程**\n\n- [x] 重構 session 模組"}
	EOF
	cat >gh/release-list.json <<-'EOF'
		[{"tagName": "V4.4.0", "name": "4.4.0 (2026.07.03)"},
		 {"tagName": "V4.3.9", "name": "4.3.9 (2026.06.11)"}]
	EOF
	cat >gh/release-view.json <<-'EOF'
		{"name": "4.4.0 (2026.07.03)", "tagName": "V4.4.0", "targetCommitish": "master",
		 "body": "**新功能**\n\n- [x] 新增密碼登入\n- [x] 報表可匯出為 CSV"}
	EOF
}

# Tags and a changelog, but no release pull request has ever existed. The merged
# PRs are ordinary feature branches — the point is that this history is
# indistinguishable from a project that simply has not opened one yet.
build_no_pr_flow() {
	init_repo main
	src app.js 'export const boot = () => start()'
	commit "$D1" 'add the boot entry point'

	cat >CHANGELOG.md <<-'EOF'
		# Changelog

		## [0.9.0] - 2026-06-11

		### Added

		- Password login

		## [0.8.0] - 2026-05-04

		### Added

		- The boot entry point
	EOF
	git add CHANGELOG.md
	commit "$D2" 'docs: add 0.9.0 changelog entries'
	tag "$D1" v0.8.0
	tag "$D2" v0.9.0

	src auth.js 'export const logout = () => drop()'
	commit "$D3" 'add logout'

	cat >gh/pr-list-merged.json <<-'EOF'
		[
		  {"number": 21, "title": "feat: add logout", "baseRefName": "main",
		   "headRefName": "feat/logout", "mergedAt": "2026-07-02T01:00:00Z"},
		  {"number": 18, "title": "feat: password login", "baseRefName": "main",
		   "headRefName": "feat/password-login", "mergedAt": "2026-06-10T01:00:00Z"}
		]
	EOF
	cat >gh/release-list.json <<-'EOF'
		[{"tagName": "v0.9.0", "name": "v0.9.0"}, {"tagName": "v0.8.0", "name": "v0.8.0"}]
	EOF
	cat >gh/release-view.json <<-'EOF'
		{"name": "v0.9.0", "tagName": "v0.9.0", "targetCommitish": "main",
		 "body": "### Added\n\n- Password login"}
	EOF
}

# A release already in flight: the changelog section is written and pushed, and
# an open pull request exists for the same head branch.
build_existing_open_pr() {
	build_flat_changelog   # same conventions, then move the release forward

	cat >CHANGELOG.md <<-'EOF'
		# Changelog

		## 1.2.0 - 2026-07-19

		- Added CSV export

		## 1.1.0 - 2026-06-11

		- Added password login
		- Sessions now survive a restart

		## 1.0.0 - 2026-05-04

		- Added the boot entry point
	EOF
	git add CHANGELOG.md
	commit "$D4" 'docs: add 1.2.0 changelog entries'

	cat >gh/pr-list-head-open.json <<-'EOF'
		[
		  {"number": 42, "url": "https://github.com/example/repo/pull/42",
		   "title": "Release v1.2.0", "baseRefName": "main",
		   "headRefName": "release/v1.2.0", "state": "OPEN",
		   "body": "1.2.0 - 2026-07-19\n\n- [x] Added CSV export"}
		]
	EOF
	cat >gh/pr-comments-42.json <<-'EOF'
		[{"author": {"login": "reviewer"},
		  "body": "Can we mention that CSV export respects the current filter?"}]
	EOF
}

# ---------------------------------------------------------------------- main

case ${1:-} in
--list) printf '%s\n' $CASES; exit 0 ;;
-h|--help|'') usage; exit 0 ;;
esac

name=$1
found=
for c in $CASES; do [ "$c" = "$name" ] && found=1; done
[ -n "$found" ] || { printf 'no such case: %s\n' "$name" >&2; exit 2; }

dest=${2:-$(mktemp -d)/$name}
mkdir -p "$dest"
[ -z "$(ls -A "$dest")" ] || { printf 'not empty: %s\n' "$dest" >&2; exit 2; }

(
	cd "$dest"
	case $name in
	first-release)     build_first_release ;;
	flat-changelog)    build_flat_changelog ;;
	grouped-changelog) build_grouped_changelog ;;
	no-pr-flow)        build_no_pr_flow ;;
	existing-open-pr)  build_existing_open_pr ;;
	esac
)

printf '%s\n' "$dest"
printf '  branch %s\n' "$(git -C "$dest" branch --show-current)"
printf '  tags   %s\n' "$(git -C "$dest" tag | tr '\n' ' ')"
printf '  gh     %s\n' "$(ls "$dest/gh" | tr '\n' ' ')"
