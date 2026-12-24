# Repository Guidelines

## Project Structure & Module Organization

This directory contains the Vue 3 ACT4 task dashboard. Frontend code lives in `src/`; `App.vue` owns the shared shell and task switching, `board.css` contains shared layout, and task-specific views live under `src/features/<task-type>/` (`review/` and `bug/`). Node-side GitHub access, split parsing, plan validation, bug source catalog parsing, snapshot generation, and local serving live in `server/`. Git-managed planning data is under `data/`: `ACT4-PR评审任务拆分.md` records existing split work, while `plans/<PR>.json` records current publication decisions. Bug source records are read at build time from `../xiangshan-bugs-library/xiangshan-bugs-src`. Architecture and operations notes are in `docs/`. Generated `dist/` and `public/state.json` files must remain untracked.

## Build, Test, and Development Commands

- `npm ci` installs the locked dependency set.
- `npm run dev` starts the local Node and Vite development services.
- `npm start` serves the built application on `0.0.0.0:4173`.
- `npm test` runs Node tests for plan validation and GitHub record parsing.
- `npm run snapshot` refreshes GitHub data through authenticated `gh api` calls.
- `npm run build:pages` creates the static GitHub Pages bundle.

Run tests, snapshot generation, and the Pages build before committing data or application changes.

## Coding Style & Naming Conventions

Use ES modules, two-space indentation in Vue and JavaScript, and concise camelCase identifiers. Keep GitHub response normalization in `server/github.mjs` and cross-field plan rules in `server/plans.mjs`. Name plan files with the decimal upstream PR number, such as `data/plans/3458.json`. Keep UI labels in Chinese and implementation identifiers in English.

All frontend work must follow `docs/frontend-guidelines.md`. Reuse its colors, spacing, table, status-tag, drawer, navigation, and responsive patterns. When adding a task type, preserve the shared shell and place its business views under `src/features/<task-type>/`.

## Testing Guidelines

Use the built-in `node:test` framework. Name tests `*.test.mjs` beside their server module. Add focused cases when changing parsing, task matching, or validation rules, including bug source catalog summaries, `[ACT4 XiangShanBug]` task fields, and the bug Markdown parser. UI changes require a successful static build and manual checks at desktop and narrow widths.

## Commit & Pull Request Guidelines

Write short English imperative commit subjects, following the existing pattern: `feat: add ...`, `fix: handle ...`, or `docs: explain ...`. Pull requests should state the user-visible behavior, identify any planning-data changes, and include validation commands. Attach screenshots for layout changes and link relevant XiangShanLab Issues. Never renumber a published subtask or commit credentials and generated artifacts.
