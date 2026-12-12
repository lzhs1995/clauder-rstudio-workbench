<div align="center">

<img src="docs/assets/workbench-logo.svg" alt="ClaudeR RStudio Workbench — connect, describe, decompose, verify" width="720">

# clauder-rstudio-workbench

**讓 AI agent 透過 ClaudeR 與 MCP 操作具名 RStudio 會話的技能、安裝器與檢查工具，支援非同步任務、平行 worker 與結果驗收。**

[![comparegroups-guide](https://github.com/lzhs1995/clauder-rstudio-workbench/actions/workflows/comparegroups-guide.yml/badge.svg?branch=main)](https://github.com/lzhs1995/clauder-rstudio-workbench/actions/workflows/comparegroups-guide.yml)
[![Release v0.6.7](https://img.shields.io/badge/release-v0.6.7-255979)](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.7)
[![License MIT](https://img.shields.io/badge/license-MIT-39744b)](LICENSE)
![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-356484)

[English](README.md) · 繁體中文

[觀看示範](#示範影片) · [功能](#功能) · [架構](#架構) · [相關專案](#相關專案) · [安裝](#安裝與版本) · [讓 agent 使用](#讓-agent-使用) · [更新紀錄](#更新紀錄) · [引用](#引用) · [Star 歷史](#star-歷史) · [完整英文說明](README.md#quick-start)

</div>

讓 AI agent 透過 ClaudeR 與 MCP 操作 RStudio 的技能集合、安裝器與可執行工作流程。核心工具負責連線檢查、會話識別、非同步任務、平行 worker、進度與結果驗收；領域技能提供描述性統計、CMAverse 成對 bootstrap 和 MplusAutomation 的操作規範。

ClaudeR 提供 RStudio addin 與 MCP bridge；本專案整理安裝、執行、診斷和證據保存。統計計算仍由對應的 R 套件或 Mplus 執行，成功產生檔案不等於研究假設或因果識別已獲驗證。

目前 **0.7.0 候選版**配對 ClaudeR R `0.16.6.9001` 與 MCP bridge
`0.16.6.post1`，固定配套 ClaudeR 提交
`270efe5f600ce2b8366f22dc18a834bb2ab888b7`，納入上游開發提交 `3b56327`
及維護中的相容性修補。
[runtime-compatibility.json](runtime-compatibility.json) 固定精確來源提交與關鍵檔案 SHA。
完整 macOS／Windows 候選驗收及發布仍為 **PENDING**；舊版驗證不能代替本版實測。
先前候選版的 macOS 與 Windows 隔離安裝回執已驗證兩個啟動器，並實際列出 42 個 MCP 工具，包含 `wake_on_message` 與 `get_async_result(wait_s=0)`。這些回執保留各自記錄的來源身分，不證明本次合併候選已完成驗收或現役客戶端已載入。科學復現依各次紀錄的版本驗收。

從[繁體中文升級指南](docs/UPGRADE_0.7.0.zh-TW.md)或[英文指南](docs/UPGRADE_0.7.0.md)
進行隔離 `paired_release` 安裝。選取配對只更新記錄；客戶端設定、實際載入版本及原生呼叫另行核驗。

## 示範影片

[![示範縮圖。點擊在 YouTube 觀看 33 秒短片](docs/assets/demo/thumbnail.png)](https://youtu.be/KRqlsSRlL88)

| 影片 | 長度 | 內容 |
|---|---|---|
| [先看這段短片](https://youtu.be/KRqlsSRlL88) | 33 秒 | Codex 連到具名 RStudio 會話，審計資料、以非同步方式出表，並通過獨立校驗。 |
| [完整操作示範：連接、審計、出表與驗證](https://youtu.be/1LlXHFMx1-Q) | 約 3 分鐘 | 逐步呈現同一次執行：列出並連接會話、記錄輸入雜湊與審計、表格規格、背景工作、由新生成 DOCX 渲染的三線表 Table 1，以及六項校驗。 |

兩段影片皆無配音，內嵌繁體中文與英文字幕。字幕檔：短片 [繁中](docs/assets/demo/hero.zh-TW.srt) · [English](docs/assets/demo/hero.en.srt)；完整示範 [繁中](docs/assets/demo/walkthrough.zh-TW.srt) · [English](docs/assets/demo/walkthrough.en.srt)。

示範使用 1,200 筆固定種子的合成資料、獨立的 RStudio 演示會話與真實 Codex MCP 呼叫，表格由 `comparegroups-guide` 技能產生。影片經過剪輯以調整節奏，並穿插說明卡，並非連續錄影。

## 功能

<p align="center"><img src="docs/assets/features-overview.png" width="100%" alt="圖 1：錄影 0:55 的 RStudio 視窗 clauder-demo；編號標出視窗標題、Console 中的審計輸出、非同步工作 2f95f434、顯示 agent 物件的 Environment 面板與六項校驗；右側是生成的三線表 Table_1.docx；下方是 0:15 工作執行期間空出的 Console 提示符"></p>
<p align="center">圖 1. 功能總覽（2026-11-15 錄影畫面，合成資料）</p>

編號與圖 1 對應。a、c 兩格是[兩段示範影片](#示範影片)所剪輯之原始錄影的第 1561 幀（0:55）與第 427 幀（0:15），未經修改。b 格是該次執行自己寫出的 `Table_1.docx`，為製圖以 LibreOffice 渲染。錄影時使用 ClaudeR `0.14.1.9002` 與 `comparegroups-guide` 0.6.1；0.7.0 候選版固定 ClaudeR `0.16.6.9001`。

1. **具名會話。** agent 列出 ClaudeR 會話後按名稱連接。示範中 Codex 透過連接埠 8789 的 ClaudeR 會話 `demo`，在 RStudio 專案 `clauder-demo` 裡工作。
2. **在使用者看得到的 Console 執行。** agent 送出的程式碼連同輸出顯示在 Console，前面有 `### LLM [agent-…] ###` 標頭。審計輸出 R 4.6.1、1,200 列與 1,200 人、兩組 704 與 496 人、缺失 24 與 36 筆、重複 ID 0 筆。
3. **非同步工作。** `execute_r_async` 在背景 R 程序執行長程式碼，`get_async_result` 取回進度與結果。工作 `2f95f434` 在 0:10 至 0:20 執行 `cg_run()`，期間 Console 提示符保持可用（c 格）。fan-out 工具可同時執行多個此類工作，見英文版 [Running the CMAverse fan-out workflow](README.md#running-the-cmaverse-fan-out-workflow)。
4. **共用 Environment。** agent 建立的物件留在使用者的會話裡。Environment 面板列出 `demo_data`（1,200 obs. of 8 variables）、輸入雜湊 `demo_hash_before` 與所需套件版本。
5. **獨立校驗。** `cg_validate_outputs()` 在另一次呼叫中重新開啟輸出，回報 `VALIDATION: PASS` 與六項檢查：DOCX 可重開、確為三線表、數值與顯示文字一致、manifest 雜湊一致、輸入未改動。
6. **Table 1 與其紀錄。** 工作寫出 `Table_1.docx`、數值與顯示用 CSV、R 物件 RDS、metadata、`manifest.csv`、`validation.csv` 與 `SHA256SUMS.txt`；後者列出其餘 7 個檔案。

錄影看不到檢查工具與安裝固定；它們的位置見圖 2。

## 架構

<p align="center"><img src="docs/assets/architecture.png" width="100%" alt="圖 2：agent 經 stdio 呼叫 clauder-mcp bridge 的 MCP 工具；bridge 讀取會話的探索檔，向 127.0.0.1 上的 ClaudeR addin HTTP 伺服器發 POST；addin 在 Console 執行同步程式碼，在 callr 背景 R 程序執行非同步程式碼；技能腳本寫出並重讀輸出目錄；檢查工具逐層探測；runtime-compatibility.json 固定 ClaudeR 提交"></p>
<p align="center">圖 2. 架構與技術路線（0.7.0 候選版，ClaudeR 提交 270efe5）</p>

圖 2 每個方框都是本倉庫 0.7.0 或固定的 ClaudeR 提交 `270efe5` 中真實存在的檔案、函式或程序。顏色依圖例；實線是請求，虛線是結果或讀取。

- **安裝（1、3）。** `install.sh` 與 `install.ps1` 把每個 `skills/<name>/` 複製到 `<CODEX_HOME>/skills`，並從 lzhs1995/ClaudeR 的 checkout 安裝 ClaudeR。[runtime-compatibility.json](runtime-compatibility.json) 固定 ClaudeR 提交 `270efe5f600ce2b8366f22dc18a834bb2ab888b7`、R 套件 `0.16.6.9001`、bridge `0.16.6.post1` 與五個關鍵檔案的 SHA-256。checkout 不符時安裝器以 `ClaudeR source does not match the published pair; runtime was not changed` 停止。
- **會話啟動（6 → 5）。** ClaudeR addin 啟動 HTTP 伺服器（`R/ui.R` 的 `start_http_server()`）時寫入 `~/.claude_r_sessions/<name>.json`，內含會話名稱、連接埠、R 程序 ID 與 token，檔案權限 `0600`。名稱已被另一個仍在執行的 R 程序占用時拒絕。
- **agent 請求（agent → 4 → 6）。** agent 經 stdio 呼叫 `clauder-mcp` bridge 的 MCP 工具。bridge 讀取已連接會話的探索檔，帶 `X-Clauder-Token` 向 `http://127.0.0.1:<port>` 發 POST。addin 拒絕帶 `Origin` 標頭的請求（HTTP 403），開啟 **Require token** 時檢查 token。
- **同步與非同步（6 → 7、6 → 8）。** 含 `code` 的請求經 `execute_code_in_session()` 在會話中執行並顯示於 Console。含 `async` 與 `job_id` 的請求呼叫 `start_background_job()`，以 `callr::r_bg()` 執行；`check_job` 回傳進度與結果。
- **輸出（8 → 9 → 7）。** 技能腳本寫出每次執行的輸出目錄；`cg_validate_outputs()` 讀回並比對數值與雜湊。
- **檢查工具（2）。** `python -m clauder_workbench`（安裝後為 `clauder-workbench`）逐層獨立檢查：`connection-diagnose --probe-http` 向會話連接埠發探測 POST；`preflight` 自行啟動 bridge 的 stdio 客戶端，依序呼叫 `list_sessions`、`connect_session`、`execute_r`、`execute_r_async` 與 `get_async_result(wait_s=0)`；`resource-gate`、`fanout-run`、`merge-gate` 與 `completion-check` 判斷平行工作能否開始、是否完成。`ensure-ready` 從不重啟 RStudio。

每個 RStudio 會話各有自己的探索檔與連接埠；bridge 與 addin 只走本機回環。圖 2、圖 3 的可編輯 SVG 原檔在 `docs/assets/`。

## 相關專案

本工作台安裝的 ClaudeR 維護版來自 [lzhs1995/ClaudeR](https://github.com/lzhs1995/ClaudeR)，它是與本倉庫同一作者對 [IMNMV/ClaudeR](https://github.com/IMNMV/ClaudeR) 的 GitHub fork。工作台本身不是 GitHub fork，也不含 ClaudeR 原始碼；它固定一個 ClaudeR 提交並加以核對。

<p align="center"><img src="docs/assets/related-projects.png" width="100%" alt="圖 3：lzhs1995/ClaudeR 由本專案安裝並固定，是 IMNMV/ClaudeR 的 GitHub fork；isubirana/compareGroups 是 comparegroups-guide 的 R 依賴；posit-dev/mcptools 與 finite-sample/rmcp 以不同設計解決同一問題"></p>
<p align="center">圖 3. 與 ClaudeR、compareGroups 及同類專案的關係（2026-12-08 查核）</p>

| 專案 | 關係 |
| --- | --- |
| [lzhs1995/ClaudeR](https://github.com/lzhs1995/ClaudeR) | 本專案安裝的 provider。同一作者；IMNMV/ClaudeR 的 GitHub fork。0.7.0 候選版固定提交 `270efe5`（R `0.16.6.9001`、`clauder-mcp` `0.16.6.post1`） |
| [IMNMV/ClaudeR](https://github.com/IMNMV/ClaudeR) | provider fork 的程式碼來源，MIT。fork 的探索檔發布與會話綁定修補已於 2026-09-07 以 [PR #30](https://github.com/IMNMV/ClaudeR/pull/30) 合併回上游。致謝見 [NOTICE](NOTICE) |
| [isubirana/compareGroups](https://github.com/isubirana/compareGroups) | `comparegroups-guide` 的 R 依賴：要求 compareGroups 4.10.2 以上，呼叫 `compareGroups()`、`createTable()` 與 `getResults()`。它是 CRAN 套件，缺少時 `check_dependencies.R` 會列出並給出 `install.packages()` 指令；本倉庫不附帶 |
| [posit-dev/mcptools](https://github.com/posit-dev/mcptools) | 同類專案：把 R 會話提供給 MCP 客戶端的 R 套件。未使用其程式碼 |
| [finite-sample/rmcp](https://github.com/finite-sample/rmcp) | 同類專案：帶統計工具的 Python MCP 伺服器。未使用其程式碼 |

三者的共同點：ClaudeR、mcptools 與 rmcp 都是 MCP 伺服器，讓 Claude Code、Codex 等 agent 執行 R 程式碼並讀取結果；ClaudeR 與 mcptools 在使用者已開啟的 R 會話裡執行，agent 看到的資料與物件與使用者相同；三者皆為 MIT 授權，近一個月內都有提交。

| | 本專案（搭配 lzhs1995/ClaudeR） | IMNMV/ClaudeR | posit-dev/mcptools | finite-sample/rmcp |
| --- | --- | --- | --- | --- |
| 授權 | MIT | MIT（`LICENSE.md`） | MIT + file LICENSE | MIT |
| GitHub stars（2026-12-08） | 0（fork：0） | 381 | 208 | 218 |
| 預設分支最近提交 | 本倉庫 | 2026-11-19 | 2026-12-04 | 2026-11-30 |
| 安裝 | 從已審查的 checkout 執行 `install.sh`／`install.ps1`，搭配固定的 provider 配對 | `devtools::install_github("IMNMV/ClaudeR")`；bridge 用 `uvx clauder-mcp` | 從 CRAN `install.packages("mcptools")` | `pip install rmcp` |
| R 程式碼在哪裡執行 | 已啟動 ClaudeR addin 的 RStudio 會話；非同步工作在 `callr::r_bg()` 程序 | 已啟動 ClaudeR 的 RStudio、Positron 或終端機 R 會話；非同步工作在 `callr` 程序 | 呼叫過 `mcp_session()` 的 R 會話 | 每次呼叫啟動新的 `R --slave --no-restore --file=…` 程序 |
| agent 如何找到會話 | `~/.claude_r_sessions/` 內含連接埠與 token 的探索檔 | 與本專案相同 | 每位使用者的 IPC socket（nanonext） | 不需要：沒有常駐會話 |
| 本倉庫測試的版本 | ClaudeR `0.16.6.9001`／`clauder-mcp` `0.16.6.post1` | 上游已到 R `0.16.7` | 未測試 | 未測試 |

本專案多出的部分：拒絕未固定的 ClaudeR 來源；技能寫出輸出時附 manifest、校驗檔與雜湊，再重開核對；資源、fan-out 合併與完成判斷的檢查關卡；HTTP 連線、獨立 MCP stdio 客戶端與 agent 原生工具呼叫分開驗證。英文版 [Validation](README.md#validation) 保留舊版在 macOS 的真實 RStudio 工作流程與 Windows 安裝檢查紀錄；0.7.0 候選版的驗收仍為 **PENDING**。

不足之處：落後上游 ClaudeR（0.16.6.9001 對 0.16.7）且依賴 fork；fork 的 `clauder-mcp` 未發布到 PyPI；工作台只說明並測試 RStudio，未測 Positron 或終端機 R；0.7.0 候選版尚未發布。

來源（2026-12-08 讀取）：[IMNMV/ClaudeR](https://github.com/IMNMV/ClaudeR#readme) 的 README、LICENSE、DESCRIPTION 與原始碼（`R/ui.R`、`clauder-mcp/src/clauder_mcp/server.py`），[posit-dev/mcptools](https://github.com/posit-dev/mcptools#readme)（`R/server.R`、`R/session.R`），[finite-sample/rmcp](https://github.com/finite-sample/rmcp#readme)（`rmcp/r_integration.py`），[isubirana/compareGroups](https://github.com/isubirana/compareGroups)（`DESCRIPTION`），以及各倉庫的 GitHub 資料。星數會隨時間變動。

## 選擇技能

| 技能與實際入口 | 適用工作 | 主要界線 |
|---|---|---|
| [clauder-rstudio-workbench](skills/clauder-rstudio-workbench/SKILL.md) | 綁定 RStudio、檢查工具、追蹤非同步任務與平行 worker、核對輸出 | 安裝成功、HTTP 可用、獨立 MCP stdio 與 agent 原生呼叫須分別驗證 |
| [comparegroups-guide](skills/comparegroups-guide/SKILL.md) | 使用 compareGroups 建立描述性統計、樣本流失分析與三線表，保留數值、RDS 和驗證紀錄 | 先確認標籤、缺失值、分析單位與重複觀測；DOCX 是展示，原始數值另存 |
| [cmaverse-paired-mval](skills/cmaverse-paired-mval/SKILL.md) | 成對 M=0/M=1 bootstrap、四分解、worker 合約與結果核驗 | 成對重抽樣的實作一致性不代表因果識別成立；新資料與規格須另行確認 |
| [mplusautomation-guide](skills/mplusautomation-guide/SKILL.md) | 透過 MplusAutomation 驅動 Mplus 模型、批次執行、診斷與表格整理 | 須有相容且合法授權的 Mplus；模型家族的實作與驗證範圍以技能登錄表為準 |

此表反映目前 0.7.0 候選原始碼的四項技能。歷史固定版 `v0.6.7` 包含 workbench、CMAverse 與 compareGroups 三項；`mplusautomation-guide` 是後續加入的內容。使用已審查且包含四項技能的候選提交，不把舊版安裝視為已安裝全部新技能。

## 安裝與版本

Windows 使用 `install.ps1`；macOS 和 Linux 使用 `install.sh`。準備 Git、R、RStudio、Python 與 uv；本次隔離候選安裝的版本及選項見[0.7.0 升級指南](docs/UPGRADE_0.7.0.zh-TW.md)。Linux 的 RStudio／addin 仍須能在目標使用者的工作階段運行。

目前候選配套由 [runtime-compatibility.json](runtime-compatibility.json) 指定。以下僅保留歷史固定版 `v0.6.7` 與 ClaudeR `v0.14.1.9002-lzhs.1` 的安裝示例，**不會執行 0.7.0 升級**。候選指南不要求尚未發布的 tag 或下載連結。所有目的目錄必須尚不存在；保留已有研究會話和未提交工作樹。

### macOS／Linux：歷史 0.6.7 安裝

```bash
git clone --branch v0.14.1.9002-lzhs.1 --single-branch https://github.com/lzhs1995/ClaudeR.git "$HOME/projects/ClaudeR-v0.14.1.9002-lzhs.1"
git clone --branch v0.6.7 --single-branch https://github.com/lzhs1995/clauder-rstudio-workbench.git "$HOME/projects/clauder-rstudio-workbench-v0.6.7"
cd "$HOME/projects/clauder-rstudio-workbench-v0.6.7"
./install.sh --clauder-dir "$HOME/projects/ClaudeR-v0.14.1.9002-lzhs.1" --configure-codex --sync-agents-skill --backup-retention 0
"$HOME/.local/bin/clauder-workbench" doctor --expect-client codex --check-toml-parse
```

可先在安裝命令末尾加上 `--dry-run` 檢查計畫。Claude Code 或 Copilot 的設定選項分別為 `--configure-claude`、`--configure-copilot`；只選需要設定的客戶端。

### Windows PowerShell：歷史 0.6.7 安裝

```powershell
git clone --branch v0.6.7 --single-branch https://github.com/lzhs1995/clauder-rstudio-workbench.git "$env:USERPROFILE\projects\clauder-rstudio-workbench-v0.6.7"
cd "$env:USERPROFILE\projects\clauder-rstudio-workbench-v0.6.7"
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigureCodex -SyncAgentsSkill
& "$env:USERPROFILE\bin\clauder-workbench.cmd" doctor
```

可先加 `-DryRun`。其他客戶端選項為 `-ConfigureClaudeCode`、`-ConfigureCopilot`；目前沒有對所有 agent 通用的自動設定承諾。安裝器只有在指定 configure 選項時才修改對應 MCP 設定。

## 讓 agent 使用

每個 `SKILL.md` 都可直接閱讀，相關檔案以相對路徑連結。具備檔案讀取與所需命令／MCP 能力的 agent 可以依照操作，但自動發現技能、`$技能名稱` 語法與原生工具名稱取決於客戶端。

- Codex：可使用安裝器管理的技能目錄與 MCP 設定；例如 `$clauder-rstudio-workbench 連接 RStudio`。
- Claude Code／GitHub Copilot CLI：安裝器提供對應 MCP 設定；若未自動發現技能，請明確指定要讀取的 `SKILL.md`。
- 其他 agent：從原始碼或共用技能目錄讀取完整技能及相對檔案，依該客戶端支援的機制設定 MCP，並實測呼叫。共用目錄不保證所有客戶端都會掃描。

可直接交給 agent 的指令：

```text
讀取此 checkout 的 skills/clauder-rstudio-workbench/SKILL.md，選定實際 RStudio 會話，依技能執行連線與證據檢查。保留既有研究物件；非同步工作沿原 job ID 查詢，不因暫時連線失敗重送。
```

只有新建且尚未啟動 addin 的 RStudio 會話才需要執行：

```r
library(ClaudeR)
claudeAddin()
```

`doctor` 通過不是當前 agent 原生工具驗收。正式原生工作須依核心技能取得真實 `list_sessions → execute_r → execute_r_async → get_async_result` 證據；設定檔、HTTP、獨立 stdio 與原生工具的結果不可互相冒充。不要為更新磁碟上的版本而中斷健康的研究會話。

## 研究資料與公開程式

公開技能與程式使用可移植路徑、合成範例和合約模板。本機帳號憑據、認證 token、個體研究資料與私人執行紀錄應留在受控的本機設定或證據目錄。設定路徑可由環境或安裝參數提供；公開文件不需要內嵌秘密才能讓 agent 使用。

三線表仍需視覺檢查；長工作須保留進度和原 job ID；正式結果須能追溯至輸出與驗證紀錄。工具驗證不取代研究設計、模型假設或投稿規範的實質判斷。

## 更新紀錄

| 版本 | 改動 | 發布日期 |
| --- | --- | --- |
| main（0.7.0 候選） | 對應 ClaudeR 0.16.5，新增隔離式 `paired_release` 驗證/切換/回滾、MplusAutomation 並行佇列准入與更新的 APIM 原生回執。 | 未發布 |
| [mplusautomation-apim-20261016](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/mplusautomation-apim-20261016) | `mplusautomation-guide` 新增可執行的 APIM、中介、調節與 b 路徑條件中介工作流。 | 2026-10-16 |
| [0.6.7](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.7) | 實證追溯檢查器支援複合結果鍵與完整預期列驗證；釐清快取後處理與重估邊界。 | 2026-09-27 |
| [0.6.6](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.6) | 修正 Codex SessionStart hook JSON 輸出與 Python 3.10 TOML 解析回退。 | 2026-09-24 |
| [0.6.3](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.3) | 三系統 fail-closed 連線啟動契約與可操作故障碼。 | 2026-09-11 |
| [0.6.2](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.2) | Windows、macOS 與 Linux 跨平台執行契約與 268 項 Python 測試。 | 2026-09-11 |
| [0.6.1](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.1) | `compareGroups` 樣本數與數值校驗修正、真三線 DOCX 框線與 ClaudeR v0.14.1.9002-lzhs.1 配套。 | 2026-09-07 |
| [0.6.0](https://github.com/lzhs1995/clauder-rstudio-workbench/releases/tag/v0.6.0) | `comparegroups-guide` table-spec 1.1，支援決定性變體、依序批次執行與流失推導。 | 2026-09-05 |

完整紀錄見 [CHANGELOG.md](CHANGELOG.md)（英文）與 [Releases](https://github.com/lzhs1995/clauder-rstudio-workbench/releases)。

## 引用

如果 clauder-rstudio-workbench 對已發表的研究有幫助，請引用：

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

GitHub 儲存庫側欄的「Cite this repository」按鈕會根據 [CITATION.cff](CITATION.cff) 給出相同的 APA 與 BibTeX 條目。

## Star 歷史

[![Star History Chart](https://api.star-history.com/svg?repos=lzhs1995/clauder-rstudio-workbench&type=Date)](https://star-history.com/#lzhs1995/clauder-rstudio-workbench&Date)

## 延伸閱讀

- [英文完整 README：安裝、操作、驗證與故障排除](README.md)
- [ClaudeR 架構與操作指南（簡體中文）](docs/ClaudeR_架构说明与clauder-rstudio-workbench使用指南.md)
- [教程審查與技能設計紀錄（簡體中文）](docs/ClaudeR_教程审查与SKILL设计建议.md)
- [版本紀錄](CHANGELOG.md) · [配套執行環境](runtime-compatibility.json) · [MIT 授權](LICENSE)
