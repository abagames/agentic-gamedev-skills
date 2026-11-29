#!/usr/bin/env bash

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd -P)"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/repository-tools-test.XXXXXX")"
FAILURES=0

cleanup() {
  rm -rf -- "$TEST_ROOT"
}
trap cleanup EXIT

pass() {
  printf 'ok - %s\n' "$1"
}

fail() {
  printf 'not ok - %s\n' "$1" >&2
  FAILURES=$((FAILURES + 1))
}

run_test() {
  local name="$1"
  shift
  if "$@"; then
    pass "$name"
  else
    fail "$name"
  fi
}

make_installer_fixture() {
  local root="$1"
  mkdir -p "$root/tools" "$root/.agents/skills" "$root/tmp"
  cp "$REPO_ROOT/tools/install-external-skills.sh" "$root/tools/"
}

make_mock_curl() {
  local bin_dir="$1"
  mkdir -p "$bin_dir"
  cat >"$bin_dir/curl" <<'MOCK'
#!/usr/bin/env bash
set -u
output=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    -o|--output)
      output="$2"
      shift 2
      ;;
    *)
      shift
      ;;
  esac
done
[ -n "$output" ] || exit 64
mkdir -p "$(dirname "$output")"
case "${MOCK_CURL_MODE:-success}" in
  fail)
    printf '%s\n' partial-download >"$output"
    exit 23
    ;;
  invalid)
    printf '%s\n' '---' 'name: invalid' '---' >"$output"
    exit 0
    ;;
esac
cat >"$output" <<'SKILL'
---
name: downloaded
description: Downloaded fixture.
---
SKILL
MOCK
  chmod +x "$bin_dir/curl"
}

make_mock_git() {
  local bin_dir="$1"
  mkdir -p "$bin_dir"
  cat >"$bin_dir/git" <<'MOCK'
#!/usr/bin/env bash
set -u
case "${1:-}" in
  clone)
    destination="${!#}"
    mkdir -p "$destination/skills/systematic-debugging"
    cat >"$destination/skills/systematic-debugging/SKILL.md" <<'SKILL'
---
name: systematic-debugging
description: Downloaded fixture.
---
SKILL
    ;;
  sparse-checkout)
    ;;
  *)
    exit 64
    ;;
esac
MOCK
  chmod +x "$bin_dir/git"
}

make_failing_cp() {
  local bin_dir="$1"
  cat >"$bin_dir/cp" <<'MOCK'
#!/usr/bin/env bash
exit 74
MOCK
  chmod +x "$bin_dir/cp"
}

make_failing_final_mv() {
  local bin_dir="$1"
  cat >"$bin_dir/mv" <<'MOCK'
#!/usr/bin/env bash
set -u
source_path="${@: -2:1}"
dest_path="${@: -1}"
if [[ "$source_path" == */.install-*/payload ]] \
  && [ "$dest_path" = "${MOCK_MV_FAIL_DEST:-}" ]; then
  exit 75
fi
exec /usr/bin/mv "$@"
MOCK
  chmod +x "$bin_dir/mv"
}

write_original_skill() {
  local dest="$1"
  mkdir -p "$dest"
  cat >"$dest/SKILL.md" <<'SKILL'
---
name: original
description: Original fixture that must survive a failed update.
---
SKILL
}

no_installer_artifacts() {
  local skills_dir="$1"
  [ -z "$(find "$skills_dir" -mindepth 1 -maxdepth 1 \
    \( -name '.install-*' -o -name '.backup-*' \) -print -quit)" ]
}

test_single_file_failure_preserves_existing() {
  local root="$TEST_ROOT/single-failure"
  local mock_bin="$root/mock-bin"
  make_installer_fixture "$root"
  make_mock_curl "$mock_bin"
  write_original_skill "$root/.agents/skills/empirical-prompt-tuning"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" MOCK_CURL_MODE=fail \
    "$root/tools/install-external-skills.sh" empirical-prompt-tuning \
    >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -ne 0 ] \
    && grep -q '^name: original$' \
      "$root/.agents/skills/empirical-prompt-tuning/SKILL.md" \
    && no_installer_artifacts "$root/.agents/skills"
}

test_subtree_copy_failure_preserves_existing() {
  local root="$TEST_ROOT/subtree-failure"
  local mock_bin="$root/mock-bin"
  make_installer_fixture "$root"
  make_mock_git "$mock_bin"
  make_failing_cp "$mock_bin"
  write_original_skill "$root/.agents/skills/systematic-debugging"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" \
    "$root/tools/install-external-skills.sh" systematic-debugging \
    >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -ne 0 ] \
    && grep -q '^name: original$' \
      "$root/.agents/skills/systematic-debugging/SKILL.md" \
    && no_installer_artifacts "$root/.agents/skills"
}

test_invalid_payload_preserves_existing() {
  local root="$TEST_ROOT/invalid-payload"
  local mock_bin="$root/mock-bin"
  make_installer_fixture "$root"
  make_mock_curl "$mock_bin"
  write_original_skill "$root/.agents/skills/empirical-prompt-tuning"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" MOCK_CURL_MODE=invalid \
    "$root/tools/install-external-skills.sh" empirical-prompt-tuning \
    >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -ne 0 ] \
    && grep -q '^name: original$' \
      "$root/.agents/skills/empirical-prompt-tuning/SKILL.md" \
    && no_installer_artifacts "$root/.agents/skills"
}

test_final_move_failure_restores_existing() {
  local root="$TEST_ROOT/final-move-failure"
  local mock_bin="$root/mock-bin"
  local dest="$root/.agents/skills/empirical-prompt-tuning"
  make_installer_fixture "$root"
  make_mock_curl "$mock_bin"
  make_failing_final_mv "$mock_bin"
  write_original_skill "$dest"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" MOCK_CURL_MODE=success \
    MOCK_MV_FAIL_DEST="$dest" \
    "$root/tools/install-external-skills.sh" empirical-prompt-tuning \
    >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -ne 0 ] \
    && grep -q '^name: original$' "$dest/SKILL.md" \
    && no_installer_artifacts "$root/.agents/skills"
}

test_successful_single_file_install() {
  local root="$TEST_ROOT/single-success"
  local mock_bin="$root/mock-bin"
  make_installer_fixture "$root"
  make_mock_curl "$mock_bin"
  write_original_skill "$root/.agents/skills/empirical-prompt-tuning"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" MOCK_CURL_MODE=success \
    "$root/tools/install-external-skills.sh" empirical-prompt-tuning \
    >"$root/output.log" 2>&1 \
    && grep -q '^name: downloaded$' \
      "$root/.agents/skills/empirical-prompt-tuning/SKILL.md" \
    && no_installer_artifacts "$root/.agents/skills"
}

test_successful_subtree_install() {
  local root="$TEST_ROOT/subtree-success"
  local mock_bin="$root/mock-bin"
  make_installer_fixture "$root"
  make_mock_git "$mock_bin"
  write_original_skill "$root/.agents/skills/systematic-debugging"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" \
    "$root/tools/install-external-skills.sh" systematic-debugging \
    >"$root/output.log" 2>&1 \
    && grep -q '^name: systematic-debugging$' \
      "$root/.agents/skills/systematic-debugging/SKILL.md" \
    && grep -q '^description: Downloaded fixture.$' \
      "$root/.agents/skills/systematic-debugging/SKILL.md" \
    && no_installer_artifacts "$root/.agents/skills"
}

test_default_install_skips_reference_only_skills() {
  local root="$TEST_ROOT/default-success"
  local mock_bin="$root/mock-bin"
  make_installer_fixture "$root"
  make_mock_curl "$mock_bin"
  make_mock_git "$mock_bin"

  PATH="$mock_bin:$PATH" TMPDIR="$root/tmp" MOCK_CURL_MODE=success \
    "$root/tools/install-external-skills.sh" >"$root/output.log" 2>&1 \
    && grep -q '^name: downloaded$' \
      "$root/.agents/skills/empirical-prompt-tuning/SKILL.md" \
    && [ ! -e "$root/.agents/skills/systematic-debugging" ] \
    && no_installer_artifacts "$root/.agents/skills"
}

test_unknown_target_fails() {
  local root="$TEST_ROOT/unknown-target"
  make_installer_fixture "$root"

  "$root/tools/install-external-skills.sh" definitely-not-a-real-skill \
    >"$root/output.log" 2>&1
  [ "$?" -ne 0 ]
}

test_path_like_target_is_rejected() {
  local root="$TEST_ROOT/path-target"
  make_installer_fixture "$root"
  printf '%s\n' untouched >"$root/victim"

  "$root/tools/install-external-skills.sh" ../../victim \
    >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -eq 2 ] \
    && grep -q '^invalid skill name:' "$root/output.log" \
    && grep -q '^untouched$' "$root/victim"
}

test_symlinked_skills_directory_is_rejected() {
  local root="$TEST_ROOT/symlinked-skills"
  mkdir -p "$root/tools" "$root/.agents" "$root/outside"
  cp "$REPO_ROOT/tools/install-external-skills.sh" "$root/tools/"
  ln -s "$root/outside" "$root/.agents/skills"

  "$root/tools/install-external-skills.sh" definitely-not-a-real-skill \
    >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -eq 2 ] \
    && grep -q '^refusing symlinked skills directory:' "$root/output.log"
}

make_readme_fixture() {
  local root="$1"
  mkdir -p "$root/tools" "$root/.agents/skills/local-skill" \
    "$root/.agents/skills/godot-tweening"
  cp "$REPO_ROOT/tools/check-readme-skills.sh" "$root/tools/"
  cat >"$root/.agents/skills/local-skill/SKILL.md" <<'SKILL'
---
name: local-skill
description: Fixture skill.
---
SKILL
  cat >"$root/README.md" <<'README'
| Skill | Purpose |
| --- | --- |
| `local-skill` | Fixture |

## External Skill References

- [`external-one`](https://example.com): Fixture.
README
  cat >"$root/.gitignore" <<'GITIGNORE'
.agents/skills/external-one/
.agents/skills/godot-*/
GITIGNORE
}

test_readme_check_accepts_external_glob() {
  local root="$TEST_ROOT/readme-glob"
  make_readme_fixture "$root"
  "$root/tools/check-readme-skills.sh" >"$root/output.log" 2>&1
}

test_readme_check_requires_exact_external_entry() {
  local root="$TEST_ROOT/readme-external"
  make_readme_fixture "$root"
  sed -i '/external-one/d' "$root/README.md"

  "$root/tools/check-readme-skills.sh" >"$root/output.log" 2>&1
  [ "$?" -ne 0 ]
}

test_readme_check_ignores_directory_without_skill_entrypoint() {
  local root="$TEST_ROOT/readme-empty-directory"
  make_readme_fixture "$root"
  mkdir -p "$root/.agents/skills/unfinished-skill/references"

  "$root/tools/check-readme-skills.sh" >"$root/output.log" 2>&1
}

test_readme_check_accepts_matching_translated_readme() {
  local root="$TEST_ROOT/readme-ja-in-sync"
  make_readme_fixture "$root"
  cp "$root/README.md" "$root/README.ja.md"

  "$root/tools/check-readme-skills.sh" >"$root/output.log" 2>&1
}

test_readme_check_detects_translated_readme_drift() {
  local root="$TEST_ROOT/readme-ja-drift"
  make_readme_fixture "$root"
  sed '/local-skill/d' "$root/README.md" >"$root/README.ja.md"

  "$root/tools/check-readme-skills.sh" >"$root/output.log" 2>&1
  local status=$?

  [ "$status" -ne 0 ] \
    && grep -q 'not mentioned in README.ja.md:' "$root/output.log" \
    && ! grep -q 'not mentioned in README.md:' "$root/output.log"
}

make_content_fixture() {
  local root="$1"
  mkdir -p "$root/.agents/skills"
  cp -R "$REPO_ROOT/.agents/skills/refining-game-prototypes" \
    "$REPO_ROOT/.agents/skills/evaluating-gameplay-balance" "$root/.agents/skills/"
}

# Plant one defect in a copy of real skills; the check must name it.
content_check_catches() {
  local name="$1" file="$2" from="$3" to="$4" expected="$5"
  local root="$TEST_ROOT/content-$name"
  make_content_fixture "$root"
  python3 - "$root/.agents/skills/$file" "$from" "$to" <<'PY' || return 1
import sys
path, old, new = sys.argv[1:]
text = open(path, encoding="utf-8").read()
if old not in text:
    sys.exit("fixture text not found: " + old)
open(path, "w", encoding="utf-8").write(text.replace(old, new, 1))
PY
  python3 "$REPO_ROOT/tools/check-skill-content.py" --repo "$root" >"$root/output.log" 2>&1
  [ "$?" -eq 1 ] && grep -qF "$expected" "$root/output.log"
}

make_version_fixture() {
  local root="$1"
  mkdir -p "$root/plugin-bundles" "$root/plugins/demo"
  printf '{"version": "0.1.9"}\n' >"$root/plugin-bundles/demo.json"
  printf 'one\n' >"$root/plugins/demo/a.md"
  git -C "$root" init -q -b main \
    && git -C "$root" add . \
    && git -C "$root" -c user.name=t -c user.email=t@example.invalid \
      -c commit.gpgsign=false commit -qm base
}

version_check_exits() {
  local root="$1" expected="$2" version="$3"
  printf '{"version": "%s"}\n' "$version" >"$root/plugin-bundles/demo.json"
  python3 "$REPO_ROOT/tools/check-plugin-versions.py" --repo "$root" --base main \
    >"$root.log" 2>&1
  [ "$?" -eq "$expected" ]
}

test_version_check_requires_bump_for_changed_payload() {
  local root="$TEST_ROOT/versions"
  make_version_fixture "$root" || return 1
  version_check_exits "$root" 0 0.1.9 || return 1
  printf 'new\n' >"$root/plugins/demo/b.md"
  version_check_exits "$root" 1 0.1.9 || return 1
  rm "$root/plugins/demo/b.md"
  printf 'two\n' >"$root/plugins/demo/a.md"
  version_check_exits "$root" 1 0.1.9 || return 1
  version_check_exits "$root" 1 0.1.8 || return 1
  version_check_exits "$root" 0 0.1.10 || return 1
  python3 "$REPO_ROOT/tools/check-plugin-versions.py" --repo "$root" --base absent \
    >"$root.log" 2>&1
  [ "$?" -eq 2 ]
}

test_content_check_accepts_real_skills() {
  python3 "$REPO_ROOT/tools/check-skill-content.py" --repo "$REPO_ROOT"
}

test_content_check_catches_planted_defects() {
  local balance=evaluating-gameplay-balance refine=refining-game-prototypes ok=0
  content_check_catches file "$balance/SKILL.md" \
    references/build-choice-checks.md references/absent.md "missing file" || ok=1
  content_check_catches heading "$balance/references/simulation-harness.md" \
    "### Comparing runs" "### Comparing" "no heading 'Comparing runs'" || ok=1
  content_check_catches section "$balance/references/log-contract.md" \
    "section 6.1" "section 9.9" "no section 9.9" || ok=1
  content_check_catches question "$refine/references/stage-checks.md" \
    "Is every threat a real danger?" "Is every threat dangerous?" "quoted question not in" || ok=1
  content_check_catches quotes "$refine/SKILL.md" \
    "reviewer. Use" 'reviewer. "Use' "unescaped double quote" || ok=1
  content_check_catches long "$refine/SKILL.md" "Drives a playable" \
    "$(printf 'x%.0s' {1..1100})" "(limit 1024)" || ok=1
  content_check_catches name "$refine/SKILL.md" \
    "name: refining-game-prototypes" "name: refining" "does not match the directory" || ok=1
  return "$ok"
}

run_test "failed single-file update preserves the installed skill" \
  test_single_file_failure_preserves_existing
run_test "failed subtree copy preserves the installed skill" \
  test_subtree_copy_failure_preserves_existing
run_test "invalid downloaded payload preserves the installed skill" \
  test_invalid_payload_preserves_existing
run_test "failed final move restores the installed skill" \
  test_final_move_failure_restores_existing
run_test "successful single-file update installs validated content" \
  test_successful_single_file_install
run_test "successful subtree update installs validated content" \
  test_successful_subtree_install
run_test "default installer run skips reference-only skills" \
  test_default_install_skips_reference_only_skills
run_test "unknown installer target exits non-zero" \
  test_unknown_target_fails
run_test "path-like installer target is rejected" \
  test_path_like_target_is_rejected
run_test "symlinked skills directory is rejected" \
  test_symlinked_skills_directory_is_rejected
run_test "README check treats matching glob directories as external" \
  test_readme_check_accepts_external_glob
run_test "README check requires exact external entries" \
  test_readme_check_requires_exact_external_entry
run_test "README check ignores directories without SKILL.md" \
  test_readme_check_ignores_directory_without_skill_entrypoint
run_test "README check accepts an in-sync README.ja.md" \
  test_readme_check_accepts_matching_translated_readme
run_test "README check reports README.ja.md drift" \
  test_readme_check_detects_translated_readme_drift
run_test "version check requires a bump for a changed payload" \
  test_version_check_requires_bump_for_changed_payload
run_test "content check accepts the repository skills" \
  test_content_check_accepts_real_skills
run_test "content check catches each planted defect" \
  test_content_check_catches_planted_defects

if [ "$FAILURES" -ne 0 ]; then
  printf '%s test(s) failed\n' "$FAILURES" >&2
  exit 1
fi

printf 'all repository tool tests passed\n'
