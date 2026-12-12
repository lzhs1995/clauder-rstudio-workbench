<div align="center">

<img src="docs/assets/workbench-logo.svg" alt="ClaudeR RStudio Workbench — connect, describe, decompose, verify" width="720">

# clauder-rstudio-workbench

**Skills, an installer and a checking harness that let AI agents drive a named RStudio session through ClaudeR and MCP, with async jobs, parallel workers and verified outputs.**

[![comparegroups-guide](https://github.com/lzhs1995/clauder-rstudio-workbench/actions/workflows/comparegroups-guide.yml/badge.svg?branch=main)](https://github.com/lzhs1995/clauder-rstudio-workbench/actions/workflows/comparegroups-guide.yml)
[![Release v0.6.7](https://img.shields.io/badge/release-v0.6.7-255979)](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.7)
[![License MIT](https://img.shields.io/badge/license-MIT-39744b)](LICENSE)
![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-356484)

English · [繁體中文](README.zh-TW.md)

[Watch the demo](#demo) · [Features](#features) · [Architecture](#architecture) · [Related projects](#related-projects) · [Quick Start](#quick-start) · [Validation](#validation) · [What Is Not Included](#what-is-not-included) · [Changelog](#changelog) · [Citation](#citation) · [Star History](#star-history)

</div>

Portable skill **collection**, executable harness, and installer for using a patched ClaudeR build as an RStudio workbench through MCP.

The **0.7.0 candidate** targets the maintained ClaudeR `0.16.6.9001` / MCP
bridge `0.16.6.post1` pair, based on upstream development commit `3b56327` with local
session-discovery, async progress, ownership and compatibility protections.
The exact source commit and critical hashes are recorded in
[runtime-compatibility.json](runtime-compatibility.json). A version declaration
is not proof that a current client has loaded that pair.

Earlier candidate installation receipts on macOS and Windows verified both launchers and listed 42 MCP tools, including `wake_on_message` and `get_async_result(wait_s=0)`. Those receipts retain their recorded source identities; they do not qualify this merged candidate or prove that existing clients loaded it. Scientific qualification uses the version recorded with each run.

Start with the **[0.7.0 upgrade guide](docs/UPGRADE_0.7.0.md)** or
**[繁體中文升級指南](docs/UPGRADE_0.7.0.zh-TW.md)**. The candidate adds an isolated
`paired_release` stage/verify/select/rollback path; selection changes only a
record, and client configuration must be switched explicitly afterwards.
Full macOS/Windows candidate qualification and release publication remain
**PENDING** until their actual receipts are recorded. Earlier release tests
below remain historical evidence. No unverified tag is required by this guide.

**Platform status:** Windows, macOS, and Linux are supported targets, and
CI covers all three. [Validation](#validation) keeps historical records
(through v0.6.0) of real RStudio workflows on macOS and installation checks
on Windows; Linux has CI coverage only. `install.sh` is used on macOS/Linux and `install.ps1` on Windows;
both configure a persistent platform-native `clauder-mcp` entry and share the
same fan-out, progress, resource, and completion gates. OS-specific behaviour
is limited to paths, executable names, shells, and cache locations; the
connection and evidence contracts are shared.

The maintained Chinese architecture and operations manual is
[ClaudeR 架构说明与 clauder-rstudio-workbench 使用指南](docs/ClaudeR_架构说明与clauder-rstudio-workbench使用指南.md).
It supersedes the Windows-first development diary while preserving a
[sanitized origin summary](docs/history/2026-05-windows-origin.md).

## Demo

[![Demo thumbnail. Click to watch the 33-second overview on YouTube](docs/assets/demo/thumbnail.png)](https://youtu.be/KRqlsSRlL88)

| Video | Length | Content |
|---|---|---|
| [Short overview](https://youtu.be/KRqlsSRlL88) | 33 s | Codex connects to a named RStudio session, audits the data, builds a table asynchronously and passes independent validation. |
| [Full walkthrough: connect, audit, tables and validation](https://youtu.be/1LlXHFMx1-Q) | about 3 min | The same run step by step: session discovery, input hash and audit, the table specification, the background job, the three-line Table 1 rendered from the generated DOCX, and the six validation checks. |

Both videos are silent, with burned-in Traditional Chinese and English subtitles.
Subtitle files: overview [繁中](docs/assets/demo/hero.zh-TW.srt) · [English](docs/assets/demo/hero.en.srt);
walkthrough [繁中](docs/assets/demo/walkthrough.zh-TW.srt) · [English](docs/assets/demo/walkthrough.en.srt).

The demo uses 1,200 fixed-seed synthetic records, an isolated RStudio demo session and real
Codex MCP calls; the table comes from the `comparegroups-guide` skill. The footage is edited
for pacing and intercut with explanation cards; it is not an uninterrupted recording.

## Features

<p align="center"><img src="docs/assets/features-overview.png" width="100%" alt="Figure 1: the RStudio window clauder-demo at 0:55 of the recording; numbered marks show the window title, the audit printed in the Console, the async job 2f95f434, the Environment pane with the agent's objects and the six validation checks; next to it the generated three-line Table_1.docx; below, the Console prompt free at 0:15 while the job runs"></p>
<p align="center">Figure 1. Features overview (frames from the 2026-11-15 recording, synthetic data)</p>

The numbers match Figure 1. Panels a and c are unedited frames 1561 (0:55) and
427 (0:15) of the raw recording that both [demo videos](#demo) were cut from.
Panel b is the run's own `Table_1.docx`, rendered with LibreOffice for the
figure. The recording used ClaudeR `0.14.1.9002` and `comparegroups-guide`
0.6.1; the 0.7.0 candidate pins ClaudeR `0.16.6.9001`.

1. **A named session.** The agent lists the ClaudeR sessions and connects to
   one by name. In the demo, Codex worked in the RStudio project
   `clauder-demo` through the ClaudeR session `demo` on port 8789.
2. **Work in the person's Console.** Code the agent sends is echoed in the
   visible Console under a `### LLM [agent-…] ###` header, with its output.
   The audit printed R 4.6.1, 1,200 rows and people, groups of 704 and 496,
   24 and 36 missing values and 0 duplicate IDs.
3. **Async jobs.** `execute_r_async` runs long code in a background R process
   and `get_async_result` returns its progress and result. Job `2f95f434` ran
   `cg_run()` from 0:10 to 0:20 while the Console prompt stayed free
   (panel c). The fan-out harness runs several such jobs at once; see
   [Running the CMAverse fan-out workflow](#running-the-cmaverse-fan-out-workflow).
4. **One shared Environment.** Objects the agent creates live in the person's
   session. The Environment pane shows `demo_data` (1,200 obs. of 8
   variables), the input hash `demo_hash_before` and the required package
   versions.
5. **Independent validation.** In a separate call, `cg_validate_outputs()`
   reopens the outputs and reports `VALIDATION: PASS` with six checks: the
   DOCX reopens, the table is a true three-line table, numbers and display
   text match, the manifest hashes match and the input is unchanged. See
   [Running a compareGroups descriptive table](#running-a-comparegroups-descriptive-table).
6. **Table 1 with its records.** The job writes `Table_1.docx`, numeric and
   display CSV files, an RDS of the R objects, metadata, `manifest.csv`,
   `validation.csv` and `SHA256SUMS.txt`, which lists the other 7 files.

The checking harness and the install pinning are not visible in the
recording; Figure 2 shows where they sit.

## Architecture

<p align="center"><img src="docs/assets/architecture.png" width="100%" alt="Figure 2: the agent calls MCP tools on the clauder-mcp bridge over stdio; the bridge reads the session's discovery file and POSTs to the ClaudeR addin HTTP server on 127.0.0.1; the addin runs sync code in the Console and async code in a callr background R process; skill scripts write and reread the output folder; the checking harness probes each layer; runtime-compatibility.json pins the ClaudeR commit"></p>
<p align="center">Figure 2. Architecture and technical routes (0.7.0 candidate with ClaudeR commit 270efe5)</p>

Each box in Figure 2 is a real file, function or process of this repository
at 0.7.0 or of the pinned ClaudeR commit `270efe5`. Colours follow the
legend; solid arrows are requests and dashed arrows are results or reads.

- **Install (1, 3).** `install.sh` and `install.ps1` copy every
  `skills/<name>/` into `<CODEX_HOME>/skills` and install ClaudeR from a
  checkout of lzhs1995/ClaudeR. [runtime-compatibility.json](runtime-compatibility.json)
  pins ClaudeR commit `270efe5f600ce2b8366f22dc18a834bb2ab888b7`, R package
  `0.16.6.9001`, bridge `0.16.6.post1` and the SHA-256 of five critical
  files. If the checkout does not match, the installer stops with
  `ClaudeR source does not match the published pair; runtime was not changed`.
- **Session start (6 → 5).** When the ClaudeR addin starts its HTTP server
  (`start_http_server()` in `R/ui.R`), it writes
  `~/.claude_r_sessions/<name>.json` with the session name, port, R process
  id and token, file mode `0600`. A name that another live R process owns is
  refused.
- **Agent request (agent → 4 → 6).** The agent calls MCP tools on the
  `clauder-mcp` bridge over stdio. The bridge reads the discovery file of the
  connected session and POSTs to `http://127.0.0.1:<port>` with
  `X-Clauder-Token`. The addin refuses any request with an `Origin` header
  (HTTP 403) and checks the token when **Require token** is on.
- **Sync and async (6 → 7, 6 → 8).** A body with `code` runs in the session
  through `execute_code_in_session()` and is echoed in the Console. A body
  with `async` and `job_id` calls `start_background_job()`, which runs the
  code with `callr::r_bg()`; `check_job` returns progress and the result.
- **Outputs (8 → 9 → 7).** The skill scripts write the output folder of a
  run; `cg_validate_outputs()` reads it back and compares numbers and hashes.
- **Checking harness (2).** `python -m clauder_workbench` (installed as
  `clauder-workbench`) checks each layer on its own.
  `connection-diagnose --probe-http` POSTs a probe to the session port.
  `preflight` starts its own stdio client of the bridge and calls
  `list_sessions`, `connect_session`, `execute_r`, `execute_r_async` and
  `get_async_result(wait_s=0)`. `resource-gate`, `fanout-run`, `merge-gate`
  and `completion-check` decide whether parallel work may start and whether
  it is finished. `ensure-ready` never restarts RStudio.

Every other RStudio session has its own discovery file and port. The bridge
and the addin talk over loopback only. The editable SVG sources of Figures 2
and 3 are in `docs/assets/`.

## Related projects

This workbench installs a maintained build of ClaudeR from
[lzhs1995/ClaudeR](https://github.com/lzhs1995/ClaudeR), a GitHub fork of
[IMNMV/ClaudeR](https://github.com/IMNMV/ClaudeR) by the same author as this
repository. The workbench itself is not a GitHub fork and ships no ClaudeR
source; it pins one ClaudeR commit and checks it.

<p align="center"><img src="docs/assets/related-projects.png" width="100%" alt="Figure 3: lzhs1995/ClaudeR is installed and pinned by this project and is a GitHub fork of IMNMV/ClaudeR; isubirana/compareGroups is the R dependency of comparegroups-guide; posit-dev/mcptools and finite-sample/rmcp solve the same problem with other designs"></p>
<p align="center">Figure 3. Relationships with ClaudeR, compareGroups and similar projects (checked 2026-12-08)</p>

| Project | Relationship |
| --- | --- |
| [lzhs1995/ClaudeR](https://github.com/lzhs1995/ClaudeR) | The provider this project installs. Same author; GitHub fork of IMNMV/ClaudeR. The 0.7.0 candidate pins commit `270efe5` (R `0.16.6.9001`, `clauder-mcp` `0.16.6.post1`) |
| [IMNMV/ClaudeR](https://github.com/IMNMV/ClaudeR) | Code origin of the provider fork, MIT. The fork's discovery publication and fail-closed session binding fix was merged upstream as [PR #30](https://github.com/IMNMV/ClaudeR/pull/30) on 2026-09-07. Credited in [NOTICE](NOTICE) |
| [isubirana/compareGroups](https://github.com/isubirana/compareGroups) | R dependency of `comparegroups-guide`, which requires compareGroups 4.10.2 or later and calls `compareGroups()`, `createTable()` and `getResults()`. It is a CRAN package: `check_dependencies.R` reports it if missing and prints the `install.packages()` command. Not bundled |
| [posit-dev/mcptools](https://github.com/posit-dev/mcptools) | Similar project: an R package that serves R sessions to MCP clients. No code used |
| [finite-sample/rmcp](https://github.com/finite-sample/rmcp) | Similar project: a Python MCP server with statistics tools. No code used |

### What they share

- ClaudeR, mcptools and rmcp are MCP servers that let AI agents such as
  Claude Code or Codex run R code and read the results.
- ClaudeR and mcptools run the code in an R session the person already has
  open, so the agent sees the same data and objects as the person.
- All three are MIT-licensed and have commits in the last month.

### Where they differ

| | This project (with lzhs1995/ClaudeR) | IMNMV/ClaudeR | posit-dev/mcptools | finite-sample/rmcp |
| --- | --- | --- | --- | --- |
| License | MIT | MIT (`LICENSE.md`) | MIT + file LICENSE | MIT |
| GitHub stars (2026-12-08) | 0 (fork: 0) | 381 | 208 | 218 |
| Last commit on the default branch | this repository | 2026-11-19 | 2026-12-04 | 2026-11-30 |
| Install | `install.sh` / `install.ps1` from a reviewed checkout, with the pinned provider pair | `devtools::install_github("IMNMV/ClaudeR")`; bridge with `uvx clauder-mcp` | `install.packages("mcptools")` from CRAN | `pip install rmcp` |
| Where the R code runs | The RStudio session with the ClaudeR addin; async jobs in `callr::r_bg()` processes | RStudio, Positron or terminal R sessions with ClaudeR started; async jobs in `callr` processes | R sessions that called `mcp_session()` | A new `R --slave --no-restore --file=…` process for each call |
| How the agent finds a session | Discovery files in `~/.claude_r_sessions/` with port and token | Same as this project | Per-user IPC sockets (nanonext) | Not needed: no long-lived session |
| Version tested here | ClaudeR `0.16.6.9001` / `clauder-mcp` `0.16.6.post1` | Upstream is at R `0.16.7` | not tested | not tested |

What this project adds: an install that refuses an unpinned ClaudeR source;
skills that write their outputs with a manifest, a validation file and
hashes, then reopen and check them; harness gates for resources, fan-out
merges and completion; separate checks for the HTTP link, an independent
MCP stdio client and the agent's own tool calls. [Validation](#validation)
records real RStudio workflows on macOS and installation checks on Windows
for earlier versions; qualification of the 0.7.0 candidate is **PENDING**.

What it lacks: it trails upstream ClaudeR (0.16.6.9001 against 0.16.7) and
depends on a fork; the forked `clauder-mcp` is not on PyPI; the workbench
documents and tests RStudio only, not Positron or terminal R; the 0.7.0
candidate is not released.

Sources, read on 2026-12-08: the README, LICENSE, DESCRIPTION and source of
[IMNMV/ClaudeR](https://github.com/IMNMV/ClaudeR#readme) (`R/ui.R`,
`clauder-mcp/src/clauder_mcp/server.py`),
[posit-dev/mcptools](https://github.com/posit-dev/mcptools#readme)
(`R/server.R`, `R/session.R`),
[finite-sample/rmcp](https://github.com/finite-sample/rmcp#readme)
(`rmcp/r_integration.py`) and
[isubirana/compareGroups](https://github.com/isubirana/compareGroups)
(`DESCRIPTION`), with their repository metadata. Star counts change over
time.

## Skills in This Collection

Both installers discover every `skills/<name>/` directory that contains a `SKILL.md`:

- **[`clauder-rstudio-workbench`](skills/clauder-rstudio-workbench/SKILL.md)** — core skill: connect/preflight/async-guard/resource-gate/completion gates plus the parallel **fan-out** harness (one RStudio driving N async R workers with autonomous merge).
- **[`cmaverse-paired-mval`](skills/cmaverse-paired-mval/SKILL.md)** — domain skill: a worked, executable example of the fan-out workflow for paired M=0/M=1 CMAverse bootstrap (7 mediators in parallel), with a generator and a validation gate.
- **[`comparegroups-guide`](skills/comparegroups-guide/SKILL.md)** — descriptive-statistics skill: contract-driven
  `compareGroups` computation, labelled-data audit, panel-safe dual output,
  true three-line DOCX rendering, numeric reconciliation, validation, and hashes.
- **[`mplusautomation-guide`](skills/mplusautomation-guide/SKILL.md)** — MplusAutomation/Mplus 9 reproduction skill:
  isolated Windows/macOS/WSL execution, ClaudeR/RStudio async polling,
  resource-gated parallel model batches, readModels diagnostics, MI/LRT
  acceptance, CFPS/CHARLS provenance, and manuscript/NLM release boundaries.

The 0.7.0 source tree contains all **four** skills above. The historical
`v0.6.7` release contained the first three; this does not remove the current
MplusAutomation entry or imply new model-family validation from this upgrade.

## Using the skills with different agents

Each `SKILL.md` is a readable entry point with relative links to its references
and scripts. An agent with filesystem access and the required command or MCP
capabilities can follow it explicitly. Automatic discovery, `$skill-name`
shortcuts, native tool names, and config reload behaviour depend on the client;
installing files does not prove that the current agent has loaded them.

| Client or entry point | Supported setup in this repository | Verify before use |
|---|---|---|
| Codex | Installer-managed skills and optional `r-studio` MCP configuration; `agents/openai.yaml` where provided | Select the actual RStudio target and verify the current native tool chain |
| Claude Code / GitHub Copilot CLI | Optional client-specific MCP configuration; read the skill explicitly if it is not discovered | Check that client's effective config and exposed tools |
| Other capable agents | Read the selected `skills/<name>/SKILL.md` and resolve its relative files; configure MCP using the client's own supported mechanism | Treat compatibility as unverified until real calls succeed; no universal auto-install or native-call guarantee |

Shared skill copies use `--sync-agents-skill` on macOS/Linux or
`-SyncAgentsSkill` on Windows. A shared directory is a distribution location,
not a promise that every client scans it. For example, ask an agent:

```text
Read skills/clauder-rstudio-workbench/SKILL.md from this checkout, select the
intended RStudio session, and follow its connection and evidence workflow.
```

Installation, HTTP connectivity, independent MCP stdio, and agent-native calls
remain distinct evidence layers. Preserve the existing task's permissions and
scientific scope when following any skill.

## What This Installs

- The patched ClaudeR R package from the local `lzhs1995/ClaudeR` worktree.
- Every skill in this collection under `<CODEX_HOME>/skills` (and `<AGENTS_HOME>/skills` with `-SyncAgentsSkill`).
- The `clauder_workbench` Python harness package for doctor, transport classification, async guard, fan-out, recoverable soak monitoring, resource gate, and completion gate checks.
- Optional MCP configuration for Codex, Claude Code, or GitHub Copilot CLI.

Neither installer modifies MCP client configuration unless an explicit configure switch is passed.

The optional legacy `$clauder` alias is a thin adapter, not a separate domain
skill. Use `--sync-clauder-alias` (macOS/Linux) or `-SyncClaudeRAlias` (Windows)
to refresh an old alias with backup. New users can invoke the core skill directly.

Formal completion keeps resource-gate admission evidence fresh for 120 minutes
by default. Long-soak contracts can override this with
`resource_gate_max_age_min`; an explicit contract value takes precedence over
the CLI default.

<a id="quick-start"></a>

## Quick Start for the 0.7.0 candidate

Use the [isolated upgrade commands](docs/UPGRADE_0.7.0.md) from the reviewed
0.7.0 checkout. Stage into a new release directory, verify actual loaded
package versions/paths, then explicitly update the chosen client. Keep healthy
research sessions and already-submitted jobs on their original runtimes.

## Historical 0.6.7 installation examples

The following commands install the previous published pair. They are retained
for that version and do **not** perform the 0.7.0 upgrade.


On macOS:

Use new, non-existing versioned destinations; never overwrite a dirty checkout.

```bash
git clone --branch v0.14.1.9002-lzhs.1 --single-branch https://github.com/lzhs1995/ClaudeR.git "$HOME/projects/ClaudeR-v0.14.1.9002-lzhs.1"
git clone --branch v0.6.7 --single-branch https://github.com/lzhs1995/clauder-rstudio-workbench.git "$HOME/projects/clauder-rstudio-workbench-v0.6.7"
cd "$HOME/projects/clauder-rstudio-workbench-v0.6.7"
./install.sh --clauder-dir "$HOME/projects/ClaudeR-v0.14.1.9002-lzhs.1" --configure-codex --sync-agents-skill --backup-retention 0
"$HOME/.local/bin/clauder-workbench" doctor --expect-client codex --check-toml-parse
```

Use a clean checkout of the exact `v0.6.7` tag with these commands. Do not
overwrite a worktree that contains local changes.

On Windows PowerShell:

```powershell
git clone --branch v0.6.7 --single-branch https://github.com/lzhs1995/clauder-rstudio-workbench.git "$env:USERPROFILE\projects\clauder-rstudio-workbench"
cd "$env:USERPROFILE\projects\clauder-rstudio-workbench"
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigureCodex
& "$env:USERPROFILE\bin\clauder-workbench.cmd" doctor
```

On Linux, use the same POSIX installer as macOS. The workbench resolves
`$HOME`, stores its default uv cache under `$XDG_CACHE_HOME/uv` (or
`$HOME/.cache/uv`), and installs `clauder-mcp`/`clauder-workbench` under
`$HOME/.local/bin`. A desktop RStudio session and the addin HTTP endpoint are
still required; headless/systemd launches must preserve `HOME` and
`XDG_CACHE_HOME` and use the same user account as RStudio.

Keep an existing healthy RStudio/addin alive. For a new RStudio session only:

```r
library(ClaudeR)
claudeAddin()
```

In Codex:

```text
$clauder-rstudio-workbench 连接RStudio
```

Run `clauder-workbench ensure-ready --client codex --session-name <target>
--task-key <task>` to check the selected target. For formal native tasks, add
`--require-native --native-evidence <current-native-smoke.json>`. Configuration,
HTTP, independent stdio and the agent-native tool surface are separate layers.
Do not prescribe repeated restarts or claim that disk installation updated
already-loaded code. Use a supported targeted MCP reload only if that exact
loaded component is stale. The core skill documents the native evidence chain.

All config writers merge only `r-studio`, preserve custom fields/disabled state,
and retain private backups plus hash-only writer logs. `ensure-ready` defaults
to read-only; `--repair safe` is an explicit, bounded config merge, not an
installer or a process reset. See the
[source and failure-mode review](docs/ClaudeR_教程审查与SKILL设计建议.md).

If the wrapper path is not available on Windows, use the portable fallback:

```powershell
python -m clauder_workbench doctor
```

To make the short `clauder-workbench doctor` command available in future terminals, rerun the installer with `-AddHarnessToPath`.

If the Windows `git clone` is blocked by a proxy or reset connection, use the
ZIP attached to the `v0.6.7` release (published 2026-09-26):

```powershell
$ErrorActionPreference = "Stop"
$dest = "$env:USERPROFILE\projects\clauder-rstudio-workbench"
if (Test-Path -LiteralPath $dest) { throw "Destination already exists: $dest" }
$staging = Join-Path $env:TEMP ("clauder-workbench-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $staging | Out-Null
$zip = Join-Path $staging "clauder-rstudio-workbench-v0.6.7.zip"
$unpacked = Join-Path $staging "unpacked"
Invoke-WebRequest -Uri "https://github.com/lzhs1995/clauder-rstudio-workbench/releases/download/v0.6.7/clauder-rstudio-workbench-v0.6.7.zip" -OutFile $zip
Expand-Archive -LiteralPath $zip -DestinationPath $unpacked
$roots = @(Get-ChildItem -LiteralPath $unpacked -Directory)
if ($roots.Count -ne 1) { throw "Expected one repository root in release ZIP" }
if (-not (Test-Path -LiteralPath (Join-Path $roots[0].FullName "install.ps1"))) { throw "Release ZIP has no installer" }
New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
Move-Item -LiteralPath $roots[0].FullName -Destination $dest
cd $dest
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigureCodex
if ($LASTEXITCODE -ne 0) { throw "Installer failed with exit code $LASTEXITCODE" }
```

## Running the CMAverse fan-out workflow

Read [the `cmaverse-paired-mval` skill](skills/cmaverse-paired-mval/SKILL.md)
explicitly, or invoke it through a client that has discovered the installed
skill. Its description includes "CMAverse", "paired mval", "fan-out", and
"4-way decomposition"; those keywords do not guarantee automatic loading in
all clients. The workflow uses the following command chain (one RStudio session,
N async R workers, autonomous merge):

```powershell
# 1. generate + validate a fan-out contract from your paired worker .R
python skills\cmaverse-paired-mval\scripts\make_worker_contract.py `
  --worker-file <paired_worker.R> --output-root "<OUTPUT_ROOT>" --run-id <RUN_ID> `
  --mediators m1,m2,...,m7 --groups sy_female,sy_male --nboot 10 --seed 12345 --out task.yaml
clauder-workbench native-smoke start --task-key cmaverse_paired_mval_<RUN_ID> --session-name default --agent codex --require-raw-file
# Run the real Codex native MCP tools now:
#   list_sessions -> execute_r -> execute_r_async -> get_async_result
# Dump each native tool output to a raw text file and record it with --raw-file.
# Then finish with native-smoke complete.
clauder-workbench fanout-plan  --contract task.yaml --parent-evidence <native_smoke_PASS.json>

# 2. static-safety lint (BLOCKs any worker containing sink()), then run
clauder-workbench worker-lint  --contract task.yaml
clauder-workbench fanout-run   --contract task.yaml --max-parallel 3 --auto-scale --memory-threshold 85

# 3. scientific validation + merge gate before claiming success
python skills\cmaverse-paired-mval\scripts\cmaverse_validate.py --output-root "<RUN_DIR>" `
  --mediators m1,m2,...,m7 --groups sy_female,sy_male
clauder-workbench merge-gate   --contract task.yaml --parent-evidence <native_smoke_PASS.json>
```

`--auto-scale` makes the harness sample memory each poll cycle and raise concurrency
by one (up to the worker count, or `--max-parallel-cap`) while memory stays under the
threshold, throttling back when it crosses it (never killing a running job). Drop
`--auto-scale` for a fixed `--max-parallel` ceiling. For the agent's **native** MCP
transport (instead of `fanout-run`'s Python MCP stdio), use the native path documented
in the skill: `fanout-plan` → native submit → `async-guard register-job` →
`fanout-poll` → `merge-gate`. See `skills/cmaverse-paired-mval/SKILL.md` for the full
workflow and the worker contract.

## Running a compareGroups descriptive table

`comparegroups-guide` turns a JSON table contract into a verified display CSV,
unformatted numeric-long CSV, retained `compareGroups`/`createTable` objects,
metadata, a true three-line DOCX, validation, and SHA-256 manifest. Start from a
sanitized template under `skills/comparegroups-guide/assets/`:

```bash
Rscript skills/comparegroups-guide/scripts/check_dependencies.R
Rscript skills/comparegroups-guide/scripts/audit_input.R \
  --spec /absolute/path/table-spec.json \
  --output /absolute/path/input-audit.json
Rscript skills/comparegroups-guide/scripts/run_comparegroups.R \
  --spec /absolute/path/table-spec.json \
  --output-root /absolute/path/new-results
Rscript skills/comparegroups-guide/scripts/validate_comparegroups.R \
  --output-root /absolute/path/new-results --stem Table_1
```

Spec 1.1 adds reusable defaults, ordered subset variants, automatic attrition,
explicit group recoding/reference, `hide_no`, and DOCX controls. Each resolved
variant is emitted both in the combined evidence set and as an independent
`<stem>__<variant-id>` DOCX/CSV/RDS/metadata set. For several independent
specifications, run and validate one ordered batch:

```bash
Rscript skills/comparegroups-guide/scripts/run_comparegroups_batch.R \
  --manifest /absolute/path/batch-manifest.json \
  --output-root /absolute/path/new-batch-results
Rscript skills/comparegroups-guide/scripts/validate_comparegroups_batch.R \
  --output-root /absolute/path/new-batch-results
```

The runner maps readable methods (`normal`, `nonnormal`, `categorical`) to the
official `compareGroups` engine, requires explicit handling of unlabelled
categorical codes, and preserves Stata labels through `haven`. In panel
`dual` mode it creates a safe primary view plus a clearly warned pooled
compatibility view. Large batches should be submitted once with ClaudeR
`execute_r_async` and polled using the original job ID; ordinary single tables
do not need fan-out. See [the skill](skills/comparegroups-guide/SKILL.md).

Every `fanout-run` polling cycle atomically refreshes
`<output_root>/fanout_runtime_status.json` and emits a flushed
`FANOUT_PROGRESS` line with the original job IDs and
done/running/pending/failed counts. Use `--progress-file <absolute.json>` to
override the status path.

An explicit bridge response such as `Async job error`, cancelled, or not-found
is a terminal worker failure and is recorded with the original job ID. A
connection reset or other transport-only polling error remains retryable and
never causes the worker to be resubmitted.

If the current agent task was created before its native MCP wrapper was
registered, its tool registry cannot reliably hot-add that wrapper on either
Windows or macOS. After an independent `MCP_STDIO_OK` probe, an explicitly
authorized compute-first run may use `--defer-native-smoke`. This does not
weaken provenance: evidence is marked `NATIVE-SMOKE-DEFERRED`, never
`NATIVE_MCP_OK`, and formal `completion-check` remains blocked until a fresh
four-step native smoke is attached.

For a formal long soak, start the recoverable monitor before submitting native
workers and require its evidence at completion:

```bash
clauder-workbench soak-monitor run --contract task.json \
  --evidence-dir /absolute/run/evidence/native --expected-pid 39875 \
  --port 8788 --stop-file /absolute/run/evidence/native/stop.monitor
clauder-workbench completion-check --mode formal --task-key <task> \
  --require-soak-monitor --parent-evidence <soak_monitor_PASS.json>
```

The monitor isolates macOS process-enumeration errors, preserves one logical
run across supervised recovery, counts every scheduled heartbeat slot, and
never turns its independent stdio heartbeat into native-wrapper proof.

## Dry Run

Preview changes without writing files or installing packages:

```bash
./install.sh --clauder-dir "$HOME/projects/ClaudeR" --configure-codex --sync-agents-skill --backup-retention 0 --dry-run
```

On Windows, use `install.ps1 -DryRun -ConfigureCodex`.

Use `--skip-harness` on macOS/Linux or `-SkipHarness` on Windows only when you
want to install the Markdown skill without the executable Python gate.

On macOS/Linux, `--backup-retention 0` is the default and keeps every existing
runtime skill backup. Pass a positive count only when you explicitly want the
installer to prune older per-skill backups after a successful replacement.

## Install Choices

Use one MCP configuration path at a time:

- **Recommended for macOS/Linux:** run `install.sh` and pass one explicit configuration switch such as `--configure-codex`.
- **Recommended for Windows:** run `install.ps1` and pass one explicit configuration switch such as `-ConfigureCodex`.
- **Alternative for ClaudeR developers:** run `library(ClaudeR); install_cli(..., mcp_from = "local")` from the ClaudeR package.

Do not run both paths blindly. If both are used, the last writer wins and may replace the previous `r-studio` MCP block.

Installer prerequisites:

- macOS/Linux: Git, R, RStudio, Python 3.10+, and `uv` on `PATH`.
- Git for Windows: `winget install --id Git.Git -e`
- uv/uvx: `winget install --id astral-sh.uv -e`
- Python 3.14 for the harness: `winget install --id Python.Python.3.14 --source winget -e` or pass `-InstallPython314`.
- R installed with `R.exe` available, or pass `-RExe "C:\Program Files\R\R-x.y.z\bin\R.exe"`.
- R fallback install hint: `winget install --id RProject.R -e`
- RStudio install hint: `winget install --id Posit.RStudio -e`
- Claude Code CLI is required only when using `-ConfigureClaudeCode`.

## Compatibility

Current candidate: workbench `0.7.0`, ClaudeR R `0.16.6.9001`, bridge
`0.16.6.post1`; complete platform qualification **PENDING**. Exact source
pairing is required before staging. The table below describes earlier lines.


| Skill | ClaudeR fork | Notes |
|---|---|---|
| `v0.6.1` | `v0.14.1.9002-lzhs.1` / bridge `0.14.5.post1` | Corrects table semantics/layout and adds atomic config merging, client-specific ensure-ready, process-bound native evidence, non-editable installs and the published discovery-safe runtime pair. |
| `v0.6.2` | `v0.14.1.9002-lzhs.1` / bridge `0.14.5.post1` | Makes Windows, macOS, and Linux runtime boundaries explicit and tested, with shared path/cache/executable contracts, Linux installer smoke coverage, and platform-specific operational guidance. |
| `v0.6.3` | `v0.14.1.9002-lzhs.1` / bridge `0.14.5.post1` | Adds the fail-closed startup contract and actionable diagnostics for client config, bridge, RStudio discovery, target binding, native tool registration, and fresh native-smoke verification. |
| `v0.6.0` | local `0.14.1.9001` / bridge `0.14.5` | Adds backward-compatible spec 1.1 defaults, ordered variants, automatic attrition, batch manifests, structured validation diagnostics, configurable true-three-line DOCX output, and explicit compareGroups 4.10.2/4.10.3 gates. |
| `v0.5.0` | local `0.14.1.9001` / bridge `0.14.5` | Adds the `comparegroups-guide` sibling skill, versioned Table 1 contract, labelled-data and panel audit, true three-line DOCX output, numeric reconciliation artifacts, validation, and cross-platform tests. |
| `v0.4.6` | local `0.14.1.9001` / bridge `0.14.5` | Adds file-backed async output compatibility, a non-mutating legacy pipe rescue loop, and cycle-safe soak-monitor evidence serialization. |
| `v0.4.5` | upstream `0.14.1` / bridge `0.14.5` compatible | Requires the complete 41-tool surface (including `suggest_edit`), adds OS-independent compute-first native deferral with an unchanged strict completion gate, and writes atomic live fan-out status containing the original async job IDs. |
| `v0.4.3` | local fork based on upstream `0.12.2` | Updates the strict MCP tool surface to all 40 ClaudeR tools, including Coordination v2, screening, cross-reference reconciliation, citation, notebook, and codebook workflows, while retaining the fork's safe PID and async-progress compatibility. |
| `v0.4.4` | local CMAverse Mac candidate | Adds CPU/disk/upload-backlog aware fan-out admission while preserving the `MCP_STDIO_OK` transport boundary and the v0.4.3 ClaudeR 0.12.2 compatibility surface. |
| `v0.4.2` | local fork based on upstream `0.8.1` | Extends resource-gate freshness to 120 minutes for long soaks and records the selected gate age while retaining the recoverable monitor introduced in v0.4.1. |
| `v0.4.1` | local fork based on upstream `0.8.1` | Adds recoverable long-soak monitoring, exact scheduled heartbeat accounting, supervised checkpoint recovery, macOS-safe process enumeration, and a monitor-aware formal completion gate. |
| `v0.4.0` | local fork based on upstream `0.8.1` | Adds macOS/Linux installers and harness entrypoints, platform-aware doctor/provenance checks, POSIX resource sampling, and retains async progress, parallel metadata, Copilot support, and safe Windows PID discovery. |
| `v0.3.4` | `v0.2.0-lzhs.1` | Closes the downstream gate: fan-out, merge, and completion checks now reject stale `native-smoke` PASS evidence unless it carries four unique record `parent_evidence_ids`. Adds installer `-BackupRetention 5` and documents strict single-agent/raw-proof behavior as by design. |
| `v0.3.3` | `v0.2.0-lzhs.1` | Closes the high-assurance `native-smoke` chain: each record evidence id is saved into state and `complete` requires all four parent evidence ids; raw native output files are hashed, size/mtime stamped, and copied into the evidence tree; agent and native tool-layer must match. CMAverse examples now default to `--agent codex --require-raw-file`. |
| `v0.3.2` | `v0.2.0-lzhs.1` | Hardens the `native-smoke` gate: high-assurance `--require-raw-file` mode (markers must appear in the dumped native tool output) and `--agent` provenance on the evidence. Adds CMAverse fan-out runbooks: native-smoke-before-fan-out gate, `Transport closed` recovery order, and the addin-transient (retry-same-layer) failure mode. |
| `v0.3.1` | `v0.2.0-lzhs.1` | Hardens native MCP stability gates: adds executable `native-smoke` evidence flow, installer MCP prewarm/provenance fields, workspace MCP config support, and fan-out/cmaverse parent-evidence checks so long jobs cannot start from an unproven native wrapper. |
| `v0.3.0` | `v0.2.0-lzhs.1` | Becomes a skill collection (installer auto-discovers all `skills/<name>/`); adds the parallel async fan-out harness, the `worker-lint` `sink()` BLOCK gate, `fanout-run --auto-scale` dynamic concurrency, and the `cmaverse-paired-mval` domain skill. |
| `v0.2.4` | `v0.2.0-lzhs.1` | UTF-8 no-BOM writer for Codex/Copilot configs, fixes Chinese-path corruption in `[projects.''...'']` entries, adds `doctor --check-toml-parse` self-check with auto-rollback after `install.ps1 -ConfigureCodex`. |
| `v0.2.3` | `v0.2.0-lzhs.1` | Adds ClaudeR zip fallback, source metadata in `INSTALL_INFO.json`, client-scoped `doctor`, Python 3.14 opt-in install, and workbench zip bootstrap docs. |
| `v0.2.2` | `v0.2.0-lzhs.1` | Adds a user-level `clauder-workbench.cmd` wrapper, optional PATH update, clearer colleague Quick Start, and updated smoke transcript. |
| `v0.2.1` | `v0.2.0-lzhs.1` | Adds executable harnesses, real MCP stdio preflight, async two-step hook, resource gate, completion gate, DevSync, and runtime install metadata. |
| `v0.1.2` | `v0.2.0-lzhs.1` | Adds safer skill replacement, Claude Code MCP verification, release dates, feature request template, and real smoke transcript. |
| `v0.1.1` | `v0.2.0-lzhs.1` | Adds installer preflight, troubleshooting, issue templates, and idempotent Codex config rewrite. |
| `v0.1.0` | `v0.2.0-lzhs.1` | Async progress, async metadata, Copilot CLI setup, Windows multi-session safety. |

## MCP Command

The preferred Codex configuration uses a persistent `clauder-mcp` entry
installed from the local `lzhs1995/ClaudeR` fork clone. This avoids the repeated
`uvx --from ...` cold-start path that can exceed a client startup timeout on a
new machine or after cache eviction.

```toml
[mcp_servers.r-studio]
command = "/Users/<USER>/.local/bin/clauder-mcp"
startup_timeout_sec = 180.0

[mcp_servers.r-studio.env]
HOME = "/Users/<USER>"
PYTHONIOENCODING = "utf-8"
NO_PROXY = "127.0.0.1,localhost"
UV_CACHE_DIR = "/Users/<USER>/Library/Caches/uv"
```

`install.sh --configure-codex` creates this entry on macOS. Windows uses the
same structure with `clauder-mcp.exe`, `USERPROFILE`, and `C:\\tmp\\uv-cache`.
The local macOS installer runs:

```text
uv tool install --force --from <USER_HOME>/projects/ClaudeR/clauder-mcp clauder-mcp
```

The source is the local fork based on current upstream, not an unpinned PyPI build. Never
use a bare `uvx clauder-mcp` or `uv tool install clauder-mcp`; those can resolve
to the upstream package and lose the LZHS async progress, multiple-session, and
Copilot changes. `uvx --from <USER_HOME>\projects\ClaudeR\clauder-mcp
clauder-mcp` remains valid only as a development diagnostic path, not the
stable colleague install path.

## Validation

After installation:

1. Restart Codex only when MCP configuration or bridge source changed; an
   existing task cannot reliably hot-add a new native tool registry.
2. Start the ClaudeR Addin in RStudio.
3. Ask Codex to connect with `$clauder-rstudio-workbench 连接RStudio` (or the optional installed `$clauder` alias).
4. Verify `list_sessions`, `execute_r`, and a short `execute_r_async -> get_async_result` smoke test.
5. For long tasks, require visible `Latest progress:` or final progress before claiming MCP async readiness.
6. For formal completion, run the harness gate, for example:

```bash
./skills/clauder-rstudio-workbench/harness/run.sh completion-check --mode formal \
  --require-file "validation::$HOME/out/validation.csv,min_rows=1,max_age_h=24"
```

On Windows, use the equivalent `harness\run.ps1` command. Harness evidence is
written to `<USER_HOME>/.clauder_workbench/evidence`.

For the installer smoke transcript format, see `tests/install_smoke.md`.

Historical qualification evidence (through v0.6.0; not v0.6.1 test results):

- Local Windows install, reinstall idempotence, and privacy scan have passed.
- The macOS release candidate passed the 206-test Python harness suite, skill
  validation, MCP stdio/tool-surface checks, real RStudio workflows,
  multi-session cleanup, and asynchronous fan-out regression tests.
- An earlier full-green qualification ran eight workers for 4,200 seconds each
  and matched all canonical RDS hashes between Native and MCP stdio transports.
- A git-subdirectory MCP runtime smoke has passed when a live RStudio ClaudeR Addin session is available.
- Native Codex wrapper evidence always requires a fresh current-task four-step
  smoke after MCP configuration changes; MCP stdio evidence must not be
  relabeled `NATIVE_MCP_OK`. Explicit `--defer-native-smoke` can keep
  computation moving, but cannot make formal completion pass.
- A clean-VM or colleague-machine validation remains the final gate before broad rollout.
- The compareGroups release gate additionally requires synthetic cross-platform
  regression, five private real-data cases on the local Mac, three-skill
  validation, a fresh native ClaudeR sync/async smoke, and privacy scanning.

The v0.6.1 correctness audit found gaps despite earlier green tests. This
patch requires new regressions for auxiliary available-N columns, duplicate
labels, automatic panel group loss, duplicated analysis-unit keys, and CSV
corruption with recomputed manifests. The independent validator must compare
exported content with retained statistical objects and require the full
validation checklist. Consult the release's own evidence for execution status;
historical test totals do not certify the patch.

These checks do not independently prove a scientific design, visually inspect
Chinese typography or page layout, or protect against coordinated alteration
of every retained artifact. Review the analysis unit, methods and rendered
DOCX before using the table in a manuscript.

## Troubleshooting

### `uvx` is not found

Install uv and restart PowerShell:

```powershell
winget install --id astral-sh.uv -e
```

### PowerShell blocks `install.ps1`

Use process-scoped bypass instead of changing machine policy:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigureCodex
```

### MCP config does not appear after install

Restart the client. Codex, Claude Code, and Copilot CLI do not reliably hot-load MCP config changes.

### Codex shows `Transport closed`

Treat this as a transport-layer failure until proven otherwise. First run:

```bash
clauder-workbench doctor --expect-client codex --check-toml-parse
```

The Codex `r-studio` MCP entry must use the persistent
`<USER_HOME>/.local/bin/clauder-mcp` (`.exe` on Windows),
`startup_timeout_sec = 180.0`, and a platform-native `UV_CACHE_DIR`. If it
still uses `uvx --from`, rerun `install.sh --configure-codex` on macOS/Linux or
`install.ps1 -ConfigureCodex` on Windows to install the persistent entry from
the local LZHS fork.
Only after the config/provenance check passes should a native wrapper smoke be
accepted. In v0.3.4 and later, record that smoke with the high-assurance executable gate:

```powershell
clauder-workbench native-smoke start --task-key <task> --session-name default --agent codex --require-raw-file
# Use the real agent-native MCP tools, not Python stdio:
# list_sessions, execute_r, execute_r_async, get_async_result
clauder-workbench native-smoke record --task-key <task> --step list_sessions --ok --session-name default --raw-file <list_sessions_raw.txt>
clauder-workbench native-smoke record --task-key <task> --step execute_r --ok --marker NATIVE_EXECUTE_OK --pid <R_PID> --raw-file <execute_r_raw.txt>
clauder-workbench native-smoke record --task-key <task> --step execute_r_async --ok --job-id <JOB_ID> --raw-file <execute_r_async_raw.txt>
clauder-workbench native-smoke record --task-key <task> --step get_async_result --ok --job-id <JOB_ID> --marker NATIVE_ASYNC_DONE --raw-file <get_async_result_raw.txt>
clauder-workbench native-smoke complete --task-key <task>
```

The gate verifies each marker appears in the dumped native tool output, stamps
agent identity on the `NATIVE_MCP_OK` evidence, chains all four record evidence
ids into the final PASS, and preserves raw output hashes/copies for later audit.

Do not start long fan-out work after a single `Transport closed`.

### Codex Desktop shows no `mcp__r_studio__*`

This is a task-level Desktop registry condition, not proof that RStudio or the
ClaudeR bridge is missing. The workbench verifies the persistent command,
discovery, and live R execution, but cannot refresh an app-server tool snapshot
that was created before MCP `ready`. Treat the condition as
`CODEX_NATIVE_TOOLS_NOT_REGISTERED`: do not use stdio/HTTP as a native
substitute, do not send unsupported signals, and do not restart RStudio. Open a
fresh Desktop task and rerun the native-smoke gate; only the four real
`mcp__r_studio__*` calls can close the gate. A permanent fix requires Desktop to
re-query tools when MCP `ready` is received.

### Windows opens a second RStudio session and the first one aborts

Do not use an unpatched ClaudeR build whose stale discovery cleanup uses
`tools::pskill(pid, signal = 0)`. Install the exact maintained pair and verify
the loaded PID/discovery functions before trusting concurrent sessions. Do not
stop a healthy research session as an exploratory test. The paired source's
`tests/discovery-reliability.R` uses isolated temporary records and owned child
processes; it must not be replaced with cleanup against real user discovery.

### `Latest progress:` does not appear

Confirm all three layers:

1. The R code includes `clauder_progress(stage, message)` markers.
2. Compare `getNamespaceVersion("ClaudeR")` with `packageVersion("ClaudeR")`.
   A running namespace can remain older than the disk installation; do not
   interrupt a healthy research session merely to make these labels match.
3. The MCP command points to the patched local bridge, not plain `uvx clauder-mcp`.

## Upgrade

For 0.7.0 use [stage, verify, explicit client switch, and paired rollback](docs/UPGRADE_0.7.0.md).
The commands below are retained only for the previous published 0.6.7 pair.


To upgrade macOS/Linux and reinstall the paired ClaudeR worktree:

```bash
git clone --branch v0.6.7 --depth 1 https://github.com/lzhs1995/clauder-rstudio-workbench.git "$HOME/projects/clauder-workbench-v0.6.7-release"
git clone --branch v0.14.1.9002-lzhs.1 --depth 1 https://github.com/lzhs1995/ClaudeR.git "$HOME/projects/ClaudeR-v0.14.1.9002-release"
cd "$HOME/projects/clauder-workbench-v0.6.7-release"
./install.sh --clauder-dir "$HOME/projects/ClaudeR-v0.14.1.9002-release" --configure-codex --sync-agents-skill --sync-clauder-alias --backup-retention 0
```

For the published Windows release:

```powershell
cd "$env:USERPROFILE\projects\clauder-rstudio-workbench"
git fetch --tags
git checkout v0.6.7
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigureCodex
```

If you configured Claude Code or Copilot CLI, pass the corresponding `-Configure...` switch again.

## Working on This Skill

Use the repository under `<USER_HOME>/projects/clauder-rstudio-workbench` as the
only development source. Runtime skill directories are installer outputs and
may be overwritten.

| Location | Role | Commit? | Writer/reader |
|---|---|---:|---|
| `<USER_HOME>/projects/clauder-rstudio-workbench` | Development source of truth | Yes | Edit, test, commit, push |
| `<USER_HOME>/.codex/skills/clauder-rstudio-workbench` | Codex runtime copy | No | Written by an installer |
| `<USER_HOME>/.agents/skills/clauder-rstudio-workbench` | Shared agents runtime copy | No | Written by an installer |
| `<USER_HOME>/.clauder_workbench` | evidence / inflight state | No | Written by harness |
| GitHub `lzhs1995/clauder-rstudio-workbench` | Published source | Yes | Colleagues clone tags/releases |
| packaged Python install | `clauder-workbench` across directories | n/a | Installed copy; editable is development-only |

Development sync:

```bash
cd "$HOME/projects/clauder-rstudio-workbench"
./install.sh --clauder-dir "$HOME/projects/ClaudeR" --skip-r-package --skip-mcp --sync-agents-skill --backup-retention 0
```

Windows developers can use the existing `install.ps1 -DevSync` flow. On
Windows, `-AddHarnessToPath` controls whether `<USER_HOME>\bin` is added to
PATH; macOS installs the wrapper directly under `<USER_HOME>/.local/bin`.

## What Is Not Included

- No private dissertation scripts or logs.
- No machine-specific paths.
- No API keys.
- No full validation log. Only a short portable smoke transcript is included because the complete validation history contains local project context.
- No PyPI publication for the forked `clauder-mcp`.
- The portable discovery/binding fix was proposed separately as [upstream PR #30](https://github.com/IMNMV/ClaudeR/pull/30), which IMNMV/ClaudeR merged on 2026-09-07.

## Changelog

| Version | Changes | Release Date |
| --- | --- | --- |
| main (0.7.0 candidate) | Targets ClaudeR 0.16.5 with isolated `paired_release` stage/verify/activate/rollback, concurrent MplusAutomation queue admission and refreshed APIM native receipts. | Unreleased |
| [mplusautomation-apim-20261016](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/mplusautomation-apim-20261016) | Executable APIM, mediation, moderation and b-path conditional mediation workflows in `mplusautomation-guide`. | 2026-10-16 |
| [0.6.7](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.7) | Compound result keys and full expected-row validation in the empirical trace checker; cached-postprocessing vs. re-estimation guidance. | 2026-09-27 |
| [0.6.6](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.6) | Codex SessionStart hook JSON output fix and Python 3.10 TOML parser fallback. | 2026-09-24 |
| [0.6.3](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.3) | Fail-closed connection startup contract with actionable failure codes across three OSes. | 2026-09-11 |
| [0.6.2](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.2) | Cross-platform runtime contracts for Windows, macOS and Linux with 268 Python tests. | 2026-09-11 |
| [0.6.1](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.1) | `compareGroups` correctness fixes, true three-line DOCX borders and ClaudeR v0.14.1.9002-lzhs.1 pairing. | 2026-09-07 |
| [0.6.0](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.0) | `comparegroups-guide` table-spec 1.1 with deterministic variants, ordered batch execution and attrition derivation. | 2026-09-05 |

Full history: [CHANGELOG.md](CHANGELOG.md) and [Releases](https://github.com/lzhs1995/clauder-rstudio-workbench/releases).

## Citation

If clauder-rstudio-workbench contributes to published work, please cite it:

```text
Lu, R. (2026). clauder-rstudio-workbench (Version 0.6.7) [Computer software]. https://github.com/lzhs1995/clauder-rstudio-workbench
```

```bibtex
@software{Lu_clauder-rstudio-workbench_2026,
author = {Lu, Ruipeng},
license = {MIT},
month = sep,
title = {{clauder-rstudio-workbench}},
url = {https://github.com/lzhs1995/clauder-rstudio-workbench},
version = {0.6.7},
year = {2026}
}
```

GitHub's "Cite this repository" button in the sidebar produces the same APA and BibTeX entries from [CITATION.cff](CITATION.cff).

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=lzhs1995/clauder-rstudio-workbench&type=Date)](https://star-history.com/#lzhs1995/clauder-rstudio-workbench&Date)

## Agent Metadata

The packaged skill includes `agents/openai.yaml` for Codex skill UI metadata. Claude Code and Copilot CLI use MCP configuration rather than Codex skill metadata in this release.
