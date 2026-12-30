# Repository Guidelines

## Project Structure & Module Organization

This directory contains the Vue 3 ACT4 task dashboard. Frontend code lives in `src/`; `App.vue` owns the shared shell and task switching, `board.css` contains shared layout, and task-specific views live under `src/features/<task-type>/` (`review/`, `bug/`, `todo/`, and `act4/`). Node-side GitHub access, split parsing, plan validation, bug source parsing, ACT4 test result loading, snapshot generation, and local serving live in `server/`. Git-managed data is under `data/`: `ACT4-PR评审任务拆分.md` and `plans/<PR>.json` hold review planning; `todos.json` is the manually maintained reference dataset displayed by TODO; `act4-xs.json` holds the XiangShan KMHv2 ACT4 test results displayed by ACT4 测试; `public/act4-artifacts/` holds the generated ACT4 analysis, per-test evidence/artifacts, waveform reports and build configuration served by Pages. XiangShanLab TODO task sources are manually entered on their Issues. Architecture and operations notes are in `docs/`. Generated `dist/` and `public/state.json` files must remain untracked.

## Build, Test, and Development Commands

- `npm ci` installs the locked dependency set.
- `npm run dev` starts the local Node and Vite development services.
- `npm start` serves the built application on `0.0.0.0:4173`.
- `npm test` runs Node tests for plan validation and GitHub record parsing.
- `npm run snapshot` refreshes GitHub data through authenticated `gh api` calls.
- `npm run build:pages` creates the static GitHub Pages bundle.

Run tests, snapshot generation, and the Pages build before committing data or application changes. Use `~/tmp` for temporary files, logs, caches, and temporary workspaces.

## Coding Style & Naming Conventions

Use ES modules, two-space indentation in Vue and JavaScript, and concise camelCase identifiers. Keep GitHub response normalization in `server/github.mjs` and cross-field plan rules in `server/plans.mjs`. Name plan files with the decimal upstream PR number, such as `data/plans/3458.json`. Keep UI labels in Chinese and implementation identifiers in English.

All frontend work must follow `docs/frontend-guidelines.md`. Reuse its colors, spacing, table, status-tag, drawer, navigation, and responsive patterns. When adding a task type, preserve the shared shell and place its business views under `src/features/<task-type>/`.

## Testing Guidelines

Use the built-in `node:test` framework. Name tests `*.test.mjs` beside their server module. Add focused cases when changing parsing, task matching, or validation rules. UI changes require a successful static build and manual checks at desktop and narrow widths.

## Commit & Pull Request Guidelines

Write short English imperative commit subjects, following the existing pattern: `feat: add ...`, `fix: handle ...`, or `docs: explain ...`. Pull requests should state the user-visible behavior, identify any planning-data changes, and include validation commands. Attach screenshots for layout changes and link relevant XiangShanLab Issues. Never renumber a published subtask or commit credentials and generated artifacts.
