#!/bin/sh
# Audit a Vim9 plugin repository against the vim9-projects checklist.
# Usage: sh scripts/audit.sh /path/to/plugin [--skip-tests] [--skip-startup]
# Prints a Markdown table. Exit status is 1 when any required check fails.

set -eu

ROOT=""
SKIP_TESTS=0
SKIP_STARTUP=0

for arg in "$@"; do
  case "$arg" in
    --skip-tests) SKIP_TESTS=1 ;;
    --skip-startup) SKIP_STARTUP=1 ;;
    --help|-h)
      echo "Usage: sh scripts/audit.sh /path/to/plugin [--skip-tests] [--skip-startup]"
      exit 0
      ;;
    -*)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
    *)
      if [ -n "$ROOT" ]; then
        echo "Only one repository path is supported." >&2
        exit 2
      fi
      ROOT=$arg
      ;;
  esac
done

if [ -z "$ROOT" ]; then
  echo "Usage: sh scripts/audit.sh /path/to/plugin [--skip-tests] [--skip-startup]" >&2
  exit 2
fi

if [ ! -d "$ROOT" ]; then
  echo "Not a directory: $ROOT" >&2
  exit 2
fi

ROOT=$(CDPATH= cd -- "$ROOT" && pwd)
VINTER_EXCLUDE="test,tests,benchmark,website,example,vendor,fixtures"
REQUIRED_FAIL=0
RECOMMENDED_FAIL=0
ROWS=""
NEXT=""

add_row() {
  id=$1
  level=$2
  result=$3
  detail=$4
  ROWS="${ROWS}| ${id} | ${level} | ${result} | ${detail} |
"
  if [ "$result" = fail ] && [ "$level" = required ]; then
    REQUIRED_FAIL=1
  fi
  if [ "$level" = recommended ] && { [ "$result" = fail ] || [ "$result" = warn ]; }; then
    RECOMMENDED_FAIL=1
  fi
}

run_with_timeout() {
  seconds=$1
  shift
  if have timeout; then
    timeout "$seconds" "$@"
  elif have gtimeout; then
    gtimeout "$seconds" "$@"
  else
    "$@"
  fi
}

add_next() {
  NEXT="${NEXT}$1
"
}

have() {
  command -v "$1" >/dev/null 2>&1
}

# Runtime Vim files that should be Vim9 script. ftdetect is checked separately.
runtime_vim_files() {
  for dir in plugin autoload ftplugin syntax colors after compiler indent; do
    if [ -d "$ROOT/$dir" ]; then
      find "$ROOT/$dir" -type f -name '*.vim' | sort
    fi
  done
}

first_command() {
  # First non-empty, non-comment line. Legacy comments use ".
  awk '
    /^[[:space:]]*$/ { next }
    /^[[:space:]]*"/ { next }
    { print; exit }
  ' "$1"
}

is_colorscheme() {
  [ -d "$ROOT/colors" ] && [ ! -d "$ROOT/plugin" ]
}

# --- vim9-sources ---
missing_vim9=""
runtime_count=0
runtime_list=$(runtime_vim_files || true)
if [ -n "$runtime_list" ]; then
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    runtime_count=$((runtime_count + 1))
    cmd=$(first_command "$file")
    case "$cmd" in
      vim9script|vim9script\ *) ;;
      *)
        rel=${file#"$ROOT"/}
        missing_vim9="${missing_vim9}${rel} "
        ;;
    esac
  done <<EOF
$runtime_list
EOF
fi

if [ "$runtime_count" -eq 0 ]; then
  add_row vim9-sources required fail "no runtime .vim files found"
  add_next "Add Vim9 sources under plugin/, autoload/, or colors/."
elif [ -n "$missing_vim9" ]; then
  add_row vim9-sources required fail "missing vim9script: ${missing_vim9}"
  add_next "Start each runtime script with vim9script."
else
  add_row vim9-sources required pass "${runtime_count} runtime files start with vim9script"
fi

if [ -d "$ROOT/ftdetect" ]; then
  legacy_ftdetect=""
  for file in "$ROOT"/ftdetect/*.vim; do
    [ -f "$file" ] || continue
    cmd=$(first_command "$file")
    case "$cmd" in
      vim9script|vim9script\ *) ;;
      *) legacy_ftdetect="${legacy_ftdetect}$(basename "$file") " ;;
    esac
  done
  if [ -n "$legacy_ftdetect" ]; then
    add_row ftdetect recommended warn "legacy ftdetect allowed: ${legacy_ftdetect}"
  fi
fi

# --- load-guard ---
# import autoload may precede the guard. A second source clears Vim9 imports,
# and commands from the first load still need those names. Any other executable
# statement before the guard is a failure.
guard_order_error() {
  awk '
    function trim(s) {
      sub(/^[[:space:]]+/, "", s)
      sub(/[[:space:]]+$/, "", s)
      return s
    }
    BEGIN { seen_guard = 0; seen_finish = 0; in_guard = 0; bad = 0 }
    {
      line = trim($0)
      if (line == "" || line ~ /^#/ || line ~ /^"/) next
      if (line ~ /^vim9script/) next
      if (line ~ /^scriptencoding/) next
      if (line ~ /^import[[:space:]]+autoload[[:space:]]/) next
      if (!seen_guard) {
        if (line ~ /^if[[:space:]]+exists\(/ && line ~ /g:loaded_/) {
          seen_guard = 1
          in_guard = 1
          next
        }
        print "executable work appears before the g:loaded_ guard"
        bad = 1
        exit 1
      }
      if (in_guard) {
        if (line ~ /^finish([[:space:]]|$)/) seen_finish = 1
        if (line ~ /^endif/) in_guard = 0
      }
    }
    END {
      if (bad) exit 1
      if (!seen_guard) {
        print "missing g:loaded_ guard"
        exit 1
      }
      if (!seen_finish) {
        print "g:loaded_ guard does not finish"
        exit 1
      }
    }
  ' "$1"
}

if is_colorscheme; then
  add_row load-guard required pass "colorscheme has no plugin/ entry; guard not required"
elif [ ! -d "$ROOT/plugin" ]; then
  add_row load-guard required fail "no plugin/ directory"
  add_next "Add plugin/<name>.vim with a g:loaded_ guard."
else
  guard_missing=""
  plugin_count=0
  for file in "$ROOT"/plugin/*.vim; do
    [ -f "$file" ] || continue
    plugin_count=$((plugin_count + 1))
    guard_error=$(guard_order_error "$file" || true)
    if [ -n "$guard_error" ]; then
      guard_missing="${guard_missing}$(basename "$file"): ${guard_error}; "
    fi
  done
  if [ "$plugin_count" -eq 0 ]; then
    add_row load-guard required fail "plugin/ has no .vim files"
    add_next "Add plugin/<name>.vim with a g:loaded_ guard."
  elif [ -n "$guard_missing" ]; then
    add_row load-guard required fail "$guard_missing"
    add_next "Put the g:loaded_ guard and finish before commands, mappings, autocmds, and plain imports."
  else
    add_row load-guard required pass "plugin files guard before executable work"
  fi
fi

# --- autoload-layout ---
plugin_lines=0
plugin_files=0
if [ -d "$ROOT/plugin" ]; then
  for file in "$ROOT"/plugin/*.vim; do
    [ -f "$file" ] || continue
    plugin_files=$((plugin_files + 1))
    lines=$(wc -l < "$file" | tr -d ' ')
    plugin_lines=$((plugin_lines + lines))
  done
fi
autoload_files=0
if [ -d "$ROOT/autoload" ]; then
  autoload_files=$(find "$ROOT/autoload" -type f -name '*.vim' | wc -l | tr -d ' ')
fi

if is_colorscheme; then
  if [ "$autoload_files" -gt 0 ]; then
    add_row autoload-layout required pass "colorscheme keeps shared code in autoload/ (${autoload_files} files)"
  else
    add_row autoload-layout recommended warn "colorscheme has no autoload/ files"
  fi
elif [ "$autoload_files" -eq 0 ]; then
  add_row autoload-layout required fail "no autoload/ implementation"
  add_next "Move implementation into autoload/ and keep plugin/ to commands and the load guard."
elif [ "$plugin_lines" -gt 80 ]; then
  add_row autoload-layout required fail "plugin/ is ${plugin_lines} lines; implementation likely lives there"
  add_next "Move implementation out of plugin/ into autoload/."
else
  add_row autoload-layout required pass "autoload/ has ${autoload_files} files; plugin/ is ${plugin_lines} lines"
  if [ "$plugin_lines" -gt 40 ]; then
    add_row plugin-size recommended warn "plugin/ is ${plugin_lines} lines across ${plugin_files} files"
  else
    add_row plugin-size recommended pass "plugin/ is ${plugin_lines} lines"
  fi
fi

# --- vim9-tests ---
test_files=""
for dir in test tests; do
  if [ -d "$ROOT/$dir" ]; then
    found=$(find "$ROOT/$dir" -type f \( -name '*.vim' -o -name '*.vader' -o -name '*.py' \) | sort || true)
    if [ -n "$found" ]; then
      test_files="${test_files}${found}
"
    fi
  fi
done

vim9_test_count=0
other_test_count=0
if [ -n "$test_files" ]; then
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    case "$file" in
      *.vim)
        cmd=$(first_command "$file")
        case "$cmd" in
          vim9script|vim9script\ *) vim9_test_count=$((vim9_test_count + 1)) ;;
          *) other_test_count=$((other_test_count + 1)) ;;
        esac
        ;;
      *) other_test_count=$((other_test_count + 1)) ;;
    esac
  done <<EOF
$test_files
EOF
fi

if [ "$vim9_test_count" -gt 0 ] && [ "$other_test_count" -eq 0 ]; then
  add_row vim9-tests required pass "${vim9_test_count} Vim9 test files"
elif [ "$vim9_test_count" -gt 0 ]; then
  add_row vim9-tests required fail "${vim9_test_count} Vim9 test files and ${other_test_count} non-Vim9 test files"
  add_next "Rewrite remaining tests as Vim9 script using assert_*()."
elif [ "$other_test_count" -gt 0 ]; then
  if is_colorscheme; then
    add_row vim9-tests recommended warn "colorscheme tests are not Vim9 script (${other_test_count} files)"
  else
    add_row vim9-tests required fail "tests exist but none are Vim9 script"
    add_next "Rewrite tests as Vim9 script using assert_*()."
  fi
else
  add_row vim9-tests required fail "no test files found under test/ or tests/"
  add_next "Add Vim9 tests under test/ and a headless runner."
fi

# --- tests-headless ---
TEST_CMDS=""
if [ -f "$ROOT/run-tests.sh" ]; then
  TEST_CMDS="./run-tests.sh"
elif [ -f "$ROOT/test/run.sh" ]; then
  TEST_CMDS="./test/run.sh"
elif [ -f "$ROOT/test/run.vim" ]; then
  TEST_CMDS="vim -Nu NONE -i NONE -n -es -V1 -S test/run.vim"
elif [ -f "$ROOT/tests/run.vim" ]; then
  TEST_CMDS="vim -Nu NONE -i NONE -n -es -V1 -S tests/run.vim"
elif [ -f "$ROOT/test/runner.vim" ]; then
  TEST_CMDS="vim -Nu NONE -i NONE -n -es -V1 -S test/runner.vim"
else
  vader_count=$(find "$ROOT/test" "$ROOT/tests" -type f -name '*.vader' 2>/dev/null | wc -l | tr -d ' ')
  vim_tests=$(find "$ROOT/test" "$ROOT/tests" -maxdepth 1 -type f -name '*.vim' 2>/dev/null | grep -v '/dump\.vim$' | grep -v '/vimrc$' | grep -v '/helpers\.vim$' | grep -v '/coverage\.vim$' | sort || true)
  if [ "$vader_count" -gt 0 ]; then
    TEST_CMDS=""
  elif [ -n "$vim_tests" ]; then
    while IFS= read -r file; do
      [ -n "$file" ] || continue
      rel=${file#"$ROOT"/}
      TEST_CMDS="${TEST_CMDS}vim -Nu NONE -i NONE -n -es -V1 -S ${rel}
"
    done <<EOF
$vim_tests
EOF
  elif [ -f "$ROOT/test/check.py" ]; then
    TEST_CMDS="python3 test/check.py vim"
  elif [ -f "$ROOT/test/integration.py" ]; then
    TEST_CMDS="python3 test/integration.py vim"
  fi
fi

if [ "$SKIP_TESTS" -eq 1 ]; then
  add_row tests-headless required skip "skipped by --skip-tests"
elif [ -z "$TEST_CMDS" ]; then
  if find "$ROOT/test" "$ROOT/tests" -name '*.vader' 2>/dev/null | grep -q .; then
    add_row tests-headless required fail "Vader suite found; no Vim9 headless runner"
  else
    add_row tests-headless required fail "no headless test command found"
  fi
  add_next "Add run-tests.sh or test/run.vim and document the headless command."
elif ! have vim; then
  add_row tests-headless required skip "vim is not installed"
else
  test_log=$(mktemp)
  test_status=0
  failed_cmd=""
  while IFS= read -r TEST_CMD; do
    [ -n "$TEST_CMD" ] || continue
    set +e
    (
      cd "$ROOT" || exit 1
      VIM_BIN=$(command -v vim)
      export VIM_BIN
      run_with_timeout 90 sh -c "$TEST_CMD" </dev/null
    ) >"$test_log" 2>&1
    status=$?
    set -e
    if [ "$status" -ne 0 ]; then
      test_status=$status
      failed_cmd=$TEST_CMD
      break
    fi
  done <<EOF
$TEST_CMDS
EOF
  ran=$(printf '%s' "$TEST_CMDS" | tr '\n' ' ' | sed 's/[[:space:]]*$//')
  if [ "$test_status" -eq 0 ]; then
    add_row tests-headless required pass "passed: ${ran}"
  elif [ "$test_status" -eq 124 ]; then
    add_row tests-headless required fail "timed out: ${failed_cmd}"
    add_next "Make the headless test command finish and exit non-zero on failure."
  else
    detail=$(tr '\n' ' ' < "$test_log" | cut -c1-160)
    add_row tests-headless required fail "exit ${test_status}: ${failed_cmd}; ${detail}"
    add_next "Fix the failing headless tests."
  fi
  rm -f "$test_log"
fi

# --- tests-ci ---
ci_test=0
if [ -d "$ROOT/.github/workflows" ]; then
  if grep -R -E -q 'run-tests\.sh|test/run\.sh|tests/run\.vim|test/run\.vim|-S test/|-S tests/|test/check\.py|integration\.py|vader' "$ROOT/.github/workflows"; then
    ci_test=1
  fi
fi
if [ "$ci_test" -eq 1 ]; then
  add_row tests-ci required pass "a workflow runs the test command"
else
  add_row tests-ci required fail "no workflow runs the tests"
  add_next "Add a GitHub Actions workflow that runs the headless tests."
fi

# --- vinter ---
vinter_is_rust=0
if have vinter; then
  vinter_path=$(command -v vinter)
  if file -b "$vinter_path" 2>/dev/null | grep -qi 'ELF\|Mach-O\|executable'; then
    vinter_is_rust=1
  elif vinter 2>&1 | grep -q 'Usage: vinter \[file.vim|directory\]'; then
    vinter_is_rust=1
  fi
fi
if ! have vinter; then
  add_row vinter required skip "Rust vinter CLI is not installed"
elif [ "$vinter_is_rust" -eq 0 ]; then
  add_row vinter required fail "PATH vinter is not the Rust CLI"
  add_next "Install the Rust vinter CLI from https://github.com/DanBradbury/vinter."
else
  vinter_log=$(mktemp)
  set +e
  (
    cd "$ROOT" || exit 1
    vinter . --exclude="$VINTER_EXCLUDE"
  ) >"$vinter_log" 2>&1
  vinter_status=$?
  set -e
  findings=$(grep -c 'RULE(\|ERROR:\|WARNING:' "$vinter_log" || true)
  if [ "$vinter_status" -eq 0 ]; then
    add_row vinter required pass "vinter reported no findings"
  else
    first=$(grep -E 'RULE\(|ERROR:|WARNING:' "$vinter_log" | head -1 | tr '\n' ' ')
    add_row vinter required fail "${findings} findings; first: ${first}"
    add_next "Fix vinter findings, or record a justified ignore in .vinter."
  fi
  rm -f "$vinter_log"
fi

# --- vinter-ci ---
ci_vinter=0
ci_vinter_rust=0
ci_vinter_gem=0
ci_vinter_pin=0
if [ -d "$ROOT/.github/workflows" ]; then
  if grep -R -E -q 'vinter' "$ROOT/.github/workflows"; then
    ci_vinter=1
  fi
  if grep -R -E -q 'cargo install.*vinter|DanBradbury/vinter' "$ROOT/.github/workflows"; then
    ci_vinter_rust=1
  fi
  for wf in "$ROOT"/.github/workflows/*; do
    [ -f "$wf" ] || continue
    if grep -E -q 'cargo install.*vinter|path:.*vinter.*/rust|DanBradbury/vinter' "$wf"; then
      ci_vinter_rust=1
    fi
    if grep -E -q 'gem install[[:space:]]+vinter|bundle exec[[:space:]]+vinter' "$wf"; then
      ci_vinter_gem=1
    fi
    if grep -q 'DanBradbury/vinter' "$wf" && grep -E -q -- '--rev |ref: [0-9a-f]{7,}|ref: v?[0-9]' "$wf"; then
      ci_vinter_pin=1
    fi
  done
fi
for gemfile in "$ROOT/Gemfile" "$ROOT/gems.rb"; do
  if [ -f "$gemfile" ] && grep -E -q "gem[[:space:]]+['\"]vinter['\"]" "$gemfile"; then
    ci_vinter_gem=1
  fi
done
if [ "$ci_vinter_gem" -eq 1 ]; then
  add_row vinter-ci required fail "uses Ruby gem vinter instead of Rust CLI"
  add_next "Replace gem install vinter with the Rust CLI from DanBradbury/vinter."
elif [ "$ci_vinter_rust" -eq 1 ]; then
  add_row vinter-ci required pass "CI installs the Rust vinter CLI"
elif [ "$ci_vinter" -eq 1 ]; then
  add_row vinter-ci required fail "a workflow runs vinter but does not install the Rust CLI"
  add_next "Install the Rust vinter CLI in CI with cargo install."
else
  add_row vinter-ci required fail "no workflow runs vinter"
  add_next "Add a workflow that installs the Rust vinter CLI and fails on findings."
fi
if [ "$ci_vinter_gem" -eq 1 ]; then
  add_row vinter-pin recommended warn "CI pins or installs the Ruby gem, not the Rust CLI"
elif [ "$ci_vinter_pin" -eq 1 ]; then
  add_row vinter-pin recommended pass "CI pins a Rust vinter revision"
elif [ "$ci_vinter_rust" -eq 1 ]; then
  add_row vinter-pin recommended warn "CI installs the Rust CLI without a pinned revision"
else
  add_row vinter-pin recommended warn "no Rust vinter CI to pin"
fi

# --- vim-version ---
readme_version=""
help_version=""
if [ -f "$ROOT/README.md" ]; then
  readme_version=$(grep -E -o 'Vim 9\.[0-9]+(\.[0-9]+)?' "$ROOT/README.md" | head -1 || true)
fi
if [ -d "$ROOT/doc" ]; then
  help_version=$(grep -h -E -o 'Vim 9\.[0-9]+(\.[0-9]+)?' "$ROOT"/doc/*.txt 2>/dev/null | head -1 || true)
fi
if [ -z "$readme_version" ]; then
  add_row vim-version required fail "README does not state a specific Vim 9.x minimum"
  add_next "State a minimum such as Vim 9.1 or Vim 9.2 in the README."
elif [ -n "$help_version" ] && [ "$readme_version" != "$help_version" ]; then
  add_row vim-version required fail "README says ${readme_version}; help says ${help_version}"
  add_next "Make the README and help file name the same minimum Vim version."
else
  if [ -n "$help_version" ]; then
    add_row vim-version required pass "README and help state ${readme_version}"
  else
    add_row vim-version required pass "README states ${readme_version}"
  fi
fi

# --- license ---
if [ -f "$ROOT/LICENSE" ] || [ -f "$ROOT/LICENSE.md" ] || [ -f "$ROOT/COPYING" ]; then
  add_row license required pass "license file present"
else
  add_row license required fail "no LICENSE file"
  add_next "Add a LICENSE file."
fi

# --- help-doc ---
help_files=""
if [ -d "$ROOT/doc" ]; then
  help_files=$(find "$ROOT/doc" -maxdepth 1 -type f -name '*.txt' | sort || true)
fi
command_names=""
for dir in plugin autoload; do
  if [ -d "$ROOT/$dir" ]; then
    found_commands=$(grep -R -h -E '^[[:space:]]*command!?' "$ROOT/$dir" --include='*.vim' 2>/dev/null || true)
    if [ -n "$found_commands" ]; then
      parsed=$(printf '%s\n' "$found_commands" | awk '
        {
          line = $0
          sub(/^[[:space:]]*command!?[[:space:]]+/, "", line)
          while (line ~ /^-/) {
            sub(/^-[^[:space:]]+[[:space:]]+/, "", line)
          }
          if (match(line, /^[A-Z][A-Za-z0-9]*/)) print substr(line, RSTART, RLENGTH)
        }
      ')
      command_names="${command_names}${parsed}
"
    fi
  fi
done
if [ -n "$help_files" ]; then
  help_ok=1
  help_detail=""
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    base=$(basename "$file")
    first=$(head -1 "$file")
    case "$first" in
      *\*"$base"\**) ;;
      *) help_ok=0; help_detail="${help_detail}${base} first-line tag does not match filename; " ;;
    esac
  done <<EOF
$help_files
EOF
  missing_commands=""
  if [ -n "$command_names" ]; then
    while IFS= read -r command_name; do
      [ -n "$command_name" ] || continue
      if ! grep -R -F -q "*:${command_name}*" "$ROOT/doc" --include='*.txt'; then
        missing_commands="${missing_commands}${command_name} "
      fi
    done <<EOF
$command_names
EOF
  fi
  if [ -n "$missing_commands" ]; then
    help_ok=0
    help_detail="${help_detail}missing command tags: ${missing_commands}"
  fi
  if [ "$help_ok" -eq 1 ]; then
    add_row help-doc required pass "help filename tags match and every command has a *:Command* tag"
  else
    add_row help-doc required fail "$help_detail"
    add_next "Make each help file's first-line tag match its filename, and add *:Command* tags for every user command."
  fi
elif is_colorscheme; then
  add_row help-doc recommended warn "colorscheme has no doc/*.txt; README must document the styles"
elif [ -d "$ROOT/docs" ] && find "$ROOT/docs" -name '*.txt' | grep -q .; then
  add_row help-doc required fail "help text is under docs/, not doc/"
  add_next "Move the help file to doc/ so :help can find it."
else
  add_row help-doc required fail "no doc/*.txt help file"
  add_next "Add doc/<plugin>.txt in Vim help format."
fi

# --- startup-work ---
startup_hits=""
if [ -d "$ROOT/plugin" ]; then
  for file in "$ROOT"/plugin/*.vim; do
    [ -f "$file" ] || continue
    if grep -E -q 'VerifySignin|job_start|system\(|Reload\(' "$file"; then
      startup_hits="${startup_hits}$(basename "$file") "
    fi
  done
fi
if [ -n "$startup_hits" ]; then
  add_row startup-work recommended warn "plugin/ does load-time work: ${startup_hits}"
elif [ -d "$ROOT/plugin" ]; then
  add_row startup-work recommended pass "plugin/ has no obvious network, job, or reload call"
else
  add_row startup-work recommended pass "no plugin/ load path"
fi

# --- version-guard ---
if [ -d "$ROOT/plugin" ] && grep -R -E -q 'v:version|has\('\''vim9script'\''\)|has\("vim9script"\)' "$ROOT/plugin"; then
  add_row version-guard recommended pass "plugin/ checks the Vim version or features"
elif is_colorscheme; then
  add_row version-guard recommended warn "colorscheme has no plugin/ version guard"
else
  add_row version-guard recommended warn "plugin/ does not check v:version or required features"
fi

# --- test-runner ---
if [ -f "$ROOT/test/run.vim" ] || [ -f "$ROOT/tests/run.vim" ] || [ -f "$ROOT/test/runner.vim" ]; then
  runner=""
  for candidate in test/run.vim tests/run.vim test/runner.vim; do
    if [ -f "$ROOT/$candidate" ]; then
      runner=$candidate
      break
    fi
  done
  if grep -q 'Test_' "$ROOT/$runner"; then
    if grep -q 'defcompile' "$ROOT/$runner"; then
      add_row test-runner recommended pass "${runner} collects Test_* and runs :defcompile"
    else
      add_row test-runner recommended warn "${runner} collects Test_* but does not :defcompile"
    fi
  else
    add_row test-runner recommended warn "${runner} does not collect Test_* functions"
  fi
else
  add_row test-runner recommended warn "no Test_* runner"
fi

# --- readme-badges ---
if [ -f "$ROOT/README.md" ] && grep -q 'actions/workflow/status' "$ROOT/README.md" && grep -q 'label=vinter' "$ROOT/README.md"; then
  add_row readme-badges recommended pass "README links CI and vinter badges"
else
  add_row readme-badges recommended warn "README is missing CI or vinter badges"
fi

# --- startup-measure ---
if [ "$SKIP_STARTUP" -eq 1 ]; then
  add_row startup-measure recommended skip "skipped by --skip-startup"
elif ! have vim; then
  add_row startup-measure recommended skip "vim is not installed"
elif ! vim --help 2>/dev/null | grep -q -- '--startuptime'; then
  add_row startup-measure recommended skip "this Vim has no --startuptime"
else
  start_log=$(mktemp)
  plugin_runtime=""
  if [ -f "$ROOT/plugin/$(basename "$ROOT" .vim).vim" ]; then
    plugin_runtime="plugin/$(basename "$ROOT" .vim).vim"
  elif [ -d "$ROOT/plugin" ]; then
    first_plugin=$(find "$ROOT/plugin" -maxdepth 1 -type f -name '*.vim' | sort | head -1)
    if [ -n "$first_plugin" ]; then
      plugin_runtime="plugin/$(basename "$first_plugin")"
    fi
  elif [ -d "$ROOT/colors" ]; then
    first_color=$(find "$ROOT/colors" -maxdepth 1 -type f -name '*.vim' | sort | head -1)
    if [ -n "$first_color" ]; then
      plugin_runtime="colors/$(basename "$first_color")"
    fi
  fi
  set +e
  if [ -n "$plugin_runtime" ]; then
    run_with_timeout 15 vim -Nu NONE -i NONE -n -es --startuptime "$start_log" \
      --cmd "set rtp^=${ROOT}" \
      -c "runtime ${plugin_runtime}" \
      -c 'qa!' </dev/null >/dev/null 2>&1
  else
    run_with_timeout 15 vim -Nu NONE -i NONE -n -es --startuptime "$start_log" \
      --cmd "set rtp^=${ROOT}" \
      -c 'qa!' </dev/null >/dev/null 2>&1
  fi
  start_status=$?
  set -e
  if [ "$start_status" -eq 0 ] && [ -s "$start_log" ]; then
    last_ms=$(awk 'END { print $1 }' "$start_log")
    plugin_path=""
    if [ -n "$plugin_runtime" ]; then
      plugin_path="${ROOT}/${plugin_runtime}"
    fi
    plugin_ms=$(awk -v plugin="$plugin_path" 'plugin != "" && index($0, "sourcing " plugin) { print $2; exit }' "$start_log")
    repo_ms=$(awk -v root="$ROOT" '
      index($0, "sourcing " root) {
        # clock, self+sourced, and optional self
        self = $2
        if ($3 ~ /^[0-9]/) {
          self = $3
          sub(/:$/, "", self)
        }
        total += self
      }
      END { printf "%.3f", total + 0 }
    ' "$start_log")
    add_row startup-measure recommended pass "${plugin_runtime:-plugin} ${plugin_ms:-n/a} ms; repo scripts ${repo_ms} ms; startup clock ${last_ms} ms"
  else
    add_row startup-measure recommended warn "startuptime measurement failed"
  fi
  rm -f "$start_log"
fi

if [ "$REQUIRED_FAIL" -eq 1 ]; then
  VERDICT=fail
elif [ "$RECOMMENDED_FAIL" -eq 1 ]; then
  VERDICT=warn
else
  VERDICT=pass
fi

echo "# Audit: $(basename "$ROOT")"
echo
echo "| ID | Level | Result | Detail |"
echo "| --- | --- | --- | --- |"
printf '%s' "$ROWS"
echo
echo "Verdict: ${VERDICT}"
if [ -n "$NEXT" ]; then
  echo
  echo "Next steps:"
  n=1
  printf '%s' "$NEXT" | while IFS= read -r step; do
    [ -n "$step" ] || continue
    echo "${n}. ${step}"
    n=$((n + 1))
  done
fi

if [ "$REQUIRED_FAIL" -eq 1 ]; then
  exit 1
fi
exit 0
