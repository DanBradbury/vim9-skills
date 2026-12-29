---
name: vim9-projects
description: Audit or bring a Vim9 script plugin up to the project standard: Vim9 sources, autoload-first layout, headless Vim9 tests, vinter, help docs, and a stated Vim version. Use when asked to standardize, review, or check a Vim9 plugin repository.
---

# Vim9 plugin standard

Use this skill to check a Vim9 plugin against a short, repeatable standard, or to close the gaps the check finds. The checklist is written for any plugin author. Longer rationale, exemplar notes, and templates live in [reference.md](reference.md).

## When to use

- Audit one plugin repository, or several, and report adherence.
- Start a new Vim9 plugin.
- Bring an existing plugin up to the standard.

Do not change a repository unless the user asked for fixes.

## Standard

Required items decide pass or fail. Recommended items are warnings.

| ID | Level | What | Why | How to verify |
| --- | --- | --- | --- | --- |
| `vim9-sources` | required | Runtime `.vim` files start with `vim9script`. | Vim treats a file as Vim9 script only after that command. `:help vim9script` | First command in `plugin/`, `autoload/`, `ftplugin/`, `syntax/`, `colors/`, and `after/`. A legacy `ftdetect/` one-liner is allowed. |
| `load-guard` | required | `plugin/*.vim` stops when `g:loaded_<name>` is already set, and that guard runs before other executable work. | Plugins can be sourced twice. `:help write-plugin` | The `exists('g:loaded_...')` check and `finish` must appear before commands, mappings, autocmds, calls, and ordinary `import`. `import autoload` may come first: a second source clears Vim9 imports, and commands defined on the first load still need those names. Colorschemes with no `plugin/` skip this check. |
| `autoload-layout` | required | Implementation lives in `autoload/`. `plugin/` declares commands, mappings, and the guard. | Startup stays small. `:help write-plugin-quickload`, `:help import-autoload` | Fail when `autoload/` is missing or `plugin/` is over 80 lines. A `plugin/` file of 41 to 80 lines is the recommended `plugin-size` warning, not a required failure. |
| `vim9-tests` | required | Tests are Vim9 script and use `assert_*()`. | The suite stays inside Vim, with no extra test framework. | Test files start with `vim9script`. A legacy, Vader, or Python driver is a miss. |
| `tests-headless` | required | One documented command runs the suite headless and exits non-zero on failure. | The same command works on a laptop and in CI. | Run it. Typical form: `vim -Nu NONE -i NONE -n -es -S test/run.vim`. |
| `tests-ci` | required | CI runs that command on push and pull request. | A suite that never runs in CI drifts. | A workflow invokes the headless test command. |
| `vinter` | required | The Rust [vinter](https://github.com/DanBradbury/vinter) CLI reports no findings on the plugin sources. | vinter checks the Vim9 header, `def`, and type annotations. The standard linter is that Rust CLI, not the Ruby gem named `vinter`. | From the repo root run `vinter . --exclude=test,tests,benchmark,website,example,vendor,fixtures`. Exit status 0. |
| `vinter-ci` | required | CI installs the Rust vinter CLI and fails the job on findings. | Local lint and CI lint should match, and both should use the same linter. | A workflow installs the Rust CLI with Cargo and runs `vinter`. `gem install vinter` or a Gemfile entry for the `vinter` gem fails this check as `uses Ruby gem vinter instead of Rust CLI`. |
| `vim-version` | required | README states a specific minimum Vim version, and the help file agrees when it names one. | Users need the real requirement, including patches when the plugin checks `v:version`. | README names `Vim 9.1`, `Vim 9.2`, or a patch such as `Vim 9.0.0185`. Bare `Vim 9` fails. If `doc/*.txt` also names a version, it must match the README. |
| `license` | required | A `LICENSE` file is present. | Redistribution needs an explicit license. | File exists at the repo root. |
| `help-doc` | required | Each user command has a help tag, and the help file's first-line tag matches its filename. | Vim help is how plugin commands are looked up. `:help write-local-help` | For every `command!` in `plugin/` and `autoload/`, `doc/*.txt` contains `*:Command*`. The first line of `doc/name.txt` contains `*name.txt*`. A colorscheme may document itself in the README instead. |
| `startup-work` | recommended | `plugin/` does not do network, disk scans, or other feature work at load. | Users pay that cost on every startup. | Read `plugin/`. Enabling a decoration the plugin exists to show is fine. Calling into auth, APIs, or a full reload is not. |
| `version-guard` | recommended | Unsupported Vim versions get a clear error and `finish`. | A missing feature should fail with a sentence, not a stack of `E117` errors. | Look for `v:version` or `has()` checks in `plugin/`. |
| `test-runner` | recommended | A runner collects `Test_*` functions, fails when none ran, and can compile `:def` functions with `:defcompile`. | One failing case should not hide the rest, and type errors in untested functions should still fail. | See the runner in [reference.md](reference.md). |
| `vinter-pin` | recommended | CI pins the Rust vinter revision. | A new rule should not fail CI by surprise. | Workflow checks out a commit or tag, or runs `cargo install --git ... --rev`. A pinned gem version does not count. |
| `readme-badges` | recommended | README badges link to the test workflow, the vinter workflow, the Vim version, and the license. | The badges should match real workflows. | Drop a badge that has no workflow behind it. |
| `plugin-size` | recommended | `plugin/` stays short. | A long `plugin/` file usually means implementation leaked out of `autoload/`. | Warn when `plugin/` is 41 to 80 lines. Over 80 lines fails `autoload-layout`. |
| `startup-measure` | recommended | Record the `plugin/` file's source time and the total time spent in the repository's scripts. | A number makes a later regression visible. | Use the same headless command as `audit.sh`: `-Nu NONE -es`, add the repo to `'runtimepath'`, and `runtime plugin/<name>.vim`. [professor-vim](https://github.com/DanBradbury/professor-vim) is the fuller comparison tool. |

`ftdetect/*.vim` may stay legacy Vim script. vinter's `missing-vim9script-declaration` rule flags those files, so either convert the detector or record the exception in `.vinter`.

## Audit procedure

1. Work from a checkout of the repository under review. Do not push, open pull requests, or edit files unless the user asked for fixes.
2. Run the helper from the skill directory:

   ```sh
   sh scripts/audit.sh /path/to/plugin
   ```

   The script prints the checklist table. It runs `vinter` when `vinter` is on `PATH`, runs a discovered headless test command when `vim` is on `PATH`, and records a startup-time sample when Vim supports `--startuptime`.
3. Read anything the script marks `warn` or `fail`. Confirm `plugin/` contents, the README version line, and the help tags yourself. The script cannot judge whether startup work is justified.
4. If `vinter` or `vim` is missing, mark those rows `skip` and say what was not run. Do not treat a skip as a pass.
5. Report one table per repository, then the cross-repo summary when several repositories were checked.

### Output

Use this table. `Result` is `pass`, `fail`, `warn`, or `skip`.

```markdown
| ID | Level | Result | Detail |
| --- | --- | --- | --- |
| vim9-sources | required | pass | 8 runtime files start with vim9script |
| vinter | required | fail | 12 findings; first: autoload/example.vim:4 missing-type-annotation |

Verdict: fail
Next steps:
1. Add type annotations reported by vinter.
2. Move the Vim9 tests into CI.
```

Verdict rules:

- `fail` if any required check failed.
- `warn` if every required check passed and at least one recommended check failed.
- `pass` if every required check passed and no recommended check failed.
- `skip` does not fail the verdict. List skipped checks under the table.

## Bring a repository up to standard

Only do this when the user asked for changes.

1. Run the audit and fix required failures first: `vim9script` headers, load guard, autoload layout, Vim9 tests, CI, vinter, README version, license, help doc.
2. Copy the templates in [templates/](templates/) and rename paths to the plugin:
   - [templates/plugin.vim](templates/plugin.vim)
   - [templates/test/run.vim](templates/test/run.vim)
   - [templates/run-tests.sh](templates/run-tests.sh)
   - [templates/lint.yml](templates/lint.yml)
   - [templates/tests.yml](templates/tests.yml)
3. Add `doc/<plugin>.txt` in Vim help format. Generate tags with `:helptags doc`.
4. Re-run `sh scripts/audit.sh` and include the new table.

Install the Rust CLI the way [vinter](https://github.com/DanBradbury/vinter) documents it. Building it needs a recent Cargo: a dependency requires `edition2024`. Cargo 1.83 failed that build; `rustup` stable worked. From a vinter checkout:

```sh
cargo install --locked --path rust --bin vinter
```

vinter publishes no release binaries. For CI, pin a reviewed commit:

```sh
cargo install --locked --git https://github.com/DanBradbury/vinter --rev <commit> --bin vinter
```

Or check out that commit and run `cargo install --locked --path rust --bin vinter`, as in [templates/lint.yml](templates/lint.yml). Do not install the Ruby gem named `vinter`.
