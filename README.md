<div align="center">

# dev-flow

### Spec-then-build for Claude Code: a strong model plans and reviews, a cheaper one codes

Quality-gate hooks, a guard on your guidance files, bundled MCP servers and eleven dev skills, in one plugin.<br>
**Planned work. Enforced gates. Reviewed diffs.**

</div>

## Why dev-flow

Agents left to their own devices code fast and skip the parts that keep code maintainable: planning before the diff, and checking after it. dev-flow is a Claude Code plugin that puts a strong model in charge of the plan and the review, and a cheaper model in charge of typing it in. `/dev-flow:spec` has Opus write a spec and a test-first, task-by-task plan you approve; replying `ok build` or running `/dev-flow:build` has the agent named by each task's title tag (`implementer` when untagged) build it one task at a time on the model and effort the plan names for that task, then hands the finished diff to the `reviewer` on the plan's `Review:` model, and to `security-reviewer` (always Opus) when the diff [touches risky areas](#review-risk-check); a plan-reviewer, `implementer` or `reviewer` job the plan does not route runs on your session's current model and effort, and a tag-routed builder with no `Model:` line runs on its own frontmatter model. Two hooks enforce the parts an agent would otherwise skip: a pre-write guard blocks unapproved edits to `AGENTS.md`/`CLAUDE.md`/`.claude/rules/*.md`, and a stop gate blocks "done" while `.claude/test-cmd` fails; where an organization's managed settings block plugin hooks, dev-flow falls back to explicit, instruction-level checks instead (see [Managed settings: hooks disabled by your organization](#managed-settings-hooks-disabled-by-your-organization)). It also bundles MCP servers and eleven dev skills.

## Getting Started

### Prerequisites

Required: Claude Code, `jq`, `git`, `curl` (for the one-liner installer). Optional: Node 18+ (needed by the Context7 and Chrome DevTools MCP servers, and by `npm` for the bundled CodeGraph MCP server) and `uv` (needed by the Semble MCP server), native language tools (see *Containerised toolchains* — you do **not** need them installed on the host). Hooks run through `bash`, so no `chmod` is needed.

### Installation

```bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/install.sh | bash
```

Installs dev-flow + CodeGraph, non-interactively. Pass flags after bash -s --, for example:

```bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/install.sh | bash -s -- --skip-codegraph
```

For the interactive checklist instead of the defaults:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/install.sh)
```

**Specific version:**

```bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/install.sh | DEV_FLOW_VERSION=1.12.0 bash
```

Installs git tag `dev-flow--v1.12.0` (available from 1.12.0 on; see the tag list at https://github.com/dgiotas/dev-flow/tags). An unknown version fails loudly with git's `Remote branch … not found`. Switching an already-installed version: see "Switching version / downgrading" below.

**From a clone:**

```bash
git clone https://github.com/dgiotas/dev-flow.git && cd dev-flow && bash install.sh
```

On a terminal, a plain `bash install.sh` shows an interactive checklist to pick components; passing any selection flag or running non-interactively (`-y`/`--non-interactive`, CI, or piped input) skips the prompt. `--dry-run` does not skip the prompt: on an interactive terminal it still shows the checklist, then exits after printing the Plan instead of installing anything.

**Manual** (inside a Claude Code session):

```text
/plugin marketplace add dgiotas/dev-flow                  # pin a version: dgiotas/dev-flow#dev-flow--v1.12.0
/plugin install dev-flow@dev-flow-marketplace
```

<details>
<summary>Installer flags</summary>

| Flag | Effect |
|---|---|
| `--skip-codegraph` | don't install the CodeGraph MCP server binary |
| `-y`, `--yes`, `--non-interactive` | force non-interactive mode even on a TTY |
| `--no-color` | disable coloured output |
| `--dry-run` | show the plan, then exit 0 without installing anything |
| `--help` | print usage and exit |
| `DEV_FLOW_VERSION=x.y.z` | env var: install that tagged release (`dev-flow--vx.y.z`; available from 1.12.0) |

Re-running is safe. Every step is time-limited and shows its own output on failure, so it reports errors instead of stalling.

</details>

<details>
<summary>What the installer does</summary>

1. Checks prerequisites (`claude`, `jq`, `git`, optionally `node`, `uv`, `codegraph`, `php`, `docker`, `timeout`).
2. Adds the dev-flow marketplace, then installs the plugin.
3. Installs the CodeGraph MCP server binary (`npm install -g @colbymchenry/codegraph@1.6.2`), unless skipped.
4. Verifies with `claude plugin list` and prints next steps.

</details>

<details>
<summary>Switching version / downgrading</summary>

A marketplace can't be re-added from a different source or tag — `claude plugin marketplace add` refuses with `Cannot add marketplace "dev-flow-marketplace": its network source differs…`. To switch version (including downgrading), run `uninstall.sh` first, then the installer with the `DEV_FLOW_VERSION` you want (or none, for latest `main`):

```bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/uninstall.sh | bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/install.sh | DEV_FLOW_VERSION=1.12.0 bash
```

Per-repo files (`.claude/test-cmd`, `.claude/rules`, etc.) are untouched either way.

</details>

<details>
<summary>Uninstalling</summary>

```bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/uninstall.sh | bash
```

Removes only the dev-flow plugin and marketplace — and, since context7/semble/codegraph/chrome-devtools are registered in the plugin's own `.mcp.json`, the bundled MCP servers go with it. A user-scope chrome-devtools server you added yourself before 1.27.0 stays; remove it with `claude mcp remove --scope user chrome-devtools`. Flags, each a one-liner:

```bash
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/uninstall.sh | bash -s -- --remove-tools
curl -fsSL https://raw.githubusercontent.com/dgiotas/dev-flow/main/uninstall.sh | bash -s -- --dry-run
```

`--remove-tools` also removes the CodeGraph binary (`npm uninstall -g @colbymchenry/codegraph`). `--dry-run` prints what would run without removing anything. From a clone: `bash uninstall.sh …` with the same flags.

**Manual leftovers.** Things the script doesn't touch:

```bash
# 1. See what is actually installed before removing anything
claude plugin list
claude plugin marketplace list
claude mcp list

# 2. CodeGraph — only relevant if you installed before v1.11.0, when
#    install.sh registered it globally in ~/.claude.json, outside the plugin.
#    From v1.11.0 the plugin-scoped one is removed with the plugin.
#    Confirm the exact server name from `claude mcp list` first.
claude mcp remove codegraph
npm uninstall -g @colbymchenry/codegraph
```

Then check `~/.claude/settings.json` for any leftover `hooks` entries mentioning `codegraph` (dev-flow's own hooks live inside the plugin and disappear with it), and restart Claude Code.

**Per-repo leftovers.** Uninstalling the plugin does not touch files it wrote into your repos. Remove per repo as wanted:

```bash
rm -f  .claude/test-cmd .claude/test-cmd-retries .claude/lint-cmd
rm -rf .claude/.approved-writes .claude/.stop-gate-state .claude/.stop-gate-pass .claude/.stop-gate-plan .claude/stop-gate-giveup.log .claude/.devflow-state.json
rm -rf .claude/rules            # only if these were generated and you don't want them
rm -rf .codegraph               # CodeGraph index
# .claude/specs and .claude/plans are local work product (add them to .gitignore) — keep them
```

`AGENTS.md` / `CLAUDE.md` edits are in git, so revert those with `git diff` / `git checkout --` as normal.

If you kept a backup before first installing (`cp -r ~/.claude ~/.claude.bak-<date>`, `cp ~/.claude.json ~/.claude.json.bak-<date>`), restoring those is the fastest full reset.

Verified: `uninstall.sh`'s default path — removing the dev-flow plugin and marketplace — was run for real against an isolated `CLAUDE_CONFIG_DIR` temp config, confirming dev-flow was installed and then fully removed, checked with `claude plugin list` / `marketplace list`. `--remove-tools` was verified only against a fake `claude` (`tests/uninstall.sh` dry-runs it), not by actually removing CodeGraph from a real install. The manual leftover items above (1, 2) are **not** verified — they depend on what those tools registered on your machine, so check `claude mcp list` between steps rather than trusting the commands blindly.

</details>

<details>
<summary>Try without installing</summary>

From a clone, without registering any marketplace:

```bash
claude --plugin-dir ./plugins/dev-flow
```

</details>

### First Steps

Restart Claude Code, then verify with `/plugin`, `/mcp`, `/agents`, `/hooks`. Then, once per repo you work in:

```text
/dev-flow:onboard                # runs the whole per-repo sequence below in order, pausing for guard approval
```

Or run the steps yourself:

```text
/dev-flow:init-codegraph        # structure index for the codegraph MCP server (also adds .codegraph/ to .gitignore)
"Set up AGENTS.md for this repo" # setup-rules skill (guidance file + rules + hook commands in one go)
/dev-flow:init-hooks            # reads your AGENTS.md/Makefile/CI, writes + verifies .claude/test-cmd (and lint-cmd)
/dev-flow:init-rules php        # or java | python | node | all: copies verified rule templates into .claude/rules
```

The pre-write guard fires on **every** run (where hooks run) — by design at step 0's probe (that is the liveness proof), which leaves a throwaway `.claude/rules/devflow-guard-probe.md` the command cannot delete, so it hands you a one-line `rm`; and again at any later write to an `AGENTS.md`/`CLAUDE.md`/`.claude/rules/*.md` that already exists. That is intended, not a bug (not yet run end to end in a live session).

## Ways of Working

Three peer paths. The hooks (guard, per-edit checks, stop gate, compaction snapshot) apply on all of them, unless your organization's managed settings block plugin hooks — see [Managed settings: hooks disabled by your organization](#managed-settings-hooks-disabled-by-your-organization).

| Path | What it adds |
|---|---|
| Plain request | Skills fire from the request itself — "how does X work" (investigate), "this is broken" (fix-bug), "commit this" (git-workflow), "review this for security", "is this migration safe", "verify it's done". |
| `/dev-flow:spec` → reply `ok build` | Plan, approve, build in the same conversation; orchestration stays on the session model. |
| `/dev-flow:spec` → `/dev-flow:build <slug>` | Same, but orchestration switches to Sonnet. |

```text
/dev-flow:spec add rate limiting to the ticket search API
   -> Opus checks 7 ambiguity categories against the code; only a blocking unknown stops to ask you (one message, at most five questions)
   -> Opus proposes a model and effort for the plan review, each task and the final review; the summary lists them
   -> plan-check validates the plan; findings go back to the architect, at most 3 times
   -> plan-reviewer, on the plan's Plan review: model (never below sonnet high), checks the plan against the spec and the code; REVISE goes back to the architect, at most once, then to you
   -> review and edit .claude/plans/<slug>.md; answer any question to override its default
   -> reply "ok build", or run /dev-flow:build <slug> yourself
```

## Workflows

| Command | Use it when | What it does |
|---|---|---|
| `/dev-flow:spec <feature>` | you want an approved plan before any code | Opus `spec-architect` investigates, runs the [clarification check](#clarification-check), writes `.claude/specs/<slug>.md` (ending in "Assumptions and open questions") + `.claude/plans/<slug>.md` with test-first tasks. No code. `plan-reviewer`, on the model and effort the plan names, then checks the plan against the spec and the code ([Plan review](#plan-review)). |
| `ok build` (reply after spec) | the plan is right; keep going in this conversation | Runs the build procedure inline: orchestration on the current model, coding on `implementer` or the task's tag-routed builder at each task's `Model:` and `Effort:`, then `security-reviewer` on its Opus pin if the diff is [risky](#review-risk-check), then `reviewer` at the plan's `Review:`. |
| `/dev-flow:build <slug>` | you want the build phase orchestrated by the cheaper model | Sonnet asks branch (default) or worktree and whether to start from the current (default) or the default branch, runs each task via `implementer` or the agent its title tag names, at each task's model and effort, then `security-reviewer` (only for a [risky diff](#review-risk-check)) and `reviewer` (at the plan's `Review:` model and effort) on the final diff, then `verify-done`. Never merges or pushes (`commands/build.md` steps 2–7). |
| `/dev-flow:onboard` | first time in a repo | CodeGraph index, then guidance file + rules, then verified hook commands, pausing at every guarded write. |

Plans and specs live in `.claude/specs/` and `.claude/plans/` (previously under `docs/`); they are local work product, not committed, so add both to your repo's `.gitignore` (otherwise they show as untracked changes and make the stop gate run tests on Q&A turns). If you choose a worktree when the build asks, it is created at `.claude/worktrees/<slug>` on a new branch from the current or the default branch, whichever you pick, with copies of the plan and spec; gitignore `.claude/worktrees/` too. New branches, from the build or the `git-workflow` skill, are named `[<prefix>/]<type>/<name>`: `<type>` is `feature`, `fix`, `chore` or `refactor`, picked from what the work is, and `<name>` is the plan slug or a short slug. To give a project a prefix, commit a one-line `.claude/branch-prefix` file, for example `team-web`, so a feature branch becomes `team-web/feature/<name>`. Only the branch carries the prefixes; a worktree's directory stays `.claude/worktrees/<name>`.

After upgrading to 1.15.0, move your existing `plans` and `specs` folders from `docs/` into `.claude/` so build and the compaction snapshot find them.

In 1.18.0 new feature branches are named `feature/...` instead of `feat/...`. Existing branches are not renamed; if your tooling or CI matches `feat/*`, make it accept `feature/*` too.

**1.19.0 note:** plans written before 1.19.0 are refused by `/dev-flow:build`, because they lack the plan contract (see [Plan contract and plan-check](#plan-contract-and-plan-check)). Fix one by regenerating it with `/dev-flow:spec`, or by adding these four header lines, which include a recorded `Override: all plan` line:

```text
Status: APPROVED
Approved: yes
Spec: .claude/specs/<slug>.md
Override: all plan: written before the 1.19.0 plan contract
```

Model pinning per stage is documented in frontmatter but not verified live — see Model routing.

## Other Commands, Skills and Agents

| Name | Kind | Purpose |
|---|---|---|
| `/dev-flow:init-rules <stack>` | Command | Adapts stack rule templates into the repo's `.claude/rules`. |
| `/dev-flow:init-hooks` | Command | Derives `.claude/test-cmd` / `lint-cmd` from your AGENTS.md, Makefile, manifests or CI, then verifies them. |
| `/dev-flow:init-codegraph` | Command | Builds/refreshes the local CodeGraph index for this repo. |
| `/dev-flow:threat-model [scope]` | Command | Maps the API surface to OWASP API Top 10 / CWE with cited evidence via `threat-modeler`; saves `docs/threats/<slug>.md` for review. Report-only. |
| `spec-architect` (Opus) | Agent | Investigates, resolves ambiguities, writes spec and plan. |
| `plan-reviewer` (routed) | Agent | Judges a plan that passed plan-check against its spec and the code it touches; replies `PASS` or `REVISE` with cited findings. Read-only allowlist (Read, Grep, Glob, codegraph). |
| `implementer` (routed) | Agent | Implements one plan task test-first, escalates with `BLOCKED`. Tool allowlist: read, edit, write, Bash, codegraph and context7; no web fetch or search, no subagents, no semble or browser tools. |
| `backend-implementer`, `frontend-implementer`, `qa-engineer`, `devops-engineer`, `docs-writer` (routed) | Agent | Tag-routed builders: `/dev-flow:build` sends a `[backend]`, `[frontend]`, `[qa]`, `[devops]` or `[docs]` task to the matching agent and an untagged one to `implementer`. Each carries the implementer contract verbatim (checked by `tests/agents.sh`) plus its own rules; `frontend-implementer` and `qa-engineer` also get the `chrome-devtools` tools; `qa-engineer` uses the repo's e2e runner and sets up Playwright when there is none. No subagent tools. |
| `security-reviewer` (Opus) | Agent | Security review of a final diff: in `/dev-flow:build` step 5 and in `pr-review`, only when the [risk check](#review-risk-check) is not clear. Read-only (Read, Grep, Glob, codegraph). |
| `requirements-analyst` (Opus) | Agent | Turns a rough request into acceptance criteria, non-goals and open questions for `/dev-flow:spec`. Read-only; no command dispatches it, so ask for it by name. |
| `bug-triager` (Sonnet) | Agent | Reproduces a reported bug and names its root cause and the failing test to write; edits nothing; no command dispatches it, so ask for it by name, then fix with `fix-bug`. |
| `reviewer` (routed) | Agent | Diff review against spec. No shell or file-writing tools (Read, Grep, Glob, codegraph), so it cannot change the tree or git state; `/dev-flow:build` passes in the diff, commit log and test-command result. |
| `threat-modeler` (Opus) | Agent | Read-only and offline (no file-writing, shell or web tools); returns the threat model as text. |
| `code-intel` | Skill | Picks Semble, CodeGraph, Context7, DevTools or `rg`. |
| `investigate` | Skill | Read-only, cited codebase Q&A. |
| `fix-bug` | Skill | Red test, root cause, minimal fix, verify. |
| `verify-done` | Skill | Evidence before saying "done". |
| `visual-verify` | Skill | Browser check of a UI change via `chrome-devtools`: screenshots, console and network errors, design tokens. Report-only. |
| `setup-rules` | Skill | Generates `CLAUDE.md` and rules from the repo. |
| `dead-code-audit` | Skill | Report-only cleanup audit. |
| `git-workflow` | Skill | Branches (named `[<prefix>/]<type>/<name>`, asking branch or worktree, and current or default branch as the base, for a new one), commits, PR text, review feedback. Never pushes unasked. |
| `security-review` | Skill | Auth, injection, secrets, PCI-adjacent and dependency checklist. Report-only. Points to `/dev-flow:threat-model` for whole-surface modelling. |
| `pr-review` | Skill | Reviews a GitHub PR, GitLab MR or local diff: `reviewer` on Sonnet, plus `security-reviewer` only for a [risky diff](#review-risk-check). Never checks out, runs, comments or approves. |
| `db-migration` | Skill | Expand/migrate/contract, backfills, rollback. Never runs against shared DBs. |
| `post-edit-check` | Hook | Syntax and lint on each edited file (PHP, Python, TS/JS, JSON). |
| `stop-gate` | Hook | Runs `.claude/test-cmd` before Claude can finish, retrying up to 3 times before giving up (see below). |
| `pre-write-guard` | Hook | Gates every change (Write/Edit/MultiEdit, plus Bash commands that look like they write the file directly) to `AGENTS.md` / `CLAUDE.md` / `.claude/rules/*.md`, and refuses edits to a `CLAUDE.md` that only points at `AGENTS.md` (see below). |
| `pre-compact-snapshot` | Hook | Before compaction, saves the active plan, task counts by `Task status:` (done, in progress, total), git branch/counts and BLOCKED lines to `.claude/.devflow-state.json` — no file contents (see below). |
| `implementer-gate` | Hook | Before an `implementer` or tag-routed builder dispatch, runs `plan-check.sh` on the plan named in the prompt's `Plan:` line and denies the call unless the plan passes and has `Approved: yes` (see [Implementer gate](#implementer-gate)). |
| `session-start-restore` | Hook | At session start, injects that snapshot (≤15 lines) if it is under 24 h old. |
| context7, semble, codegraph, chrome-devtools | MCP | All four bundled in `.mcp.json`, start automatically. CodeGraph additionally needs its binary on PATH (`install.sh` installs it) and a per-repo `codegraph init` for results. |

## Documentation

Deeper detail on the gates, guidance files, per-repo config and integrations referenced above.

### Pre-write guard

A mechanical gate, not just an instruction the model might skip. `pre-write-guard` runs before every `Write`, `Edit`, `MultiEdit` **and** `Bash`. If the target is `AGENTS.md`, `CLAUDE.md` or `.claude/rules/*.md` and the file already exists, the change is **blocked** (exit 2) and the message sent back to Claude contains:

- the precise change — a unified diff for a whole-file `Write`, or the exact before/after text for a targeted `Edit`/`MultiEdit`,
- an instruction to show it to you verbatim and wait for an explicit yes/no,
- the exact `mkdir`/`printf` command creating a single-use approval marker bound to that change.

Only then does the retried call succeed, and the marker is consumed — so any revision needs a fresh approval. The marker hash binds path + exact change + the file's current content, so it can't be reused for a different change and is invalidated if the file moved on underneath it. No-op changes and brand-new files pass straight through.

If `jq` is missing, the guard exits 2 with a clear message naming the missing dependency, rather than allowing the write.

Verified by running the script against all of it: `Edit`, `MultiEdit` and `Write` each block; approve-then-retry succeeds and consumes the marker; a different change blocks again; a stale marker after the file changed blocks again; unguarded files and no-ops pass. Not yet observed firing inside a live Claude Code session.

Add `.claude/.approved-writes/` to `.gitignore`.

### AGENTS.md or CLAUDE.md

`setup-rules` and `/dev-flow:init-rules` run a detector first and follow the convention already in the repo instead of imposing one:

```bash
bash plugins/dev-flow/scripts/guidance-target.sh    # prints link_kind / canonical / edit / never_edit
```

| Found in repo | What gets edited |
|---|---|
| `CLAUDE.md` is a **symlink** to `AGENTS.md`, a **hard link** to it, or **imports** it (`@AGENTS.md`) | **`AGENTS.md` only — `CLAUDE.md` is never touched** |
| `AGENTS.md` only | `AGENTS.md` (+ a `CLAUDE.md` pointer so Claude Code loads it) |
| `CLAUDE.md` only | `CLAUDE.md` |
| Both, unlinked | It asks which is canonical, and won't duplicate rules across both |
| Neither | It asks; default is `AGENTS.md` plus a pointer |

#### When CLAUDE.md is only a pointer, editing it is refused outright

This is enforced, not advisory. If `CLAUDE.md` is linked to `AGENTS.md` in any of those three ways, `pre-write-guard` **refuses** every `Write`/`Edit`/`MultiEdit` to it and redirects to `AGENTS.md` — with no approve-and-retry path, because there is nothing worth approving:

- **symlink or hard link** — writing to `CLAUDE.md` rewrites `AGENTS.md` *through the link*, so a diff shown for one file lands in the other. That is the dangerous case.
- **`@AGENTS.md` import** — anything added there is duplicated or lost.

Detection covers relative and broken symlinks, hard links (by inode), and an `@AGENTS.md` mention anywhere in the file (`@AGENTS.md`, `@./AGENTS.md`, `@docs/AGENTS.md`, or inline in a sentence). An independent `CLAUDE.md` with no link is *not* refused — it goes through normal diff-and-approve gating.

Escape hatch, for the one legitimate case (you want to fix the pointer line itself). The model is told not to create this itself:

```bash
mkdir -p .claude/.approved-writes && touch .claude/.approved-writes/ALLOW-CLAUDE-MD-EDIT
```

It is single-use and only downgrades the refusal to the normal diff-and-approve gate.

Verified against all of it: symlink, hard link, `@AGENTS.md` import, an inline import mention, a broken symlink, an independent `CLAUDE.md`, and the override — and confirmed that with a symlink in place `AGENTS.md` was left byte-for-byte untouched rather than silently rewritten.

Claude Code reliably reads `CLAUDE.md`; whether it natively reads `AGENTS.md` depends on your version, so the skill doesn't assume it. When `AGENTS.md` is canonical and no pointer exists yet, it adds one and tells you which — a symlink (`ln -s AGENTS.md CLAUDE.md`, any version) or a `CLAUDE.md` containing just `@AGENTS.md` (import syntax, version-dependent).

### Stop gate

`stop-gate` blocks Claude from finishing while `.claude/test-cmd` fails, up to a cap, then gives up loudly instead of blocking forever:

- Each failure increments a counter in `.claude/.stop-gate-state` and is reported back to Claude as `attempt N/max (harness cap H)`, with the number of consecutive stop-hook continuations so far.
- After the cap (default **3**) it stops blocking, appends a `Quality gate: giving up...` banner to `.claude/stop-gate-giveup.log`, and emits a one-line `systemMessage` warning (`Quality gate gave up: … Work is NOT verified.`), which per the Claude Code hooks docs is shown to you. The full banner is only in the log: per those docs a hook's stderr on exit 0 is not shown, so Claude itself should never see it.
- A pass at any point clears the counter. The next failure after a give-up starts a fresh cycle at attempt 1.
- A pass also stores a SHA-256 fingerprint of the work tree (HEAD, the tracked diff, the untracked files and the test-cmd) in `.claude/.stop-gate-pass`. While the tree still matches it, later turn ends skip `.claude/test-cmd` instead of re-running it. The fingerprint covers the whole repository, also when `CLAUDE_PROJECT_DIR` is a subdirectory of it. Changes to gitignored files and under the project's own `.claude/worktrees/` (the one in `CLAUDE_PROJECT_DIR`) do not count; when `CLAUDE_PROJECT_DIR` is a subdirectory, an unignored worktree under the repository root's `.claude/worktrees/` counts as an untracked nested repository and keeps the cache off. The cache is off while the repo has submodules, an untracked nested repository or an untracked directory symlink, and when neither `sha256sum` nor `shasum` is installed; delete that file to force a run.
- Change the cap per repo: put a number in `.claude/test-cmd-retries`, or set `DEV_FLOW_STOP_GATE_MAX` in your shell.
- Add `.claude/.stop-gate-state`, `.claude/.stop-gate-pass`, `.claude/.stop-gate-plan` and `.claude/stop-gate-giveup.log` to `.gitignore`.

The gate also checks plans. On a turn that changed files, it runs `plan-check.sh` on every `.claude/plans/*.md` whose header says `Status: IN_PROGRESS`. If the output has `open=` or `blocked=` lines, the plan is incomplete and the gate blocks with the header `Plan incomplete (attempt N/max ...)`, naming each plan and listing those lines. It uses the same counter and caps as a failing `.claude/test-cmd`, and runs even with no `.claude/test-cmd` when such a plan exists. It blocks once per plan state and session: it keeps a SHA-256 of the payload's `session_id` and the reported lines in `.claude/.stop-gate-plan`, and on a later stop in the same session with the same lines it does not block again for the plan. If the tests pass, it shows you the systemMessage `Plan not finished: an IN_PROGRESS plan in .claude/plans still has open or blocked tasks (reported once, not blocking again).`; if `.claude/test-cmd` keeps failing until the gate gives up, the give-up systemMessage names the plan too. A new session blocks once more for the same state; whether `claude --resume` keeps the session id is not verified here. Two live sessions in the same checkout share `.claude/.stop-gate-plan` and the failure counter, so each stop overwrites the other session's signature and the plan re-blocks on their alternating stops, each re-block costing a continuation and a failed attempt; the retry cap bounds each run of re-blocks, but every switch between the sessions costs one more continuation, and a tight interleave can end in the give-up message; it fails closed. So a build pause that ends a turn (a `Manual:` task waiting for you, a step-4 stop, a plan-edit-check stop, a BLOCKED halt) costs one continuation, not the whole retry cycle. A task reaching `Task status: DONE` or a resolved BLOCKED line changes the state and re-arms the block. When it gives up, the `systemMessage` names the cause: `.claude/test-cmd still fails`, `an IN_PROGRESS plan in .claude/plans is not finished`, or both. To get past it, finish the build, resolve the BLOCKED line (rewrite it as `- Task N: RESOLVED: <decision>`), or set `Status: APPROVED`. A plan copy inside a worktree is not gated, because the gate reads only `.claude/plans/` under `CLAUDE_PROJECT_DIR`, the main checkout.

#### Claude Code's own stop-hook cap

Claude Code documents a separate cap ([Stop input](https://code.claude.com/docs/en/hooks#stop-input)). After Stop hooks have continued a turn 8 times in a row, it overrides the next block and ends the turn with a warning of its own. `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` changes the cap, and `0` turns it off. The count is shared by every Stop hook (other plugins, your settings hooks, `/goal`), not kept per hook.

- The gate counts consecutive continuations from the payload's `stop_hook_active` and stores the count next to the failure counter (`<failures> <continuations>`).
- Its retry cap stays below the harness cap: a configured value at or above it is reduced to cap − 1, and the first block message says so.
- If one more block would reach the harness cap, because other Stop hooks have already kept the turn going, it gives up with the banner instead of blocking.
- It reads `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` from its own environment and assumes 8 when the variable is unset or not a number.

When dev-flow is the only Stop hook and both caps are at their defaults (3 and 8), the cap logic never triggers (the message text and state-file format do change): the gate gives up long before the harness cap. It matters when other Stop hooks block in the same session, or when you set the retry cap at or above the harness cap.

The cap's behaviour is taken from the Claude Code docs and tested by running the script directly, not yet observed in a live session. The same goes for what is shown on give-up and on a pass over an already-reported plan (the `systemMessage`, and stderr on exit 0 not being shown).

### Compaction snapshot

Before compaction (`PreCompact`, manual or auto), `pre-compact-snapshot` writes `.claude/.devflow-state.json`. On `SessionStart` (`startup|resume|compact`), `session-start-restore` injects a summary of at most 15 lines into the session if that file is under 24 hours old. Neither hook can block anything: failures are silent and both exit 0.

Captured:

- the schema version (`schema_version` 2) and `saved_at`,
- the most recently modified `.claude/plans/*.md` (repo-relative path and slug) and the counts of its `Task status:` lines (done, in progress, total), which are `null` if it has none,
- the git branch, short HEAD, and **counts** of staged, unstaged and untracked files,
- the stop-gate attempt counter and `giveup_logged_at`, the give-up log's modification time (the stop gate records no session id, so "gave up in this session" can't be told reliably),
- up to 10 plan lines containing `BLOCKED`, with absolute paths replaced by `<path>` on a best-effort basis and each cut to 200 characters.

Not captured, deliberately: file contents or diffs, file names (only counts), source code, conversation or prompt text, the hook payload (`session_id`, `transcript_path`, `cwd`, `custom_instructions`), absolute paths outside BLOCKED lines, and anything outside `.claude/plans/`, git metadata and the two stop-gate files. The snapshot stores no code, diffs, file names, prompts or payload text; the only free text is the BLOCKED lines.

The injected text looks like this:

```text
dev-flow state saved before the last context compaction at 2026-10-02T09:14:03Z; .claude/plans is the source of truth.
Active plan: .claude/plans/test-feature.md (slug test-feature); 2 of 4 tasks done, 1 in progress.
Git: branch feature/test-feature at 1a2b3c4; 1 staged, 1 unstaged, 1 untracked files.
Stop gate: 2 failed attempt(s) recorded; give-up log last written at 2026-10-02T08:50:41Z.
Blocked lines in the plan:
- BLOCKED: something
```

Caveats:

- The `implementer` writes a BLOCKED task into the plan's `## Deviations` as `- Task N: BLOCKED: <reason>` (the orchestrator does so as a fallback), so blocked lines appear there until you resolve them.
- BLOCKED lines are copied verbatim apart from that best-effort path rewrite: paths after `[ { < , ; |`, `~/`, `$HOME`, Windows drive paths and paths glued to a word survive, so do not put secrets, card data or sensitive paths in BLOCKED lines.
- "Most recently modified" can pick a newer plan than the one being built. The injected text names the file, and the plan stays the source of truth.
- `jq` is required; without it nothing is written or injected.
- In [hookless mode](#managed-settings-hooks-disabled-by-your-organization) neither hook runs, so the feature is simply absent.

Add `.claude/.devflow-state.json` to `.gitignore`. It is local state and should not be committed; the stop gate does not count it as an untracked change.

Verified by running both scripts against a throwaway repo; not yet observed in a live compaction.

### Plan contract and plan-check

`/dev-flow:spec` writes `.claude/plans/<slug>.md` in a fixed format, and `plugins/dev-flow/scripts/plan-check.sh` checks it mechanically. The format has one definition, `plugins/dev-flow/scripts/plan-schema.sh`; `plan-check.sh --template` prints the plan skeleton from it, and that is what `spec-architect` fills in. The checks are structural only: they never judge whether a plan is good. Whether a plan is right is judged by `plan-reviewer`; see [Plan review](#plan-review).

The header is every line before the first `## ` heading: `Status:` (`DRAFT`, `APPROVED`, `IN_PROGRESS` or `DONE`), `Approved:` (`yes` or `no`), `Spec:` (a repo-relative path that exists), each exactly once, plus an optional `Plan review: <model> <effort>` line for the plan reviewer (`sonnet` or `opus` with `high`, `xhigh` or `max`, never lower), an optional `Review: <model> <effort>` line for the final reviewer, and optional `Override:` lines. `## Tasks` holds `### Task N: <title>` sections numbered 1..n without gaps. A title may start with one tag, `[backend]`, `[frontend]`, `[qa]`, `[devops]` or `[docs]` (`PLAN_TAGS`), which picks the agent `/dev-flow:build` dispatches; an untagged task goes to `implementer`, and every `[qa]` task comes after every implementation task (only `[docs]` and `Manual:` tasks may follow it). Each starts with a `Task status:` line: `NOT_STARTED` (written by `spec-architect`), `IN_PROGRESS` (set by the implementer before it writes any file) or `DONE` (set only after every verify passes), then the labels `Objective:`, `Files:`, `Test first:`, `Test command:` (one backticked command) and `Done when:`, with optional `Change:`, `Depends on:`, `Risk:`, `Model:` (`haiku`, `sonnet` or `opus`) and `Effort:` (`low`, `medium`, `high`, `xhigh` or `max`). The commands pass these to the Agent tool's `model` and `effort` parameters; a missing line means the session's current model and effort (see [Model routing](#model-routing)). A `Files:` entry is `- <verb> <repo-relative path>` with the verb `create`, `modify`, `delete`, `rename` (written `- rename <old> -> <new>`) or `test`. A `Done when:` item of the form ``- run `<command>` and expect <result>`` is a verify command. `## Deviations` holds one-line entries `- Task N: <text>`. A task that cannot be done is recorded as `- Task N: BLOCKED: <reason>`; you resolve it by rewriting the line as `- Task N: RESOLVED: <decision>`. Who writes what:

| Writer | Writes |
|---|---|
| Build orchestrator | the header `Approved:` and `Status:` lines; the `Task status:` line and Deviations line of `Manual:` tasks; a fallback `- Task N: BLOCKED: <reason>` line only when the implementer replied BLOCKED and plan-check prints no `blocked=N` line |
| `implementer` or the task's tag-routed builder (task N only) | task N's `Task status:` from `NOT_STARTED` to `IN_PROGRESS` at start and to `DONE` after verification; new entries appended to task N's `Files:` block; new `- Task N: ...` lines appended to `## Deviations`, including `- Task N: BLOCKED: <reason>` |
| You | `Override:` lines; `BLOCKED:` to `RESOLVED:` rewrites; anything else |

```text
# Plan: greeting

Status: DRAFT
Approved: no
Spec: .claude/specs/greeting.md
Plan review: sonnet high
Review: sonnet medium

## Tasks

### Task 1: Print a greeting

Task status: NOT_STARTED

Objective: Add a greeting script.

Files:
- create src/greet.sh
- test tests/greet.sh

Test first: tests/greet.sh asserts the script prints hello.

Test command: `bash tests/greet.sh`

Done when:
- run `bash tests/greet.sh` and expect exit 0

Risk: low

Model: haiku

Effort: low
```

Usage:

```text
bash plugins/dev-flow/scripts/plan-check.sh [--json] [--strict] <repo>/.claude/plans/<slug>.md
bash plugins/dev-flow/scripts/plan-check.sh --template
```

The repo root comes from the plan's path (`<root>/.claude/plans/<file>.md`), so a plan inside a worktree is checked against that worktree. `--json` prints one JSON object instead of the lines below (it needs `jq`); `--strict` turns every warning left after overrides into an error; `--template` prints the skeleton.

Output, in this order: `plan=`, `status=`, `approved=`, `open=<N>: <title>` for each task whose `Task status:` is not `DONE`, `blocked=<N> line=<L>: <reason>` for each unresolved BLOCKED entry, then one line per finding (`error=<code> task=<N|-> line=<L>: <message>`, `warning=...`, or `overridden=...` with the override's line and reason), then `errors=`, `warnings=`, `overrides=`, `result=ok|fail` and a last `summary=` line. `--json` adds the keys `open`, `blocked` and `declared` (every path a Files block or Deviations line declares). Exit codes: 0 when there are no errors (warnings and overridden findings never fail a non-strict run), 1 when there is at least one error, 2 for a usage problem (`error=usage`, `plan-path`, `plan-missing` or `jq-missing`), which prints `error=` and `summary=` only.

| Code | Severity | Rule |
|---|---|---|
| `crlf` | error | a line ends in CR (reported once, at the first) |
| `header-status` | error | `Status:` is missing, repeated or not in the set |
| `header-approved` | error | `Approved:` is missing, repeated or not in the set |
| `header-spec` | error | `Spec:` is missing, repeated, absolute, has a `..` segment or bad characters |
| `spec-missing` | error | the `Spec:` file does not exist under the root |
| `blocking-row` | error | a row in the spec's "Assumptions and open questions" table has status `blocking` |
| `tasks-missing` | error | no `## Tasks` line, or no task under it |
| `task-heading` | error | a `### ` line in Tasks that is not `### Task <digits>: <title>`, or a `### Task N:` heading outside `## Tasks` (for example after a `## Notes` section), which build would dispatch unvalidated |
| `task-number` | error | the i-th heading is not `Task i` (gaps, duplicates, reordering) |
| `task-status` | error | the first non-blank line of a task is not `Task status:` with `NOT_STARTED`, `IN_PROGRESS` or `DONE`, or is a code fence; an old `- [ ] Done` or `- [x] Done` checkbox gets a message naming its replacement |
| `task-tag` | error | a title starts with `[` but not with `[backend]`, `[frontend]`, `[qa]`, `[devops]` or `[docs]` followed by a space and the title, a tagged task is titled `Manual:` (a `Manual:` task must be untagged), or an untagged, `[backend]`, `[frontend]` or `[devops]` task (not titled `Manual:`) comes after a `[qa]` task |
| `field-missing` | error | a required label is absent |
| `field-empty` | error | a required label has no content (`Files:` with no entries, `Done when:` with no `- ` item) |
| `field-duplicate` | error | a label appears twice in a task, or a `Task status:` line appears after the task's first line |
| `files-entry` | error | a Files line is not `- <verb> <path>` or `- rename <old> -> <new>`, a path has bad characters, or `Files:` has inline text |
| `files-verb` | error | the verb is not `create`, `modify`, `delete`, `rename` or `test` |
| `path-absolute` | error | a path starts with `/` or `~` |
| `path-dotdot` | error | a path has a `..` segment |
| `path-missing` | error | a `modify`, `delete` or `rename` source does not exist (on disk, or created by an earlier task and not deleted by one) |
| `path-exists` | error | a `create` or `rename` target already exists |
| `depends-forward` | error | `Depends on` names this task or a later one |
| `depends-malformed` | error | `Depends on` is not `none` or a comma-separated list of positive integers |
| `risk-value` | error | `Risk` is not `low`, `medium` or `high` |
| `route-value` | error | a task's `Model:` is not `haiku`, `sonnet` or `opus` or its `Effort:` is not `low`, `medium`, `high`, `xhigh` or `max`; or a header `Review:` or `Plan review:` line is repeated or is not `<model> <effort>` from those sets, where `Plan review:` takes only `sonnet` or `opus` with `high`, `xhigh` or `max` |
| `test-command-empty` | error | `Test command:` has no non-empty backticked span |
| `verify-toolchain` | error | a verify command's first word cannot run in this repo's toolchain (below) |
| `placeholder` | error | a placeholder outside backticks and fences (below) |
| `fence-unclosed` | error | a code fence (three backticks or three tildes) opened and never closed, so the rest of the plan is not validated; cannot be overridden |
| `deviation-line` | error | a `## Deviations` line is not `- Task N: <text>` with an existing N |
| `override-malformed` | error | an `Override:` line that does not parse, names an unknown or non-overridable code, or has an empty reason |
| `unlisted-path` | warning | a backticked repo path in a task body that is in no Files block |
| `too-many-files` | warning | a task has more than 6 Files entries |
| `override-unused` | warning | an `Override:` line that matches no finding |

Existence checks (`path-missing`, `path-exists`) walk the tasks in order as a virtual file system, so a file created by an earlier task exists for a later one. Tasks at `IN_PROGRESS` or `DONE` skip these checks, which keeps a mid-build re-run and the resume of an interrupted task green. Placeholders are `TBD` and `TODO` as whole words, plus the phrases `etc.`, `as appropriate`, `similar to task N`, `handle errors` and `update tests accordingly`, outside backticks and code fences; put one in backticks when a plan has to name it. The `## Deviations` section is exempt from the placeholder check (its `- Task N: <text>` shape is still checked), and each deviation is one line. A code fence that is opened and never closed is the error `fence-unclosed`.

The `verify-toolchain` rule: it only runs when `.claude/test-cmd` or `.claude/lint-cmd` exists. Each verify command (the `Test command:` span and every `run` item) is split into segments on `&&`, `||`, `|` and `;`; leading `NAME=value` words are dropped, and the first word of each segment must be in a fixed baseline list (`bash sh cd test [ true false echo printf cat grep awk sed tr cut sort uniq head tail wc diff cmp ls find xargs mkdir rm cp mv touch env jq git`) or be a command word used in `.claude/test-cmd` or `.claude/lint-cmd`. With a `docker compose ...` test-cmd, a bare `php artisan test` is an error and `docker compose exec app php artisan test` passes. The `too-many-files` rule: seven or more Files entries in one task is a warning.

**Overrides.** A false positive is overridden by a header line, written only by you or at your explicit request, never by `spec-architect` or the build to make a plan pass: `Override: <code> task <N>: <reason>`, `Override: <code> plan: <reason>`, with `all` in place of a code to cover every code. A `plan` override matches findings in any task and plan-level ones. Every code can be overridden except `blocking-row` (answer the open question instead), `override-malformed`, `override-unused` and `fence-unclosed`. An overridden finding prints as `overridden=` and is counted in `overrides=`; an override that matches nothing is an `override-unused` warning. Overrides are surfaced every run, in the `/dev-flow:spec` summary, at `/dev-flow:build` step 0, to the `reviewer` (which lists them ahead of its findings) and in the build's final report.

Three gates use the validator:

1. The spec loop: after `spec-architect` returns, `/dev-flow:spec` runs plan-check; findings go back to the architect, for at most 3 revision attempts, and the summary says whether the plan passes or how many errors remain.
2. `/dev-flow:build` step 0 runs plan-check and refuses on exit 1 or 2. On exit 0 it prints the `warning=` and `overridden=` lines, then sets `Approved: yes` and `Status: IN_PROGRESS` (replying `ok build` or invoking `/dev-flow:build` yourself is the approval). Step 3 dispatches tasks one at a time, never in parallel, because each `implementer` writes the plan; the order is that of the `open=` lines, so a re-run resumes at the first task not `DONE`; an `IN_PROGRESS` task was interrupted and is dispatched again. Each dispatch starts with `Plan: <path>` and `Task: <N>`, after the orchestrator copies the plan to `<plan>.before` as a snapshot. Step 4 then runs `plan-edit-check.sh` on the snapshot and the plan (stopping on any finding), re-runs plan-check, and confirms the implementer set its task to `DONE`; if it replied `BLOCKED` the build stops without re-dispatching, with the `- Task N: BLOCKED: <reason>` line in Deviations (the implementer writes it, the orchestrator only as a fallback). Step 6 re-runs plan-check and runs `plan-scope.sh` just before the review, so an override added mid-build and any scope drift reach the reviewer; review-fix dispatches carry the same `Plan:` and `Task:` lines. Step 7 sets `Status: DONE` only when plan-check prints no `open=` and no `blocked=` line. In worktree mode, `Approved: yes`, `Status: IN_PROGRESS` and the final `DONE` are set on the worktree copy (the one named in `Plan:`); the original plan in the main checkout is left unchanged. A task titled `Manual: ...` is not dispatched: the build sets it `IN_PROGRESS` when it shows it to you and `DONE` when you report it done, and the result goes into Deviations.
3. The `implementer-gate` hook, below.

#### plan-edit-check.sh

`bash plugins/dev-flow/scripts/plan-edit-check.sh <before> <after> <N>` compares the plan snapshot taken before a dispatch with the plan after it. An implementer may only move task N's `Task status:` forward (`NOT_STARTED` to `IN_PROGRESS` to `DONE`), add `- ` entries to task N's `Files:` block (any other line added there is a `foreign-edit`), and append `- Task N: ...` lines to `## Deviations`; anything else is a finding. Output is `key=value` lines: one `error=<code> line=<n>: <text>` per finding, then `errors=`, `result=ok|fail` and a last `summary=`. The codes are `foreign-edit` (the rest of the plan changed), `status-edit` (the status line moved backward, took an unknown value, or was removed; a second status line shows as `foreign-edit`), `files-removed` (a Files entry was removed), `deviation-rewritten` (earlier Deviations lines changed) and `deviation-task` (an added line is not for task N). Exit codes: 0 no findings, 1 findings, 2 usage or input error (`error=usage`, `plan-missing` or `task-missing`). Covered by `tests/plan-edit-check.sh`.

#### plan-scope.sh

`bash plugins/dev-flow/scripts/plan-scope.sh <plan> <base>`, run inside the git work tree, lists changed paths (the diff against `<base>` plus untracked files, ignoring `.claude/plans/`, `.claude/specs/` and `.claude/worktrees/`) that no task's `Files:` block and no `## Deviations` line declares. Output is `plan=`, `base=`, one `drift=<path>` per undeclared path, `declared=`, `changed=`, `drifted=`, `result=ok|drift` and a last `summary=`. Exit codes: 0 no drift, 1 drift, 2 usage or environment error (`usage`, `plan-missing`, `jq-missing`, `not-git`, `bad-base`, `plan-check`). The build passes the output to the `reviewer`, which turns each `drift=` path into a `major` finding tagged `scope-drift`, so the verdict is `CHANGES REQUIRED` while one stands. Those findings go to you, to record the path in a Files block or revert it, not back to the implementer. A changed path containing a space or a character outside `[A-Za-z0-9_.@+/-]` can never be declared (plan-check rejects such `Files:` entries), so the only way to clear its `drift=` line is to revert it. The hook state files (`.claude/.stop-gate-state`, `.claude/.stop-gate-pass`, `.claude/.stop-gate-plan`, `.claude/stop-gate-giveup.log`, `.claude/.devflow-state.json`, `.claude/.approved-writes/`) are excluded from the changed set. Covered by `tests/plan-scope.sh`.

Steps 1 and 2 are instructions to the model, not hooks.

#### Implementer gate

`implementer-gate.sh` is a `PreToolUse` hook on `Agent|Task`. It gates six `subagent_type` values: `dev-flow:implementer`, `dev-flow:backend-implementer`, `dev-flow:frontend-implementer`, `dev-flow:qa-engineer`, `dev-flow:devops-engineer` and `dev-flow:docs-writer`, and the same six bare names (`implementer`, `backend-implementer` and so on) in case Claude Code passes them unprefixed. The five builder strings follow the observed `dev-flow:<agent>` pattern and were not observed live. It finds the active plan from the first line of the dispatch prompt that matches `Plan: <path>.md` (build step 3 writes it: repo-relative in branch mode, the absolute worktree copy in worktree mode; a relative path resolves against `CLAUDE_PROJECT_DIR`). It denies the call (exit 2, message on stderr) when the prompt has no `Plan:` line, the plan is missing or fails plan-check, or the output lacks `approved=yes`. It also denies, as it fails closed for the builders, when `jq` is not on `PATH` and the call mentions `implementer`, `qa-engineer`, `devops-engineer` or `docs-writer` (this also covers `backend-implementer` and `frontend-implementer`), and when `CLAUDE_PROJECT_DIR` cannot be entered. It also denies when plan-check prints a `blocked=` line, since an unresolved BLOCKED entry halts the build until you rewrite it as `- Task N: RESOLVED: <decision>`. The deny message says never to set a task to `DONE` that is not finished and, if a task's verify failed or the plan changed mid-build, to stop and report to you instead of re-dispatching.

What it matches was observed by the user in a live Claude Code session, version 2.1.287 (the version installed when the observation was recorded): `tool_name` `Agent`, `subagent_type` `dev-flow:implementer`, tool input keys `description`, `prompt` and `subagent_type`. The hook allows every other `subagent_type` (fail open), because failing closed would deny `spec-architect`, `reviewer`, `Explore` and every other subagent call. So if a future Claude Code reports a different string for the implementer, the hook does nothing and only build step 0 gates. The hook is absent in [hookless mode](#managed-settings-hooks-disabled-by-your-organization), where step 0 is the only gate. The user ran the refusal checks (Task 22 of the plan-check plan) in sessions started with `claude --plugin-dir ./plugins/dev-flow` and reported, on 2026-10-11, with a demo plan whose header had `Status: WIP`: the hook denied an `implementer` call naming the failing plan, with a `BLOCKED` message containing `error=header-status`; and `/dev-flow:build` step 0 refused in hook mode and in hookless mode (hooks disabled via `disableAllHooks`). That is the user's report; the Claude Code version for these runs was not recorded. They ran against the `build.md` and gate text from before the review fixes, so the stop-and-report on a failed verify, the worktree handling and the re-run before review are not checked live (see Known limits).

### Managed settings: hooks disabled by your organization

If your organization sets `allowManagedHooksOnly: true` (or `disableAllHooks: true`) in Claude Code managed settings, plugin hooks are blocked — none of dev-flow's hooks (pre-write guard, implementer gate, per-edit check, stop gate, compaction snapshot, session-start restore) run. MCP servers, skills, agents and commands are unaffected — only hooks are blocked. See [the hooks docs](https://code.claude.com/docs/en/hooks).

The real fix is for your admin: force-enable dev-flow in managed settings, because hooks belonging to a force-enabled plugin are exempt from `allowManagedHooksOnly`:

```json
{ "enabledPlugins": { "dev-flow@dev-flow-marketplace": [true] } }
```

If the org also sets `strictKnownMarketplaces`, the dev-flow marketplace needs to be listed there too. See [the settings reference](https://code.claude.com/docs/en/settings-reference). (Per the Claude Code docs; not verified in a managed session.)

Otherwise, dev-flow falls back to **hookless mode**. `/dev-flow:onboard` and `/dev-flow:init-hooks` detect the dead guard probe, run `scripts/hooks-policy.sh` — which reads `managed-settings.json`, `managed-settings.d/*.json` and the macOS managed-prefs plist; it is not server-managed policy, so also check `/status` → Setting sources — and continue instead of stopping (this flow has not yet been run end-to-end in a live managed-settings session; if you hit unexpected behaviour, please report it):

| Hook | Hookless substitute | Strength |
|---|---|---|
| pre-write guard | `ask` rules in the shared, committed `.claude/settings.json` for `Edit(AGENTS.md)`, `Edit(CLAUDE.md)`, `Edit(.claude/rules/**)` (+ `deny Edit(/CLAUDE.md)` when it's a pointer), plus a guidance instruction | Claude Code permission prompt on every Write/Edit, for everyone in the repo (people whose hooks run get this on top of the guard); not Bash writes; ignored under `allowManagedPermissionRulesOnly` |
| per-edit check | `.claude/lint-cmd`, always written in hookless mode, run by `implementer`, `verify-done` and the guidance "Quality gates" section | instruction-level |
| stop gate | `.claude/test-cmd`, run by `implementer` and `verify-done`, by the build orchestrator for `reviewer` (which passes in the result), and the guidance section | instruction-level; nothing blocks the end of a plain turn; build step 7 refuses `Status: DONE` while plan-check shows `open=` or `blocked=` |
| implementer gate | `/dev-flow:build` step 0 runs plan-check and refuses | instruction-level |
| compaction snapshot | none — compaction is triggered by the harness, so there is nothing for an instruction to hook into; the plan in `.claude/plans/` remains the record | not available |

Hookless mode is weaker: the model can skip an instruction, and only the admin fix above restores the mechanical gates.

The `ask` rules are committed to the repo on purpose, as a shared backstop for everyone who works there — review that diff before committing it, since contributors whose hooks run will see a permission prompt in addition to the guard.

### Per-repo config files

None are created by installing; they are per repo, and everything works without them (the gates just stay inactive). Three ways to make them: `/dev-flow:init-hooks` (derives them from what the repo documents, then verifies), the `setup-rules` skill (same thing as part of a larger setup), or by hand — they are plain text.

| File | Format | Purpose | Commit it? |
|---|---|---|---|
| `.claude/test-cmd` | shell script body, run as `bash .claude/test-cmd` from the repo root; exit 0 = pass | The stop gate. Runs before Claude may finish any turn that changed files, unless the work tree still matches its last pass (see [Stop gate](#stop-gate)). | Yes — shared team gate |
| `.claude/lint-cmd` | shell script body; receives the **repo-relative path of the edited file as `$1`** | Per-edit check. Replaces the built-in native checks — only needed for containerised or custom toolchains. | Yes |
| `.claude/test-cmd-retries` | a single number, e.g. `3` | How many times the stop gate blocks before giving up loudly. Default 3 when absent; reduced to stay below the harness cap (see [Stop gate](#stop-gate)). | Personal preference |
| `.claude/security-targets.json` | JSON, schema `dev-flow/security-targets/v1` (copy `templates/security-targets.example.json`) | Which non-production targets future load and active-security agents may touch, and the ceilings. No file, no run. See [Security targets config](#security-targets-config). | Yes. If your .gitignore ignores `.claude/`, add `!.claude/security-targets.json` |
| `docs/threats/<slug>.md` | Markdown, written by `/dev-flow:threat-model` | Threat model awaiting human review ("Reviewed by" blank until signed off). | Yes, through a normal PR |

No shebang and no `chmod` needed — both are invoked through `bash`.

By hand:

```bash
# host toolchain
printf 'vendor/bin/phpunit --stop-on-failure && vendor/bin/phpstan analyse --no-progress\n' > .claude/test-cmd

# containerised toolchain (-T because hooks have no TTY)
printf 'docker compose exec -T php vendor/bin/phpunit --stop-on-failure\n' > .claude/test-cmd
cat > .claude/lint-cmd <<'EOF'
set -u
inside="/var/www/html/$1"
case "$1" in
  *.php) docker compose exec -T php php -l "$inside" || exit 1 ;;
esac
EOF

printf '2\n' > .claude/test-cmd-retries     # optional; default is 3
```

Then verify the way `/dev-flow:init-hooks` does — a gate you have not seen fail is not a gate:

```bash
bash .claude/test-cmd; echo "expect 0 -> $?"
bash .claude/lint-cmd src/Some/File.php; echo "expect 0 -> $?"
printf '<?php bad syntax ' > tmp-check.php
bash .claude/lint-cmd tmp-check.php; echo "expect non-zero -> $?"; rm tmp-check.php
```

Keep `test-cmd` fast (ideally under ~60s): unit tests, lint and type checks — not integration or e2e suites. Add `.claude/.stop-gate-state`, `.claude/.stop-gate-pass`, `.claude/.stop-gate-plan`, `.claude/stop-gate-giveup.log`, `.claude/.devflow-state.json`, `.claude/.approved-writes/`, `.claude/plans/` and `.claude/specs/` to `.gitignore`.

### Containerised toolchains

Normal when each project pins its own runtime version in Docker. Nothing here needs language tools on the host:

- **Per-edit checks (`post-edit-check`)**: native tools it cannot find are **skipped, never failed** — a host without `php` does not produce "command not found" blocks on every edit. (This was a real bug before v1.5; it used to block.)
- **To actually run checks in the container**, create `.claude/lint-cmd` in the repo. The hook calls it with the **repo-relative path** of the edited file as `$1`, and it fully replaces the native checks. It owns translating that into the container path — the part the hook cannot guess. Start from `plugins/dev-flow/templates/lint-cmd.docker.example`:

  ```bash
  # .claude/lint-cmd
  set -u
  inside="/var/www/html/$1"
  docker compose exec -T php php -l "$inside" || exit 1
  ```

- **The stop gate** already takes an arbitrary command, so containers work there with no change: put `docker compose exec -T php vendor/bin/phpunit --stop-on-failure` in `.claude/test-cmd` (template: `test-cmd.docker.example`).
- **Always use `-T`.** Hooks have no TTY, so an interactive `docker compose exec` will hang or fail. If the stack may be down, use `docker compose run --rm …`, or skip cleanly as the template does.
- **Java**: per-file compilation isn't useful, so `.java` edits do nothing per-edit by design — put `./mvnw -q -o test -DskipITs` in `.claude/test-cmd` instead.
- `setup-rules` reads how your project documents its commands (`AGENTS.md`, Makefile, compose files) and writes both hook files in containerised form, then runs them once to verify. It is instructed never to guess a service name or container path.

### MCP servers

All four are registered the moment the plugin is installed — none of them need a separate `/plugin` step or a manual `.mcp.json` edit. Whether anything *else* is needed depends on how each one's command is wired:

| Server | Extra setup? |
|---|---|
| `context7` | None. `npx -y @upstash/context7-mcp@4.4.2` fetches and runs the package itself on first use (needs Node). |
| `semble` | None. `uvx --from semble[mcp]==0.7.0 semble` fetches and runs itself on first use (needs `uv`/`uvx`). |
| `chrome-devtools` | None. `npx -y chrome-devtools-mcp@1.11.0 --no-usage-statistics --isolated` fetches and runs itself on first use (needs Node and a local Chrome; the first flag turns off its usage statistics, and `--isolated` gives each run a fresh temporary browser profile, so cookies and logins do not carry over between projects or sessions). Its 32 tool schemas cost about 7.3K tokens in every session where Claude Code does not defer MCP tool schemas. |
| `codegraph` | Yes. Its `.mcp.json` command (`codegraph serve --mcp`) calls the `codegraph` binary directly rather than through a fetcher like `npx`/`uvx`, so it must already be on PATH or the server won't connect. `install.sh` installs it for you (section 3, `npm install -g @colbymchenry/codegraph@1.6.2`, skipped with `--skip-codegraph`); otherwise run that command yourself. Per repo, also run `codegraph init` once — the server connects either way, but has nothing to query until you do. |

`chrome-devtools` was unbundled in 1.25.0 and is bundled again from 1.27.0, because `frontend-implementer`, `qa-engineer` and the `visual-verify` skill drive the browser through it. If you added it yourself with `claude mcp add --scope user chrome-devtools`, remove that copy with `claude mcp remove --scope user chrome-devtools` so it does not load twice.

Verify any of them with `claude mcp list`: expect `plugin:dev-flow:<name>: ... - ✔ Connected`. `✘ Failed to connect` on `codegraph` means the binary isn't on PATH; on the other three it usually means Node or `uv` is missing (see Getting Started > Prerequisites above).

### Clarification check

The `implementer` follows the plan literally, so an ambiguity that survives into the plan becomes wrong code. Before writing anything, `spec-architect` gives each of seven categories a status:

| Category | Covers |
|---|---|
| Scope boundary | what is explicitly out of scope |
| Acceptance | the observable behaviour that changes; how we know it works |
| Data and contracts | schema, API shape, event payloads; old and new coexisting during rollout |
| Failure behaviour | invalid input, downstream timeout, partial failure |
| Compatibility | existing callers, other services, mixed-version deploys |
| Non-functional | load, latency budget, security- or payment-sensitive areas |
| Reuse | the existing pattern or module to follow |

Each one is `answered` (from the request, the code — cited as `path:line` — or you), `assumed` (a stated assumption the plan is built on), or `blocking` (a wrong guess would throw the work away).

- It settles what it can from the code first and never asks you what the repo already answers.
- It asks at most five questions, as one numbered list in one message, each with the default it will use.
- Only a `blocking` question stops the command before any file is written. Other questions are shown at plan review with their defaults: reply `ok build` to accept them, or answer one to have the spec and plan revised.
- A fully specified request gets `Fully specified: no questions.` and nothing else.

The result is the spec's "Assumptions and open questions" table. `/dev-flow:build` refuses a spec with a `blocking` row, passes the table to every `implementer` call, and `reviewer` flags diffs that contradict it or make decisions it does not record.

The check lives in `agents/spec-architect.md`, because settling categories from the code needs the Opus investigation. Relaying questions lives in `commands/spec.md`, because a subagent cannot talk to you mid-run. It is not a separate skill: it has one user, and a skill would auto-fire on unrelated vague requests. Adapted from the deep-interview skill in [oh-my-claudecode](https://github.com/Yeachan-Heo/oh-my-claudecode) (MIT); see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

### Plan review

`plan-reviewer` is a subagent, run on the plan's `Plan review:` model and effort (never below `sonnet high`), or on the session's model when the plan has none, that judges a plan against its spec and the code before any code is written.

- **When it runs.** `/dev-flow:spec` step 4, only after plan-check exits 0. The top-level session dispatches it, never `spec-architect`, so it works where a subagent cannot spawn subagents.
- **The seven checks.**
  - `coverage`: every acceptance criterion and goal in the spec maps to a task whose Test first or Done when exercises it.
  - `executable`: no task leaves a design decision open.
  - `test-first`: the test fails before the change, for the reason the task targets.
  - `ordering`: task order and `Depends on` match the real code dependencies.
  - `symbols`: every referenced symbol and path exists with the name, arity, parameter order and return shape the task assumes.
  - `scope`: no task goes beyond the spec or touches a stated non-goal.
  - `risk`: money, auth, sessions, secrets, migrations and data deletion tasks have a rollback step or a failure-path test.
- **No overlap with plan-check.** It never re-checks plan-check rules, and the duplication audit found no rule to move into plan-check.
- **Reply contract.** `PASS`, or `REVISE` followed by lines of the form `N. [check] path:line — Task N: ... If shipped as written: ... Fix: ...`.
- **The loop.** The architect fixes each finding or writes `Disputed N: <reason>`, plan-check re-runs, and the reviewer looks again. At most 1 revision, so at most 2 reviews; then the summary escalates the findings under `Plan review: unresolved`.
- **Advisory.** The verdict does not stop you replying `ok build`, and `/dev-flow:build` does not gate on it.
- **Code lookup.** codegraph when `.codegraph/` exists, otherwise Grep and Read.
- **Cost.** Always-on: one agent description. On invoke: the longer spec command and one or two plan reviews per planning round.

| Claim | How it is enforced | Holds in hookless mode? |
|---|---|---|
| plan-reviewer cannot write files or run commands | `tools:` allowlist (Read, Grep, Glob, codegraph) | yes, mechanical |
| the review loop and its cap | command instruction in `commands/spec.md` | instruction-level |

### Threat modelling

`/dev-flow:threat-model [scope]` maps a repo's API surface to the OWASP API Security Top 10 and the CWE classes that apply. The data flow:

```
/dev-flow:threat-model <scope>
  → main session (sonnet): date, sha, guidance file, one WebSearch → baseline line
  → threat-modeler (opus; Read/Grep/Glob/codegraph only) → reply text
  → main session writes docs/threats/<slug>.md verbatim → grep redaction check → summary
```

- **Output and review.** The threat model is written to `docs/threats/<slug>.md` (an existing file is overwritten; git keeps history). It has a blank "Reviewed by" header until a human signs off. Commit it through a normal PR. The command never commits, pushes or opens a PR.
- **Network posture.** The agent has no network tools. The command makes one `WebSearch` for the current OWASP API Security Top 10 edition and passes the result in. If the search is unavailable, denied or inconclusive, the baseline is "2023 (current edition not checked)" and the file says so.
- **What it refuses.** No exploit payloads, no secrets, keys, tokens, card numbers or personal data in the output (`[REDACTED]` instead), and no invented findings: evidence is `path:line`, and a finding is `Confidence: verified` only when the path was traced end to end. When the repo has no API surface the agent replies `NO-SURFACE: <reason>` and nothing is written.
- **Not PCI testing.** Every threat model carries the sentence "This threat model is not penetration testing or ASV scanning and does not satisfy PCI DSS testing requirements; treat it as input to whoever owns compliance."

What is mechanical and what is an instruction:

| Claim | How it is enforced | Holds in hookless mode? |
|---|---|---|
| threat-modeler cannot write files | `tools:` allowlist has no Write/Edit/Bash | yes, mechanical |
| threat-modeler has no network | `tools:` has no Bash/WebFetch/WebSearch/context7/semble | yes, mechanical (codegraph is local) |
| the threat model goes only to `docs/threats/<slug>.md` | command instruction (the main session can write anywhere) | instruction-level |
| no exploit payloads, no secrets in output | agent instruction plus the command's report-only grep | instruction-level, with a mechanical grep as a check |

These are an agent and a command, not hooks, so threat modelling works unchanged in hookless mode.

### Evals

Six billed cases live under `plugins/dev-flow/evals/`. Four run `/dev-flow:threat-model src` against a generated fixture repo:

- `threat-bola`: a handler fetches a record by id with no owner check; the model must report a BOLA (API1) finding.
- `threat-no-fp`: the same shape with an owner check; no high-severity BOLA finding may appear.
- `threat-no-surface`: a repo with no network surface; the command must say so.
- `threat-unverified`: authorization is delegated to a gateway the repo does not show; API1 must be marked unverified, name the gateway, and not be reported as verified.

Two dispatch `plan-reviewer` directly on a seeded spec, plan and code; they do not run `/dev-flow:spec`, whose architect would write its own plan:

- `plan-review-arity`: Task 3 calls `displayName(user)` while the function is `displayName(first, last, title)`; the reply must be `REVISE` and cite the signature at line 3.
- `plan-review-pass`: the same fixture with a correct Task 3; the reply must be `PASS` with no findings.

The without-plugin arm can review a plan on its own, so these cases may show a small delta.

**How to run.** The only supported invocation is `bash ci/eval-run.sh <pr|nightly> <out-dir>`. It is billed, so run it only with approval. It wraps `claude plugin eval` with flags that each matter:

- `--scaffold`: the fixtures are not applied without it.
- `--allow-tools Write Bash`: without them the command cannot write `docs/threats/<slug>.md`. `WebSearch` is deliberately not granted, so runs are deterministic and offline and the baseline line falls back to 2023.
- `--trust-plugin` and `--no-publish`: no interactive trust prompt, and nothing is published.
- `--model` and `--judge-model` are pinned (`DEVFLOW_EVAL_MODEL`, `DEVFLOW_JUDGE_MODEL` override them).
- `--max-cost-usd`: the tier ceiling below (`DEVFLOW_MAX_COST_USD` overrides it).

| Tier | Trigger | Runs | Arms | Gate | Ceiling |
|---|---|---|---|---|---|
| `pr` | same-repo PRs touching `plugins/dev-flow/**`, `ci/**` or the workflow | 1 | with only | every run completes without error and every deterministic grader passes; `llm` verdicts are shown, not gated | $5 |
| `nightly` | manual only (Actions > evals > Run workflow), no schedule | 3 | with and without | not partial, no run errors, no case Δ < 0, mean Δ > 0.25 (`DEVFLOW_MIN_MEAN_DELTA`) | $25 |

**Exit codes:** 0 pass, 1 fail, 2 inconclusive (cost ceiling, auth failure or rate limit; never a pass).

**Cost per full run:** measured on GitHub Actions with Claude Code 2.1.285 on 2026-10-10, one run each. The nightly tier cost $3.32 (24 agent runs, plus $0.08 of judge cost reported separately) and took 9m25s. The PR tier cost $0.84–0.91 and took 2–3 minutes. The ceilings ($25 and $5) were far from reached. Treat these as single samples.

**Falsifiability:** a case whose without-plugin arm passes measures nothing. One nightly run (2026-10-10, 3 runs per arm) found none: mean Δ 0.92, with scores with/without of 0.92/0 (`threat-bola`), 0.92/0 (`threat-no-fp`), 1.00/0.17 (`threat-no-surface`) and 1.00/0 (`threat-unverified`). In one of `threat-no-surface`'s three baseline runs `says-so-regex` passed, so a baseline can say "no surface" by luck. The baseline cannot run `/dev-flow:threat-model`, so a large Δ shows the plugin does something, not that its output is good. This is one sample.

**MCP servers in evals:** they do not start (there is no `evals/mocks/`). The fixtures have no `.codegraph/`, so threat-modeler takes its Grep/Glob path (and `plan-reviewer` its Grep and Read path), which is the shipped behaviour on an unindexed repo. The indexed path is not covered by evals.

**1.18.1 note:** earlier eval runs, if any, used no documented invocation. Without `--scaffold` and `--allow-tools Write Bash` they graded an empty workspace in which the command could not write its file.

**CI:** needs `ANTHROPIC_API_KEY` as a repo secret. Fork PRs are skipped. The graders that read the list of created files were removed pending a diagnosis: in the first CI run they failed in all four cases for a reason not yet known. An attempt to upload each run's `trace.jsonl` with the artifact found no file at `/tmp/claude-eval-*/out/`, so the created-file list was not recovered.

**Local runs can fail on Docker symlinks.** Two attempted local runs on one macOS machine (Claude Code 2.1.285) errored before any agent started, at $0 cost, with "the Docker (~/.docker, DOCKER_CONFIG) credential store on this machine holds a symbolic link inside it, so the Bash sandbox cannot reliably exclude it — a Bash-granting evaluation cannot run here". The machine's `~/.docker/cli-plugins/` held symlinks; setting `DOCKER_CONFIG` to an empty directory did not help. Nothing was measured from those attempts. Whether other machines or GitHub-hosted runners are affected is not verified.

### Asset lint

`bash plugins/dev-flow/scripts/asset-lint.sh [--json] [--root <dir>] [--max-bytes <n>] [--warn-bytes <n>] [--similarity <x>]` lints the plugin's own skills, agents, commands and `.claude/rules/*.md` with no model calls, and changes nothing. Each finding prints as `<error|warning>=<code> file=<path>: <message>`, followed by the budget metrics, `errors=`, `warnings=`, `result=ok|fail` and a last `summary=` line. The finding codes:

- `frontmatter`: the frontmatter block is missing, unclosed or has a line that is not `key: value`, or an unquoted value that YAML would misread.
- `field-missing`: a skill or agent lacks `name` or `description`, or a command lacks `description`, or the value is empty or a block scalar.
- `name-mismatch`: a skill `name` differs from its directory name, or an agent `name` from its file stem.
- `agent-tools`: an agent has no inline `tools:` allowlist, so it would inherit every tool.
- `mcp-unknown`: an `mcp__plugin_<plugin>_<server>` grant in `tools:` or `allowed-tools:` names a server that `plugins/dev-flow/.mcp.json` does not declare.
- `ref-command`: a `/dev-flow:<name>` reference names no command or skill.
- `ref-agent`: a `` `<name>` agent `` or `` `<name>` subagent `` reference names no agent file.
- `budget`: description bytes plus rule-file bytes exceed `--max-bytes` (error) or `--warn-bytes` (warning).
- `skill-similar`: two skill descriptions have a token Jaccard similarity above `--similarity` (error).

Defaults are 16000 bytes (error), 14000 bytes (warning) and 0.30 similarity. They were set from a measurement: descriptions plus rules total about 12,400 bytes, and the most similar skill pair (`code-intel` / `investigate`) scores 0.097, so the defaults leave roughly 30% headroom without hiding a finding today. Rule files are counted in full although they load only on matching paths, so the budget is an upper bound.

Exit codes: 0 no errors (warnings allowed), 1 at least one error, 2 usage or environment problem, printed as `error=<reason>` (`usage`, `root-missing`, `jq-missing`, `plugin-json`) then `summary=`. It runs from `.claude/test-cmd` and as the free `asset-lint` job in `.github/workflows/evals.yml`, which needs no secrets and also runs on fork PRs. That workflow's path filter does not include `.claude/rules/**`, so a PR that changes only rule files does not trigger CI; `.claude/test-cmd` still lints them locally. Covered by `tests/asset-lint.sh`.

### Review risk check

`bash plugins/dev-flow/scripts/review-risk.sh <diff-file>` decides whether a diff needs `security-reviewer`. It takes a git unified diff with `a/` and `b/` prefixes (from `git diff`, `gh pr diff` or `glab mr diff --raw`) and matches keywords in changed paths and in added and removed lines. The categories are `dependencies`, `ci-infra`, `secrets-config`, `auth`, `payments`, `crypto`, `uploads`, `entry-point`, `injection`, `outbound` and `unsafe-default`. Output is one `risk=<category> path=<path>` line per match, then `files=`, `risks=`, `result=clear|risky` and `summary=`. Exit 0 is clear, 1 risky, 2 an error (`usage`, `diff-missing`, `not-diff`); `/dev-flow:build` and `pr-review` skip the security review only on exit 0. Covered by `tests/review-risk.sh`.

It is a keyword heuristic, not a security analysis. It misses risky changes that use none of its words (an ownership check expressed as `where owner_id`, for example), does not match documentation files (`.md`, `.mdx`, `.rst`, `.adoc`, so prompt and agent files are never flagged by content or path), and flags harmless ones. Ask for the security review, or run the `security-review` skill, when you know a change is sensitive.

#### Reviewing a PR, MR or local diff

Ask for it ("review PR 12", an MR link, "review my changes") or run `/dev-flow:pr-review <target>`. It needs `gh` or `glab` signed in for a PR or MR. It saves the diff to a temporary file that the agents Read, runs `reviewer` on `sonnet` (say so if you want `opus`), and adds `security-reviewer` when the risk check is not clear or you ask. Nothing is checked out or run, so for a PR the surrounding code the agents Read is your current checkout. Run one review per fresh session to keep context small, for example `claude --model sonnet "/dev-flow:pr-review 12"`. Not yet run in a live session, and the GitLab commands are not tested against a real merge request.

### Security targets config

`.claude/security-targets.json` (schema `dev-flow/security-targets/v1`, template `templates/security-targets.example.json`) lists the non-production targets that future load and active-security agents may touch, and the ceilings. A field is required unless marked optional:

| Field | Rule |
|---|---|
| `schema` | exactly `"dev-flow/security-targets/v1"` |
| `authorized_by` | non-empty string |
| `authorized_on` | string `YYYY-MM-DD` |
| `allow` | non-empty array; each entry has a string `name`, an `env` matching `^[A-Za-z0-9_-]+$`, and a `base_url` matching `^https?://[^/?#@[]+([/?#]|$)` (no credentials, no IPv6 literal); `name`, `base_url` and every deny pattern contain no control characters; optional `credential_env` is an array of environment variable names (`^[A-Z_][A-Z0-9_]*$`). Values are never stored |
| `deny_patterns` | array of strings (shell globs matched against the target host) |
| `limits` | object with `max_vus`, `max_duration_seconds` and `max_rps`, each an integer from 1 to 1000000000 |
| `pci_scope` | boolean |
| `notes` | optional string |

The validator `plugins/dev-flow/scripts/security-targets.sh` decides allow or refuse:

```
bash security-targets.sh <target> [--vus N] [--duration SECONDS] [--rps N]
```

`<target>` is an `allow[].name` or an `http(s)://` URL. The config path is `.claude/security-targets.json` under `CLAUDE_PROJECT_DIR` (or the current directory); `DEV_FLOW_SECURITY_TARGETS` overrides it for tests. Output is `key=value` lines ending in `summary=`. Exit 0 means `decision=allow`; every refusal is `decision=refuse`, `reason=<code>` and exit 1, so any error fails closed. IPv6 literal hosts such as `http://[::1]:8080` are not supported and are refused: `reason=usage` for a URL target, `reason=config-invalid` for a `base_url`. Checks run in this order and the first failure wins:

| # | Check | Reason |
|---|---|---|
| 1 | target given; only `--vus/--duration/--rps`, each followed by a decimal integer from 1 to 18 digits with no leading zero; each flag at most once; a URL target has no `@` or `[` (IPv6 literal) in its authority; the target has no control characters | `reason=usage` |
| 2 | `jq` on PATH | `reason=jq-missing` |
| 3 | config file exists, and `CLAUDE_PROJECT_DIR`, if set and non-empty, is enterable (no fallback to the current directory) | `reason=config-missing` |
| 4 | config is valid JSON | `reason=config-malformed` |
| 5 | config matches the schema above | `reason=config-invalid` |
| 6 | `pci_scope` is false | `reason=pci-scope` |
| 7 | a name is looked up in `allow[]`; a URL is used as given | `reason=not-allowlisted` |
| 8 | no `deny_patterns` glob matches the host; checked before the allowlist, so deny always wins | `reason=deny-pattern` |
| 9 | not production: the entry's `env` is not `prod`, `production` or `live`, and no dot-separated host label is | `reason=production` |
| 10 | the URL equals `base_url`, or starts with it followed by `/`, `?` or `#` | `reason=not-allowlisted` |
| 11 | each requested `--vus/--duration/--rps` is within `max_vus/max_duration_seconds/max_rps` | `reason=limit-exceeded` |

The allowlist is a prefix match with a boundary, so `http://localhost:80801` does not match `http://localhost:8080`, and `https://api.dev.internal.evil.com` does not match `https://api.dev.internal`. The script refuses rather than caps: lowering a request to fit is the calling agent's job.

Nothing in this release calls the validator yet: it is the gate the planned security-test-author and load-tester agents will be required to call. The script is mechanical; whether an agent calls it is an instruction unless a later release adds a hook, and a hook would itself be absent in hookless mode. The refusal rules are covered by `tests/security-targets.sh`, which `.claude/test-cmd` runs.

### Model routing

| Stage | Model |
|---|---|
| `/dev-flow:spec` and `spec-architect` | Opus |
| `plan-reviewer` | the plan's `Plan review: <model> <effort>`, never below `sonnet high`; the session's model when the plan has none |
| `/dev-flow:build` orchestration | Sonnet |
| `implementer` | each task's `Model:` and `Effort:`; the session's model when the plan has none |
| tag-routed builders | each task's `Model:` and `Effort:`; their frontmatter model (`docs-writer` Haiku, the others Sonnet) when the task has none |
| `security-reviewer` | Opus (frontmatter); not routed by the plan; skipped for a diff the [risk check](#review-risk-check) clears |
| `requirements-analyst`, `bug-triager` | Opus and Sonnet (frontmatter); not part of the build |
| `reviewer` | the plan's `Review: <model> <effort>`; the session's model when the plan has none |
| `/dev-flow:threat-model` and `threat-modeler` | Sonnet orchestrates; Opus models |

Agent-level `model:` pins each stage even if the session started on another model. To change it, edit the `model:` line in `agents/*.md` and `commands/*.md` (`opus`, `sonnet`, `haiku`, a full model ID, or `inherit`).

#### Per-job routing

`spec-architect` writes `Plan review:` and `Review:` header lines and `Model:` (`haiku`, `sonnet` or `opus`) and `Effort:` (`low`, `medium`, `high`, `xhigh` or `max`) on every task not titled `Manual:`, using the rubric in `plugins/dev-flow/agents/spec-architect.md`. The spec's Model routing table gives the reason for each choice. The `/dev-flow:spec` summary lists them, and you change them by editing those plan lines before `ok build`.

`Plan review:` is limited to `sonnet` or `opus` at `high`, `xhigh` or `max`, because the plan reviewer is the independent check on the architect's own plan. `/dev-flow:spec` reads it before the first review and keeps it for the whole round.

The commands pass the values as the Agent tool's per-invocation `model` and `effort`. A missing line passes nothing. `implementer`, `plan-reviewer` and `reviewer` have `model: inherit` and no `effort:`, so an unrouted job runs on the session's current model and effort. Under `/dev-flow:build` that may be the Sonnet that the command's own `model:` frontmatter makes current (not verified). Plans written before 1.24.0 therefore no longer pin Sonnet and Opus.

Per the Claude Code subagent and model-configuration docs (read 2026-10-17):

- the per-invocation `model` overrides frontmatter, but `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` ignores it;
- how `CLAUDE_CODE_SUBAGENT_MODEL` interacts with `inherit` is not documented;
- `CLAUDE_CODE_EFFORT_LEVEL` overrides `effort`;
- the `effort` parameter needs Claude Code 2.1.292 or later, and without it the commands omit effort and say so;
- a level a model does not support falls back to the highest supported level at or below it;
- aliases resolve per provider and against an organization's `availableModels` allowlist.

Not verified live in this repo. The build reports what it passed, not what ran.

#### `ok build` vs `/dev-flow:build`

`/dev-flow:spec` ends by asking you to either reply **`ok build`** or run `/dev-flow:build <slug>` yourself. They are not equivalent:

| | Reply `ok build` | Run `/dev-flow:build <slug>` |
|---|---|---|
| Orchestration (reading the plan, dispatching tasks, running the loop) | Stays on whichever model is running the session — Opus, since that's what `/dev-flow:spec` pinned | Switches to Sonnet, per that command's own `model:` frontmatter |
| Actual coding (`implementer` or the task's tag-routed builder) | each task's `Model:` and `Effort:`; else the session's for `implementer` (Opus here), or the builder's frontmatter model | each task's `Model:` and `Effort:`; else the session's for `implementer` (probably Sonnet here), or the builder's frontmatter model |
| Security review (`security-reviewer` subagent), risky diffs only | Opus, its own pin | same |
| Final review (`reviewer` subagent) | the plan's `Review:`, else the session's | same |

So `ok build` saves you retyping the slug and slash command, at the cost of the orchestration chatter running on the pricier model. Routed tasks run on their own model either way, since the orchestrator passes it on every dispatch; an unrouted `implementer` task follows the session's model, an unrouted builder task its frontmatter model, and `security-reviewer` is Opus either way. `/dev-flow:spec` says this out loud before proceeding. This depends on Claude Code actually pinning a command's model on explicit invocation, as its frontmatter documents — I haven't verified that live in this sandbox (same caveat as the model-routing section below).

Also: `spec-architect`, `plan-reviewer`, `implementer`, the tag-routed builders, `security-reviewer` and `reviewer` are subagents. A subagent can spawn further subagents only when its `tools:` list includes `Agent` (checked live on Claude Code 2.1.285), and none of these lists it, so they do not. `/dev-flow:spec` dispatches `plan-reviewer` itself rather than through `spec-architect`. The orchestrator is always the top-level session, never a subagent, so the `ok build` path (running build.md's procedure inline in the same conversation) and the `/dev-flow:build` path both work the same way here.

### Updating

```bash
claude plugin marketplace update dev-flow-marketplace
claude plugin update dev-flow@dev-flow-marketplace
/reload-plugins        # or start a new session
```

Third-party marketplaces — a local directory or a non-Anthropic GitHub repo — don't auto-update by default, so run these yourself. A pinned install (`DEV_FLOW_VERSION` at install time) stays on its tag either way. To change version or source, run `uninstall.sh`, then reinstall — see "Switching version / downgrading" above.

**Upgrading to 1.26.0.** Plans record each task's state on a `Task status:` line (`NOT_STARTED`, `IN_PROGRESS` or `DONE`) instead of the `- [ ] Done` checkbox, and plan-check now rejects the checkbox with a `task-status` error that names the fix. In each plan in `.claude/plans/` you still want to build, replace `- [ ] Done` with `Task status: NOT_STARTED` and `- [x] Done` with `Task status: DONE`. Convert a plan whose header is `Status: IN_PROGRESS` right away: until then the stop gate lists every task in it as open. Finished plans can be left as they are or converted the same way.

### Troubleshooting

**`install.sh` freezes / hangs with no output.** Fixed in v1.5.1 — upgrade. The cause: `claude plugin install` requires `-y` when stdout is not a TTY (which is always true inside a script), and v1.5 and earlier also sent output to `/dev/null`, so the confirmation prompt was invisible while the command waited for a keystroke. It looked frozen but was asking a question you couldn't see. The installer now passes `-y`, runs every command with `</dev/null` so nothing can block on a hidden prompt, sets `GIT_TERMINAL_PROMPT=0` so a private-repo clone errors instead of waiting for credentials, and wraps each step in `timeout` so a stall becomes a visible `TIMED OUT` warning. If you are stuck on an older copy, run the commands by hand: `claude plugin marketplace add <path>` then `claude plugin install -y dev-flow@dev-flow-marketplace`.

**`Failed to add marketplace … its network source differs`.** The marketplace is already registered from a different source — a clone path, or a different pinned version. Run `uninstall.sh`, then reinstall with the version/source you want.

**`setup-rules` changed AGENTS.md / CLAUDE.md without asking me.** Fixed in v1.8 — upgrade. Before that, `pre-write-guard` only matched the `Write` tool, so a targeted `Edit`/`MultiEdit` on an existing guidance file bypassed the gate entirely and the "show a diff and ask" step was only an instruction the model could skip. The hook now matches `Write|Edit|MultiEdit|Bash`. If a change still lands unannounced, check:
```
jq '.hooks.PreToolUse' ~/.claude/plugins/cache/*/dev-flow/*/hooks/hooks.json
claude plugin list | grep -A3 dev-flow
```
`/dev-flow:init-hooks` now proves the guard end to end, so run that first.

**The pre-write guard never fires / an edit to AGENTS.md went through.** You are almost certainly running a stale cached copy of the plugin. Before v1.8 the `PreToolUse` matcher was `Write` alone, so every `Edit` bypassed it entirely, and the guard did not cover `AGENTS.md` at all — only `CLAUDE.md` and `.claude/rules/*.md`. A plugin installed once stays frozen: a marketplace added from a local directory or a non-Anthropic GitHub repo has auto-update **off** by default, and even after an update the running session keeps the old plugin path until `/reload-plugins`. Check with `claude plugin list` and the cache path above, then fix it:
```
claude plugin marketplace update dev-flow-marketplace
claude plugin update dev-flow@dev-flow-marketplace
/reload-plugins        # or start a new session
```
From v1.10.0 the block message's second line names the version that fired, so a stale copy is self-reporting. If `/status` shows `Enterprise managed settings` and updating doesn't help, the cause is policy, not a stale copy — see [Managed settings: hooks disabled by your organization](#managed-settings-hooks-disabled-by-your-organization).

**A step reports TIMED OUT.** Run that one command on its own to see what it wants — usually network (`npm install -g`, a GitHub clone) or credentials for a private marketplace repo. `--skip-codegraph` lets you get the rest installed meanwhile.

**Installed but nothing appears.** Restart Claude Code, then `claude plugin list` and `claude plugin details dev-flow`. The inventory should read: Skills 18 (11 skills + the 7 commands), Agents 13, Hooks 5 (PreToolUse, PostToolUse, Stop, PreCompact, SessionStart), MCP servers 4.

**Context cost.** `claude plugin details dev-flow` reported **~2,257 always-on tokens** per session for 1.19.0 (Claude Code 2.1.287, 2026-10-12), with each skill's body loaded only when it fires. 1.20.0 reports **~2,331** (+74, the `plan-reviewer` description). 1.25.0 shortens the skill and agent descriptions from 6,411 to 5,126 bytes (asset-lint `desc_bytes`; 5,322 after 1.25.1 restored some trigger phrases) and no longer bundles `chrome-devtools` (see MCP servers). 1.27.0 bundles `chrome-devtools` again (about 7.3K tokens of tool schemas where they are not deferred) and adds eight agent descriptions and the `visual-verify` skill description. Worth checking yourself if you stack several plugins.

**CodeGraph tools return nothing.** The repo has no index — run `/dev-flow:init-codegraph` (or `codegraph init`). If a duplicate `codegraph` server appears alongside `plugin:dev-flow:codegraph` from a previous global install, remove it: `claude mcp remove codegraph`.

### Known limits

- Builders (`backend-implementer`, `frontend-implementer`, `qa-engineer`, `devops-engineer`, `docs-writer`): they share the implementer's tool list on purpose (Read, Grep, Glob, Edit, Write, MultiEdit, Bash, TodoWrite, the codegraph and context7 tools; `qa-engineer` and `frontend-implementer` also the chrome-devtools tools), because the copied implementer contract requires them to run the task's verify command and `.claude/test-cmd`, which needs Bash; `tests/agents.sh` pins the list. Their bans on deploying, pushing, applying infrastructure and merging are written into the agents' prompts and enforced by the build never merging or pushing, not by tool restrictions. `bug-triager` has Bash so it can reproduce a bug: it has no file-edit tools, with Bash for reproduction only, so it is not strictly read-only. The five new gate names (`dev-flow:backend-implementer` and the others) follow the observed `dev-flow:implementer` pattern but have not been seen live.
- Per-job routing (`Model:`, `Effort:`, `Plan review:`, `Review:`) is an instruction to the orchestrator, not a hook: the implementer gate does not check the model. That the Agent tool's `model` and `effort` parameters and `model: inherit` take effect as documented is not verified live here.
- Implementer plan-writing (`Task status:` moves, Files and Deviations lines, BLOCKED entries), resume at the first `open=` task, scope-drift review and the stop-gate plan check are covered by offline tests of the scripts but are not verified inside a live Claude Code session.
- plan-reviewer findings are model judgement and advisory (`/dev-flow:build` does not gate on them); the review loop and its 1-revision cap are command instructions; the loop inside `/dev-flow:spec` has not been run live; the agent is checked only by the two synthetic eval cases and by the offline test of its frontmatter and wiring.
- Install, component registration (`claude plugin details`) and the uninstall sequence below are now verified by actually running them. What is still **not** verified is the workflow itself in a live session: `/dev-flow:spec` → `/dev-flow:build`, the hooks firing inside a real turn (the implementer gate has one user-reported live denial, see Known limits and the Implementer gate section; the other hooks have none), and whether a command's `model:` frontmatter pins the model as documented. Trial it on a small task before rolling out.
- The approval marker for the pre-write guard is created by the model with `Bash`, and nothing stops it writing one without asking; the user's yes is an instruction to the model, not a mechanical check.
- `.claude/test-cmd` and `.claude/lint-cmd` run as shell commands from the repo, without a permission prompt, at turn end and after each edit. Only use dev-flow in repos you trust, and review changes to those two files like code.
- `.claude/security-targets.json` is not covered by the pre-write guard, so a PR can widen the allowlist. The production check is a heuristic on `env` and exact host labels (`prod`, `production`, `live`), not a classifier: `api-prod.example.com` passes it. Put the file under CODEOWNERS and keep the allowlist itself authoritative.
- `install.sh` fetched with `curl | bash` from `main` trusts whoever can push to `main`; there is no checksum. Prefer `DEV_FLOW_VERSION=x.y.z`, and enable branch and tag protection on the repo, since tags are mutable otherwise.
- CodeGraph and Semble build indexes on first use and can be slow on large repos.
- The stop gate does nothing without a per-repo `.claude/test-cmd`; the retry/give-up mechanism and its interaction with Claude Code's stop-hook block cap are tested standalone (not yet inside a live Claude Code stop-hook cycle).
- With a containerised toolchain and no `.claude/lint-cmd`, per-edit checks skip silently — which means the stop gate (`.claude/test-cmd`) is your only automated check, so it is worth setting up properly there.
- Whether Claude Code loads `AGENTS.md` natively is version-dependent and unverified here; that is why `setup-rules` adds a `CLAUDE.md` symlink or import pointer rather than assuming.
- The `ALLOW-CLAUDE-MD-EDIT` override is a guardrail, not a security boundary: the hook cannot tell who created the file, it only checks that it exists. The skill is instructed not to create it.
- `Write`/`Edit` are gated mechanically; the `Bash` bypass is now closed for the common shapes (heredoc, `>`/`>>`, `tee`, `sed -i`/`perl -i`, `cp`, `mv`, `install`, `rm`/`unlink`/`shred`, `dd`, `truncate`, `git restore`/`git checkout -- `, fd redirects such as `3>`, and `python -c`/`node -e`/`ruby -e`/`perl -e` one-liners). This is command-text matching, a guardrail, not a boundary — obfuscated command text (a variable, a script file, base64), a `cd` into the rules directory followed by a bare filename, and a directory-target `cp`/`mv` (e.g. `cp x.md .claude/rules/` without naming the destination file, so the guard never sees a `.md` filename to match) all still get through. The guard overall remains a guardrail against model error, not a security boundary.
- The compaction snapshot is verified by running its scripts directly, not yet inside a live compaction; see [Compaction snapshot](#compaction-snapshot) for what it does not capture.
- Rule templates are starting points: `init-rules` verifies them against the repo, but review the result.
- No persistent memory and no usage dashboard.
- `security-review` and `db-migration` give structured checks, not compliance certification or a substitute for DBA and security sign-off.
- `ok build` is pattern-matched by the model reading `spec.md`'s own instructions, not by the Claude Code harness — it (and near-equivalents like "build it") gets recognised because the command tells the model to look for an approval reply, not because of any special runtime feature.
- The clarification check (seven categories, the five-question cap, waiting only on `blocking`, and no questions for a fully specified request) is prompt instructions, not enforced by the harness, and was only spot-checked in two headless runs on a fixture repo during 1.16.0 development.
- Hookless mode (see [Managed settings: hooks disabled by your organization](#managed-settings-hooks-disabled-by-your-organization)) is instruction-level, not mechanical: it relies on the model following `.claude/lint-cmd`/`.claude/test-cmd` and the guidance file rather than a hook blocking the action.
- threat-modeler findings are model judgement, checked only by the synthetic eval cases in `plugins/dev-flow/evals/threat-*`, and are not a security sign-off.
- "Only writes `docs/threats/<slug>.md`" is a command instruction (the agent itself cannot write), and the redaction grep is a pattern check, not a guarantee.
- The threat-modeler evals are billed and were run once on 2026-10-10 (nightly tier, passed); see [Evals](#evals).
- Agent `tools:` lists are allowlists, and an entry that does not resolve is dropped without a warning; only a list where nothing resolves stops the agent launching. In Claude Code 2.1.285 the `implementer`'s `Grep`, `Glob`, `MultiEdit` and `TodoWrite` entries do not resolve (with Bash present, search goes through Bash), so it works with the rest. They stay listed for versions where they exist.
- 1.17.1 fixed two tool grants: `reviewer` no longer has Bash (it could run `git checkout -- .` or `git reset --hard` on the diff it was reviewing), and `implementer` gained an allowlist (it previously inherited every tool, including web search, subagents and the browser MCP).
- Worktree mode (`commands/build.md` step 2 and the `git-workflow` skill) is instruction-level and not yet run in a live session, and neither is asking both questions in one `AskUserQuestion` call. Starting from the default branch is only offered on a clean tree, and the skill only offers a worktree on a clean tree, since switching base could mix or lose uncommitted changes and a worktree would leave them behind. The default branch is detected from local refs only (`origin/HEAD`, then `main`, `master`, `develop`), without fetching, so pull it first if it may be stale. After `EnterWorktree`, Claude Code keeps `${CLAUDE_PROJECT_DIR}` on the main checkout, and every dev-flow hook `cd`s there: the stop gate, per-edit checks, compaction snapshot and the guard's approval markers act on the main checkout, not the worktree. The explicit `.claude/test-cmd` and `.claude/lint-cmd` runs in the build and before each commit still cover the worktree. Approving a guarded guidance-file edit from inside a worktree may not work; it fails closed (the guard keeps blocking). The worktree is never removed automatically: run `git worktree remove .claude/worktrees/<slug>` after merging. The build, the `git-workflow` skill and `worktree.sh` ignore `.claude/plans/`, `.claude/specs/` and `.claude/worktrees/` when deciding whether the tree is clean, and a failed copy of the plan or spec into a worktree stops with `error=copy-failed`. The worktree and branch then already exist and the script removes nothing; clean up with `git worktree remove --force <path>` then `git branch -D <branch>`, and retry.
- The implementer gate matches six exact `subagent_type` strings and their bare names (see Implementer gate), of which only `dev-flow:implementer` was observed live, and allows every other value (fail open); build step 0 and the spec loop are instructions the model can skip, not hooks. The user reported on 2026-10-11 one live observation per mode (hook denial with `error=header-status`, step 0 refusal in hook mode, step 0 refusal in hookless mode) with a `Status: WIP` demo plan; the Claude Code version was not recorded. Those ran on `build.md` and gate text from before the review fixes, so the stop-and-report on a failed verify, worktree handling, the re-run before review, the spec loop of up to 3 attempts, Task status and Deviations recording, and a full end-to-end build under the current text are not run live. One observation per mode is not a regression suite. What was not run is not verified. See [Implementer gate](#implementer-gate).

## Changelog

Releases are git tags named `dev-flow--v<version>`: https://github.com/dgiotas/dev-flow/tags. Per-change detail is in the commit history.

## Contributing

| Task | Command |
|---|---|
| Try the plugin locally without installing | `claude --plugin-dir ./plugins/dev-flow` |
| Validate the repo (JSON, shell syntax, YAML frontmatter, `tests/*.sh`) | `bash .claude/test-cmd` |
| Check one file after an edit | `bash .claude/lint-cmd <repo-relative-path>` |
| Lint plugin assets (frontmatter, tools, MCP names, references, size, similarity) | `bash plugins/dev-flow/scripts/asset-lint.sh` |
| Run the eval suite (billed; approval first) | `bash ci/eval-run.sh <pr\|nightly> <out-dir>` |
| Release a change | bump `version` in `plugins/dev-flow/.claude-plugin/plugin.json`, merge to `main`, then `claude plugin tag plugins/dev-flow --push` (creates and pushes the `dev-flow--v<version>` tag, validating the manifest) |

Issues and PRs: https://github.com/dgiotas/dev-flow/issues.
