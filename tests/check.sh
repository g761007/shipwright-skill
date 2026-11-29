#!/bin/sh
# Grade a Shipwright run, or assert the skill's static invariants.
#
#   tests/check.sh --skill
#   tests/check.sh <case> <produced-file>
#   tests/check.sh --list
#
# The producer is a language model, so it is not deterministic. The grader is,
# which is the point: everything checked here is a grep, and a grep gives the
# same answer twice.
#
# Two scoping rules, both learned the hard way. A document that *forbids* a
# string must contain that string, so path and trigger-phrase checks read only
# the places where the string would be load-bearing: fenced code blocks for
# commands, comment-stripped YAML for manifest fields. A naive whole-file grep
# turns every prohibition into a failure.
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/.." && pwd)
skill_dir="$root/shipwright"
cases_dir="$here/cases"

fail=0
ok()  { printf '  ok    %s\n' "$1"; }
bad() { printf '  FAIL  %s\n' "$1"; fail=1; }

usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; }

# ---------------------------------------------------------------- extractors

# The YAML frontmatter of SKILL.md, without its --- fences.
frontmatter() {
	awk 'BEGIN{n=0} /^---$/{n++; next} n==1' "$skill_dir/SKILL.md"
}

# One frontmatter field, including folded continuation lines.
fm_field() {
	frontmatter | awk -v key="$1" '
		$0 ~ "^" key ":"            { f = 1; print; next }
		f && /^[A-Za-z][A-Za-z-]*:/ { f = 0 }
		f                           { print }
	'
}

# Only the contents of fenced code blocks — what an agent would actually run.
code_fences() {
	awk 'BEGIN{f=0} /^```/{f=!f; next} f' "$@"
}

# The manifest with comments removed, so only field values remain.
manifest_values() {
	sed 's/#.*//' "$skill_dir/agents/openai.yaml"
}

# Everything a user might say about a release. Neither description may contain
# any of it: on hosts with no invocation-control field, prose is the only lever
# that keeps this skill user-invoked.
trigger_phrases() {
	cat <<-'EOF'
		use (this )?when
		use (this )?whenever
		whenever the user
		help me
		if the user (asks|wants|mentions)
		ship it
		cut a release
		tag this version
		準備發版
		發佈新版本
		更新 CHANGELOG
	EOF
}

# --------------------------------------------------------------- skill checks

check_skill() {
	printf 'skill\n'

	# --- frontmatter completeness
	for key in name description disable-model-invocation argument-hint; do
		if frontmatter | grep -qE "^$key:"; then
			ok "frontmatter has $key"
		else
			bad "frontmatter is missing $key"
		fi
	done

	if frontmatter | grep -qE '^disable-model-invocation:[[:space:]]*true[[:space:]]*$'; then
		ok "disable-model-invocation is true"
	else
		bad "disable-model-invocation must be exactly true — the skill is user-invoked"
	fi

	# --- trigger phrases in either description
	desc=$(fm_field description)
	[ -n "$desc" ] || bad "no description found in SKILL.md frontmatter"

	hit=
	trigger_phrases | while IFS= read -r p; do
		[ -n "$p" ] || continue
		if printf '%s' "$desc" | grep -qiE -- "$p"; then
			printf '  FAIL  SKILL.md description carries a trigger phrase: %s\n' "$p"
			printf 'x' >>"$tmp/hits"
		fi
	done
	[ -s "$tmp/hits" ] && fail=1 || ok "SKILL.md description carries no trigger phrase"
	: >"$tmp/hits"

	values=$(manifest_values)
	trigger_phrases | while IFS= read -r p; do
		[ -n "$p" ] || continue
		if printf '%s' "$values" | grep -qiE -- "$p"; then
			printf '  FAIL  openai.yaml carries a trigger phrase in a field value: %s\n' "$p"
			printf 'x' >>"$tmp/hits"
		fi
	done
	[ -s "$tmp/hits" ] && fail=1 || ok "openai.yaml field values carry no trigger phrase"
	: >"$tmp/hits"

	# --- no host-specific paths in anything an agent would run
	if code_fences "$skill_dir/SKILL.md" "$skill_dir"/references/*.md \
		| grep -qE '~/\.claude|\$HOME/\.claude'; then
		bad "a command hardcodes a path under ~/.claude — this skill is agent-neutral"
	else
		ok "no ~/.claude path in any command"
	fi

	if code_fences "$skill_dir/SKILL.md" "$skill_dir"/references/*.md \
		| grep -qE '\.claude/ship\.json'; then
		bad "a command reads .claude/ship.json — the pre-v1.0 cache is not a fallback"
	else
		ok "no command reads the pre-v1.0 cache path"
	fi

	if grep -rqE 'skills/ship' "$skill_dir"; then
		bad "the skill names skills/ship — the install unit is shipwright/"
	else
		ok "no nested install path named"
	fi

	# /ship is Claude Code's built-in command now. The flanking classes keep
	# .claude/ship.json, which the skill names only to forbid it, out of the match.
	if grep -rqE '(^|[^A-Za-z0-9_.-])/ship([^A-Za-z0-9_.-]|$)' "$skill_dir"; then
		bad "the skill names /ship — the command is /shipwright"
	else
		ok "the retired /ship command is not named"
	fi

	if grep -rq 'GIT_WORKLOG_HOME' "$skill_dir" &&
		! grep -rq 'Do not use `GIT_WORKLOG_HOME`' "$skill_dir"; then
		bad "GIT_WORKLOG_HOME appears without the warning that it is not the install dir"
	else
		ok "GIT_WORKLOG_HOME is only mentioned to forbid it"
	fi

	# --- references resolve
	grep -rho 'references/[a-z-]*\.md' "$skill_dir" | sort -u | while IFS= read -r r; do
		if [ -f "$skill_dir/$r" ]; then
			printf '  ok    reference exists: %s\n' "$r"
		else
			printf '  FAIL  reference does not exist: %s\n' "$r"
			printf 'x' >>"$tmp/hits"
		fi
	done
	[ -s "$tmp/hits" ] && fail=1
	: >"$tmp/hits"

	# --- the commands the skill tells an agent to run
	# This is the compensating control for the case runner not observing real
	# tool calls: the shapes are asserted as text.
	fences=$(code_fences "$skill_dir/SKILL.md" "$skill_dir"/references/*.md)
	for form in \
		'gh pr list --head' \
		'gh pr create --base' \
		'gh pr edit' \
		'gh release create' \
		'gh release view' \
		'git tag --sort=-creatordate' \
		'--from-ref' \
		'--to-ref' \
		'git_worklog report'; do
		if printf '%s' "$fences" | grep -qF -- "$form"; then
			ok "command form present: $form"
		else
			bad "command form missing: $form"
		fi
	done

	# --- names and versions agree
	fm_name=$(fm_field name | sed 's/^name:[[:space:]]*//')
	yaml_name=$(manifest_values | awk -F': *' '/^name:/{print $2; exit}')
	yaml_cmd=$(manifest_values | awk -F': *' '/^command:/{print $2; exit}')
	yaml_ver=$(manifest_values | awk -F': *' '/^version:/{print $2; exit}')

	[ "$fm_name" = "$yaml_name" ] &&
		ok "name agrees: $fm_name" ||
		bad "name disagrees: SKILL.md says '$fm_name', openai.yaml says '$yaml_name'"

	[ "$yaml_cmd" = "/$fm_name" ] &&
		ok "command agrees: $yaml_cmd" ||
		bad "command should be /$fm_name, openai.yaml says '$yaml_cmd'"

	[ "$(basename "$skill_dir")" = "$fm_name" ] &&
		ok "directory name is the command name: $fm_name" ||
		bad "directory is $(basename "$skill_dir") but name is $fm_name — the directory wins"

	newest=$(grep -oE '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$root/CHANGELOG.md" 2>/dev/null |
		head -1 | tr -d '#[] ' || true)
	if [ -z "$newest" ]; then
		if grep -qE '^## \[Unreleased\]' "$root/CHANGELOG.md" 2>/dev/null; then
			ok "nothing released yet; CHANGELOG has [Unreleased] (manifest says $yaml_ver)"
		else
			bad "CHANGELOG has neither a released version nor [Unreleased]"
		fi
	elif [ "$newest" = "$yaml_ver" ]; then
		ok "version agrees: $yaml_ver"
	else
		bad "openai.yaml says $yaml_ver but CHANGELOG's newest release is $newest — bump the manifest"
	fi
}

# ---------------------------------------------------------------- case runner

# cases/<name>.expect holds one directive per line:
#   require: <extended regex>   must appear in the produced output
#   forbid:  <extended regex>   must not appear
# Blank lines and # comments are ignored. The forbid list is what makes
# "asked rather than inferred" testable at all.
#
# The produced output is flattened to a single line before grading, because a
# report wraps wherever it happens to wrap and a proximity pattern must survive
# a line break. Two consequences for .expect authors:
#
#   - Do not use ^ or $ anchors; there is one line.
#   - Never use an unbounded .* — on one line it spans the whole report and the
#     pattern matches almost anything. Bound it: .{0,60}
#
# And do not put two-letter words in a pattern. `so` matches inside
# "unresolved", which is how a correct report gets failed for inferring.
check_case() {
	name=$1
	produced=$2
	expect="$cases_dir/$name.expect"

	[ -f "$expect" ] || { printf 'no such case: %s\n' "$name" >&2; exit 2; }
	[ -f "$produced" ] || { printf 'no such file: %s\n' "$produced" >&2; exit 2; }

	flat="$tmp/flat"
	tr '\n' ' ' <"$produced" | tr -s '[:space:]' ' ' >"$flat"

	printf '%s\n' "$name"

	while IFS= read -r line; do
		case $line in
		''|'#'*) continue ;;
		require:*)
			pat=$(printf '%s' "$line" | sed 's/^require:[[:space:]]*//')
			if grep -qiE -- "$pat" "$flat"; then
				ok "present: $pat"
			else
				bad "missing: $pat"
			fi
			;;
		forbid:*)
			pat=$(printf '%s' "$line" | sed 's/^forbid:[[:space:]]*//')
			if grep -qiE -- "$pat" "$flat"; then
				bad "must not appear: $pat"
			else
				ok "absent: $pat"
			fi
			;;
		*)
			printf 'unrecognised directive in %s: %s\n' "$expect" "$line" >&2
			exit 2
			;;
		esac
	done <"$expect"
}

# --------------------------------------------------------------------- main

tmp=$(mktemp -d)
: >"$tmp/hits"
trap 'rm -rf "$tmp"' EXIT

case ${1:-} in
--skill) check_skill ;;
--list)  ls "$cases_dir" | sed 's/\.expect$//'; exit 0 ;;
-h|--help|'') usage; exit 0 ;;
-*) usage; exit 2 ;;
*)
	[ $# -ge 2 ] || { usage; exit 2; }
	check_case "$1" "$2"
	;;
esac

if [ "$fail" -ne 0 ]; then
	printf '\nFAILED\n'
	exit 1
fi
printf '\nok\n'
