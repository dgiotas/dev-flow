# dev-flow

A private Claude Code plugin marketplace repo: one plugin (`dev-flow`) providing a spec-then-build workflow, quality-gate hooks, a pre-write guard for guidance files, and eleven dev skills. Consumed by other repos via `claude plugin marketplace add` / `claude plugin install`. There is no app code here — the repo *is* the bash/JSON/Markdown plugin source, plus a colleague-facing `README.md` that documents everything in depth. Read that first; this file is the short version for an agent editing the plugin itself.

## Commands

| Task | Command |
|---|---|
| Validate the repo (JSON, shell syntax, YAML frontmatter, `tests/*.sh`) | `bash .claude/test-cmd` |
| Check one file after an edit | `bash .claude/lint-cmd <repo-relative-path>` |
| Lint plugin assets (frontmatter, tools, MCP names, references, size, similarity) | `bash plugins/dev-flow/scripts/asset-lint.sh` |
| Try the plugin locally without installing | `claude --plugin-dir ./plugins/dev-flow` |
| Run the eval suite (billed; approval first) | `bash ci/eval-run.sh <pr\|nightly> <out-dir>` |
| Release a change | bump `version` in `plugins/dev-flow/.claude-plugin/plugin.json`, push, then `claude plugin tag plugins/dev-flow --push` on main; colleagues run `claude plugin marketplace update` then `/plugin update`, then `/reload-plugins` or a new session |

No package manager, no build step, no `package.json`. The only CI is `.github/workflows/evals.yml`, which runs the billed eval suite plus the free `asset-lint` job; `.claude/test-cmd` as a whole is still not run in CI. `.claude/test-cmd` — jq JSON validation plus `bash -n` syntax checks across the repo, the asset lint, plus the `tests/*.sh` behavioural suites — is the closest thing to a test suite here.

## Layout

- `.claude-plugin/marketplace.json` — marketplace manifest, lists the one plugin at `./plugins/dev-flow`.
- `plugins/dev-flow/.claude-plugin/plugin.json` — plugin manifest; `version` here is what `/plugin update` picks up.
- `plugins/dev-flow/agents/*.md` — subagents (`implementer`, the tag-routed builders `backend-implementer`, `frontend-implementer`, `qa-engineer`, `devops-engineer` and `docs-writer`, `plan-reviewer`, `reviewer`, `security-reviewer`, `spec-architect`, `threat-modeler`, `requirements-analyst`, `bug-triager`); frontmatter `model:` pins the model for every agent except `implementer`, `plan-reviewer` and `reviewer`, which use `inherit`; the builders also take each task's `Model:`/`Effort:` per dispatch; the builders carry the implementer contract verbatim, checked by `tests/agents.sh`.
- `plugins/dev-flow/commands/*.md` — slash commands (`/dev-flow:spec`, `/dev-flow:build`, `/dev-flow:init-hooks`, `/dev-flow:init-rules`, `/dev-flow:init-codegraph`, `/dev-flow:onboard`, `/dev-flow:threat-model`); same `model:` frontmatter.
- `plugins/dev-flow/skills/*/SKILL.md` — the eleven dev skills; each is one directory with one `SKILL.md`.
- `plugins/dev-flow/hooks/hooks.json` — wires `PreToolUse` (pre-write-guard), `PreToolUse` on `Agent|Task` (implementer-gate, which gates `implementer` and the five builders), `PostToolUse` (post-edit-check), `Stop` (stop-gate), `PreCompact` (pre-compact-snapshot) and `SessionStart` (session-start-restore) to scripts in `hooks/scripts/`.
- `plugins/dev-flow/hooks/scripts/*.sh` — the six hooks, pure bash + jq.
- `plugins/dev-flow/scripts/guidance-target.sh` — detects whether `AGENTS.md` or `CLAUDE.md` is canonical; used by `setup-rules` and `init-rules`.
- `plugins/dev-flow/scripts/hooks-policy.sh` — reports whether on-disk managed settings block hooks (`allowManagedHooksOnly`/`disableAllHooks`) or project permission rules; used by `init-hooks`/`onboard` step 0 to enter hookless mode after a dead guard probe.
- `plugins/dev-flow/scripts/security-targets.sh` — fail-closed allow/refuse decision for a target URL and requested load against the committed `.claude/security-targets.json`; tested by `tests/security-targets.sh`.
- `plugins/dev-flow/scripts/plan-check.sh` — deterministic structural validator for `.claude/plans/<slug>.md` (exit 0 ok, 1 findings, 2 usage; `--json`, `--strict`, `--template`), run by `/dev-flow:spec`, `/dev-flow:build` step 0, the implementer-gate hook and the stop gate (it also prints `open=` and `blocked=`; the stop gate's plan check is tested by `tests/stop-gate.sh`, which also pins the retry-cycle golden); tested by `tests/plan-check.sh`.
- `plugins/dev-flow/scripts/plan-schema.sh` — the only definition of the plan contract's value sets and finding codes, sourced by `plan-check.sh`; see `.claude/rules/plans.md`.
- `plugins/dev-flow/scripts/plan-scope.sh` — lists changed paths against a base that are in no task's Files block or Deviations line (`drift=` lines; exit 0 clean, 1 drift, 2 usage), run by `/dev-flow:build` step 5 for the reviewers; tested by `tests/plan-scope.sh`.
- `plugins/dev-flow/scripts/review-risk.sh` — deterministic keyword check of a diff for security-sensitive paths and lines (`risk=` lines; exit 0 clear, 1 risky, 2 error), run by `/dev-flow:build` step 5 and the `pr-review` skill; tested by `tests/review-risk.sh`.
- `plugins/dev-flow/scripts/asset-lint.sh` — deterministic lint of the plugin's skills, agents, commands and rules: frontmatter syntax, required fields, name matches directory or stem, agent `tools:` allowlist, MCP server names against `.mcp.json`, `/dev-flow:` and agent references, a size budget and skill description similarity (exit 0 ok, 1 errors, 2 usage); run by `.claude/test-cmd` and the `asset-lint` job in `.github/workflows/evals.yml`; tested by `tests/asset-lint.sh`.
- `plugins/dev-flow/scripts/plan-edit-check.sh` — compares a plan snapshot with the plan after an implementer run and fails on any edit outside that task's forward `Task status:` move, Files additions and its own appended Deviations lines; run by `/dev-flow:build` step 4; tested by `tests/plan-edit-check.sh`.
- `plugins/dev-flow/scripts/worktree.sh` — creates `.claude/worktrees/<slug>` on a new branch from a given start point (`HEAD` or the default branch) and copies the matching plan and spec into it when present, for the worktree mode of `/dev-flow:build` and the `git-workflow` skill; tested by `tests/worktree.sh`.
- `plugins/dev-flow/scripts/default-branch.sh` — detects the default branch from local refs (`origin/HEAD`, then `main`/`master`/`develop`, never fetching) and whether it is checked out, for the base question in `/dev-flow:build` and the `git-workflow` skill; tested by `tests/default-branch.sh`.
- `plugins/dev-flow/scripts/branch-name.sh` — builds a new branch name `[<prefix>/]<type>/<name>` from a type (`feature`, `fix`, `chore`, `refactor`), a slug and the optional committed one-line `.claude/branch-prefix`, checked with `git check-ref-format`, for `/dev-flow:build` and the `git-workflow` skill; tested by `tests/branch-name.sh`.
- `ci/eval-run.sh`, `ci/eval-gate.sh` — the one documented `claude plugin eval` invocation (tier `pr`|`nightly`) and its jq gate (pass, fail or inconclusive, exits 0/1/2); repo-only; tested by `tests/eval-run.sh`, `tests/eval-gate.sh`, and grader patterns by `tests/eval-graders.sh`.
- `.github/workflows/evals.yml` — PR tier (deterministic graders) and nightly tier (two-arm, Δ-gated); needs the `ANTHROPIC_API_KEY` secret.
- `tests/*.sh` — repo-only behavioural test suites (not shipped in the plugin), run by `.claude/test-cmd`.
- `plugins/dev-flow/evals/` — `claude plugin eval` cases (billed; run locally only with approval, via `ci/eval-run.sh`; CI runs them per the workflow); `results/` is gitignored.
- `plugins/dev-flow/templates/` — stack rule templates (`rules/*.md`) and hook-command examples (`*.docker.example` for containerised toolchains, `frontend.test-cmd.example` and `frontend.lint-cmd.example` for tsc/eslint/vitest).
- `install.sh` — colleague onboarding script (installs dev-flow + CodeGraph); on a TTY it shows an interactive component checklist and coloured output, degrading to plain non-interactive output under `-y`/CI/piped input/`--no-color`; defaults to the dgiotas/dev-flow GitHub source when piped (curl | bash); DEV_FLOW_VERSION pins a dev-flow--v<ver> tag; tested by `tests/install.sh`.
- `uninstall.sh` — removes dev-flow (opt-in `--remove-tools` for the CodeGraph binary); `curl | bash`-safe like `install.sh`; tested by `tests/uninstall.sh`.

## Conventions

- Hook scripts follow a strict stdin-JSON-in / exit-code-out contract — see `.claude/rules/hook-scripts.md` before touching `hooks/scripts/*.sh`.
- Skill `description` frontmatter drives auto-invocation, not just documentation — see `.claude/rules/skills.md` before touching `skills/*/SKILL.md`.
- Plans follow the contract in `.claude/rules/plans.md`; change the contract in `plugins/dev-flow/scripts/plan-schema.sh` first, and keep `tests/plan-check.sh` green.
- Plan task titles may carry a tag (`[backend]`, `[frontend]`, `[qa]`, `[devops]`, `[docs]`, defined in `plan-schema.sh`); `/dev-flow:build` routes each tag to its builder and untagged tasks to `implementer`. Change the contract in `implementer.md` and copy it into the five builders in the same commit, or `tests/agents.sh` fails.
- Frontmatter in every `skills/*/SKILL.md`, `commands/*.md` and `agents/*.md` must be valid YAML, or GitHub and markdown viewers fail to render it. Single-quote a `description` that contains `: ` and an `argument-hint` that starts with `[...]` (`<...>` hints are fine). `bash .claude/test-cmd` parses every `.md` frontmatter and catches this.
- Agent/command frontmatter `model:` (`opus`/`sonnet`/`haiku`/a model id/`inherit`) pins the model for that stage regardless of what model is running the parent session. `implementer`, `plan-reviewer` and `reviewer` use `inherit` instead: a plan's `Model:`/`Effort:`, `Plan review:` and `Review:` lines route them per dispatch through the Agent tool's `model` and `effort` parameters, and a missing line means the session's current model and effort (see README "Model routing").
- `AGENTS.md`, `CLAUDE.md` and `.claude/rules/*.md` are gated by `pre-write-guard.sh`: any `Write`/`Edit`/`MultiEdit` to an *existing* one of these is blocked until the user approves the exact diff and a single-use marker is created. This applies here too.
- `CLAUDE.md` in this repo is a symlink to `AGENTS.md` — never edit `CLAUDE.md` directly; the guard refuses it outright with no approve-and-retry path. Edit `AGENTS.md`.
- Keep new skills/agents/commands consistent with the existing "report-only unless told to fix" / "never push, merge or force-push without approval" posture documented in `README.md` — don't add a skill or hook that acts destructively by default.
- Never add AI-attribution trailers to commit messages or PR descriptions in this repo — no `Co-Authored-By: Claude ...`, no `🤖 Generated with Claude Code`, no similar line. Omit them entirely, even if a harness default would otherwise add one.

## Hazards

- No CI for `.claude/test-cmd` as a whole: on GitHub only the billed eval workflow and its free `asset-lint` job run. `.claude/test-cmd` only runs inside a Claude Code session, via the stop-gate hook.
- Bumping `plugins/dev-flow/.claude-plugin/plugin.json` `version` is the release mechanism — forgetting it means colleagues' `/plugin update` sees no change. Non-Anthropic marketplaces (a local directory, or a non-Anthropic GitHub repo) don't auto-update, so an unbumped or un-updated plugin means colleagues keep running the copy they installed on day one, and its hooks silently behave like the old version.
- If this repo ever runs the plugin's own hooks against itself, `pre-write-guard.sh`'s approval markers live under `.claude/.approved-writes/`, and the stop gate writes `.claude/.stop-gate-state` / `.claude/.stop-gate-pass` / `.claude/.stop-gate-plan` / `.claude/stop-gate-giveup.log`, and the compaction snapshot writes `.claude/.devflow-state.json` — keep those gitignored, they're local run state, not content to commit.
- `README.md` marks several claims "not yet verified" / "unverified here" (e.g. whether command `model:` frontmatter actually pins the model live, hooks firing inside a real session). Don't restate those as settled fact.
