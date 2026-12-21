---
name: vim9-projects
description: Establishes the checks and requirements for a project to meet the quality and standards expected of Vim9script projects.
---

# Vim9 Project Standard

## When to Use
- A user asks to standardize a repository or plugin to meet the expectations of a Vim9script project.
- Starting a new Vim9script plugin.

## Step-by-Step Instructions
1. Review the README:
   - At a high level, the beginning of the README should follow this format for a plugin named `avante.nvim`:

     > [!NOTE]
     > - Replace `<owner>/<repo>` and match `tests.yaml` and `lint.yaml` to the actual workflow filenames.
     > - Set `9.1` to the lowest Vim version the plugin actually supports.
     > - Drop any badge with nothing behind it, such as CI when there are no tests.

     ```markdown
     <div align="center">
       <img alt="logo" width="120" src="https://github.com/user-attachments/assets/2e2f2a58-2b28-4d11-afd1-87b65612b2de" />
       <h1>avante.nvim</h1>
     </div>

     <p align="center">
       <a href="https://github.com/<owner>/<repo>/actions/workflows/tests.yaml" target="_blank"><img src="https://img.shields.io/github/actions/workflow/status/<owner>/<repo>/tests.yaml?branch=main&event=push&style=flat-square&logo=vim&logoColor=ffffff&label=CI&labelColor=1E40AF&color=347D39" alt="CI status" /></a>
       <a href="https://github.com/<owner>/<repo>/actions/workflows/lint.yaml" target="_blank"><img src="https://img.shields.io/github/actions/workflow/status/<owner>/<repo>/lint.yaml?branch=main&event=push&style=flat-square&logo=vim&logoColor=ffffff&label=vinter&labelColor=FAAF3F&color=347D39" alt="vinter lint status" /></a>
       <a href="https://www.vim.org" target="_blank"><img src="https://img.shields.io/badge/Vim-9.1%2B-019733?style=flat-square&logo=vim&logoColor=ffffff" alt="Requires Vim 9.1 or later" /></a>
       <a href="https://github.com/<owner>/<repo>/blob/main/LICENSE" target="_blank"><img src="https://img.shields.io/github/license/<owner>/<repo>?style=flat-square" alt="License" /></a>
     </p>

     **avante.nvim** is a Neovim plugin designed to emulate the behaviour of the [Cursor](https://www.cursor.com) AI IDE. It provides users with AI-driven code suggestions and the ability to apply these recommendations directly to their source files with minimal effort.

     ![](screenshot-of-plugin.png)
     ```

2. Set up linting in CI/CD:
   - Use `vinter` in a GitHub Actions workflow.
   - Add the workflow's status badge to the README.
