# Vim9 plugin standard reference

This note records why the checklist looks the way it does. The skill itself stays short. Evidence comes from Dan Bradbury's public Vim9 plugins, [vinter](https://github.com/DanBradbury/vinter), [professor-vim](https://github.com/DanBradbury/professor-vim), the [Vim9 script style guide](https://github.com/DanBradbury/vim9script-style-guide), and Vim's own help.

## Exemplars

No single repository meets every checklist item. The standard is the intersection of the practices that the stronger repositories already share.

| Repository | What it demonstrates |
| --- | --- |
| [github-issues.vim](https://github.com/DanBradbury/github-issues.vim) | Thin `plugin/` file, `import autoload`, Vim version and feature guard, Vim9 tests, pinned vinter in CI, `doc/github_issues.txt`, MIT license, README badges. |
| [herdr.vim](https://github.com/DanBradbury/herdr.vim) | Smallest `plugin/` file in the set, vinter and headless tests in CI, clean current vinter run, README badges. Tests are still legacy Vim script. |
| [copilot-chat.vim](https://github.com/DanBradbury/copilot-chat.vim) | Best Vim9 test runner: `Test_*` functions, headless `run-tests.sh`, `:defcompile` before the suite, optional coverage. `.vinter` ignores `missing-type-annotation`. `plugin/` imports many modules and calls `auth.VerifySignin()` at load. CI still installs the Ruby gem named `vinter`. |
| [planit.vim](https://github.com/DanBradbury/planit.vim) | Vim9 `Test_*` suite and `test/run.sh`, help file with tags. No vinter workflow, no license file. The runner's `call(fname, [])` needs a Vim new enough to resolve `g:Test_*` from the bare name. |
| [colorful-windows.vim](https://github.com/DanBradbury/colorful-windows.vim) | Vim9 test file, pinned vinter, CI on two Vim versions, license, README badges. No `doc/` help file. The plugin enables itself at load because the decoration is the product. |
| [tokyonight.vim](https://github.com/DanBradbury/tokyonight.vim) | Colorscheme layout: `colors/` plus `autoload/`, no `plugin/`. Tests are a Python driver around Vim, which is a reasonable colorscheme check and still not a Vim9 test suite. CI still installs the Ruby gem named `vinter`. |
| [packview.vim](https://github.com/DanBradbury/packview.vim) | Performance practice: `professor.yml`, startup benchmarks, and a professor-vim workflow. Tests are Python. There is no vinter workflow and no `LICENSE`. |

Weaker matches, useful as contrast:

- [modes.vim](https://github.com/DanBradbury/modes.vim) has help docs, vinter CI, and headless tests, but the test file is legacy script and there is no `LICENSE`.
- [prettyview.vim](https://github.com/DanBradbury/prettyview.vim) has a careful `plugin/` file, help docs, and a license, but tests are Vader and there is no CI.
- [github-actions.vim](https://github.com/DanBradbury/github-actions.vim) has a thin `plugin/` file and a vinter workflow. Help lives in `docs/` rather than `doc/`, and the Vader file is not run by a workflow on `main`.

## Upstream Vim rules

These help topics back required items:

- `:help vim9script` — put `vim9script` on the first line.
- `:help write-plugin` — Vim9 syntax is the recommended way to write new plugins; use a `g:loaded_` guard and `finish`.
- `:help write-plugin-quickload` and `:help autoload` — define commands first and postpone the implementation.
- `:help vim9-import` and `import autoload` — keep names out of the global namespace and load the script when an exported item is used.
- `:help :def` — compiled functions are the fast path; `:defcompile` compiles them before the first call.
- `:help write-local-help` — a plugin help file starts with `*plugin.txt*` and defines `*tags*`.
- `:help assert-functions` — `assert_equal()` and friends record failures in `v:errors`.

The style guide adds formatting rules that vinter does not fully enforce: two-space indent, no trailing whitespace, `CamelCase` for `def` names, `snake_case` for variables and files. Treat those as review notes. The audit fails a repository for vinter findings, not for every style-guide sentence.

## vinter

The standard linter is the Rust CLI in `DanBradbury/vinter`. It is not the Ruby gem named `vinter`. The vinter README documents a Cargo install from a checkout. There are no GitHub releases.

Building the CLI needs a recent Cargo. A dependency requires `edition2024`. Cargo 1.83 failed with that error; `rustup toolchain install stable` worked.

```sh
cargo install --locked --path rust --bin vinter
vinter .
vinter . --exclude=test,tests,benchmark,website,example,vendor,fixtures
```

That exclude list is the canonical one. Use it in local audits and in CI. A workflow that checks vinter out into `.ci-vinter` should add `.ci-vinter` to the same list.

Pin CI to a reviewed commit:

```sh
cargo install --locked --git https://github.com/DanBradbury/vinter --rev <commit> --bin vinter
```

`github-issues.vim` checks out a pinned vinter commit and installs from that tree. `colorful-windows.vim` uses `cargo install --git ... --rev`. Both are the Rust CLI.

Exit status is 0 when clean and 1 when any finding is reported. A project `.vinter` file can ignore rules:

```yaml
ignore_rules:
  - missing-type-annotation
```

Rules in the current README:

| Rule | Check |
| --- | --- |
| `missing-vim9script-declaration` | File begins with `vim9script`. |
| `prefer-def-over-function` | Functions use `def`. |
| `missing-type-annotation` | `var` declarations have a type. |
| `missing-param-type` | `def` parameters have types. |
| `missing-return-type` | `def` declares a return type. |
| `use-full-name` | `execute` is spelled out. |

Ignore a rule only when the repository has a reason, and say so in the audit. `copilot-chat.vim` and `modes.vim` ignore `missing-type-annotation`.

`copilot-chat.vim`, `tokyonight.vim`, `modes.vim`, and `github-actions.vim` still install the Ruby gem in CI. That fails `vinter-ci` with `uses Ruby gem vinter instead of Rust CLI`, even when a workflow runs a `vinter` command. Audit the sources with the Rust CLI.

## Test layout

Preferred shape, taken from `copilot-chat.vim` and `planit.vim`:

```
test/
  run.vim          # Vim9 runner
  test_feature.vim # def g:Test_feature_does_the_thing()
run-tests.sh       # optional wrapper
```

`github-issues.vim` and `colorful-windows.vim` use one Vim9 script that asserts as it goes and ends with `cquit` when `v:errors` is not empty. That meets `vim9-tests` and `tests-headless`. A `Test_*` runner is recommended because one failure does not hide the rest.

Headless invocation used by several repositories:

```sh
vim -Nu NONE -i NONE -n -es -V1 -S test/run.vim
```

`copilot-chat.vim` uses `--not-a-term -es` and a trailing `-c 'cquit 2'` so a broken runner cannot sit at the Ex prompt.

Name test functions `g:Test_*`. A Vim9 `def Test_foo()` is script-local. `planit.vim` calls the bare name and passed on Vim 9.2 in this audit; the `g:` prefix used by `copilot-chat.vim` is the safer form.

## Startup and performance

Required structure is autoload-first and a short `plugin/` file. Recommended practice is to avoid work at load:

- `herdr.vim`, `github-issues.vim`, and `github-actions.vim` only set the guard, import, and define commands.
- `modes.vim` and `colorful-windows.vim` call `Enable()` because the plugin's job is visible as soon as Vim starts. That is acceptable when `Enable()` stays local.
- `packview.vim` calls `packview#Reload()` and installs a `FileType` autocmd. A plugin manager has to see plugins at startup; measure that cost.
- `copilot-chat.vim` calls `auth.VerifySignin()` while loading. That is the startup-work warning.

A `plugin/` file over 80 lines fails `autoload-layout`. A file of 41 to 80 lines is only the recommended `plugin-size` warning.

## Load guard

The `exists('g:loaded_...')` check and `finish` must run before commands, mappings, autocmds, calls, and a plain `import`. `import autoload` may appear before the guard. `prettyview.vim` does that because sourcing a Vim9 script again clears its imports, and commands defined on the first load still refer to those names. `import autoload` does not load the other script until an exported item is used.

Measure a simple sample with the same command `audit.sh` uses. `-es` keeps Vim from waiting on the hit-enter prompt, and `runtime plugin/...` actually sources the plugin:

```sh
vim -Nu NONE -i NONE -n -es --startuptime /tmp/plugin.startuptime \
  --cmd 'set rtp^=/path/to/plugin' \
  -c 'runtime plugin/example.vim' \
  -c 'qa!' </dev/null
```

Report the `plugin/` file's `self+sourced` time, not the first sourced file under the repo. `copilot-chat.vim` sources `autoload/copilot_chat/auth.vim` before the `plugin/` line finishes, so the first match is the wrong file. Also sum the `self` time of every sourced script under the repository.

Compare with the same command and an empty runtime path. For revision comparisons, budgets, and function profiles, use professor-vim. `packview.vim` is the repository that already does this in CI.

## Help files

Put the help file in `doc/`, not `docs/`. Vim looks for `doc/*.txt` on `'runtimepath'`. The first line should look like:

```
*example.txt*  Short description of the plugin
```

The tag on that first line must match the filename. `copilot-chat.vim` ships `doc/copilot_chat.txt` whose first line says `*copilot-chat.txt*`, so `:help copilot_chat.txt` does not land on the file tag.

Define tags for the plugin, each command, and each public variable. Every `command!` in `plugin/` or `autoload/` needs a `*:Command*` tag. `copilot-chat.vim` defines `:CopilotChatSubmit`, `:CopilotChatSetActive`, and `:CopilotChatUsage` without those tags. `github-actions.vim` keeps a help-format file in `docs/github_actions.txt`, so `:help` will not find it after a normal install.

`doc/tags` is generated. It does not need to be committed. Packagers and plugin managers can run `:helptags`.

## README

Required: say what the plugin does, how to install it, and which Vim version it needs.

Recommended badge row, used by `herdr.vim`, `github-issues.vim`, `colorful-windows.vim`, and `tokyonight.vim`:

```markdown
<p align="center">
  <a href="https://github.com/<owner>/<repo>/actions/workflows/tests.yaml"><img src="https://img.shields.io/github/actions/workflow/status/<owner>/<repo>/tests.yaml?branch=main&event=push&style=flat-square&logo=vim&logoColor=ffffff&label=CI&labelColor=1E40AF&color=347D39" alt="CI status" /></a>
  <a href="https://github.com/<owner>/<repo>/actions/workflows/lint.yaml"><img src="https://img.shields.io/github/actions/workflow/status/<owner>/<repo>/lint.yaml?branch=main&event=push&style=flat-square&logo=vim&logoColor=ffffff&label=vinter&labelColor=FAAF3F&color=347D39" alt="vinter lint status" /></a>
  <a href="https://www.vim.org"><img src="https://img.shields.io/badge/Vim-9.1%2B-019733?style=flat-square&logo=vim&logoColor=ffffff" alt="Requires Vim 9.1 or later" /></a>
  <a href="https://github.com/<owner>/<repo>/blob/main/LICENSE"><img src="https://img.shields.io/github/license/<owner>/<repo>?style=flat-square" alt="License" /></a>
</p>
```

Match the workflow filenames. Set the version badge to the version the plugin actually requires. Drop a badge that has no workflow behind it.

## Colorschemes

A colorscheme is in standard when `colors/*.vim` and `autoload/` start with `vim9script`, vinter is clean, tests run in CI, the README states the Vim version, and a license is present. `plugin/` and `doc/` are optional. Prefer Vim9 tests; a driver script is a warning, not an automatic failure of `vim9-tests`, when the assertions run inside Vim and CI executes them. Record that exception in the audit detail.

## Audit helper

`scripts/audit.sh` is POSIX `sh`. It expects macOS or Linux. On Windows, run it from Git Bash or another POSIX shell.

```sh
sh scripts/audit.sh /path/to/plugin
sh scripts/audit.sh /path/to/plugin --skip-tests
```

The helper discovers tests in this order:

1. `./run-tests.sh`
2. `./test/run.sh`
3. `test/run.vim`, `tests/run.vim`, or `test/runner.vim`
4. each `test/*.vim` or `tests/*.vim` suite file, sourced with `vim -Nu NONE -i NONE -n -es -V1 -S`
5. `python3 test/check.py vim` or `python3 test/integration.py vim`, when that is the repository's existing driver

A Vader suite with no Vim9 runner is a `tests-headless` failure. If the README documents a different command, run that command as well and prefer its result.

The helper does not install vinter or Vim. Missing tools become `skip`.

Run the helper's own checks with:

```sh
sh tests/run.sh
```

Those fixtures cover the help filename tag, missing command tags, guard order, Vim version agreement, and the startup-time parser.
