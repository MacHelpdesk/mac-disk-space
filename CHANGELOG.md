# Changelog

## 0.8.0 — 2027-01-01

編譯產物一組確認一次就能清（MacHelpdesk/mac-disk-space#25）。規格在 Spectra change `idd-25-build-folders`。

- 新腳本 `build-clear.sh`：在 `~/Developer` 與 `~/.claude/jobs` 找 `.build`、`DerivedData`、`.lake`、`node_modules`。`scan` 只讀，`delete` 只刪使用者同意的那一組。
- 三組分開同意：`build`、`lean`、`node`。
- 預設保留 7 天內變更過的。正在使用、git 追蹤、含打包成品、雲端同步、封存、還沒結束的背景工作，以及查不出來的，也都保留。刪每一個之前重新檢查一次。
- skill 會改動東西的動作從三個變成四個，新的這一個同樣先確認。其他地方照舊不用 `rm -rf`。
- 找哪裡、找什麼寫在 `build-folders.tsv`；個人的追加與排除寫在 `~/.config/mac-disk-space/build-folders.local.tsv`。
- 候選清單多 14 個位置：Apple 容器的映像檔、Playwright 瀏覽器、Lean 與 Swift 工具鏈、mathlib 快取、Xcode 封存、iPhone 備份、Logic Pro 與 Muse Hub 音源、Epic Games、Claude Code 與 Codex 的資料、語音備忘錄、Mail。都不帶指令。
- 裡面的套件有還沒 commit、沒推上去的內容時保留，路徑不分大小寫比對，清單或設定讀不到就停下來不刪。

實測範圍：macOS 27.4 上 `scan` 的早期版本完整跑過兩次（約 3400 個資料夾，775 個符合條件，量到約 620 GB，9 到 15 分鐘）；審查後加嚴的版本只跑到八成。`delete` 只在測試用的假家目錄驗過，還沒有刪過真的資料夾。

## 0.7.0 — 2027-01-01

候選清單多四個位置（MacHelpdesk/mac-disk-space#27）。規格在 Spectra change `idd-27-container-candidates`。

- Apple `container` 的停用容器，清理指令是 `container prune`。`acts-on` 查得出它會動到哪個資料夾。理由欄寫明：它刪除所有停用的容器，只留在容器裡的檔案與輸出會消失，能拿回的通常遠少於量到的大小。
- Toontrack 的 Superior Drummer 與 EZdrummer 鼓庫，不帶指令。
- Claude Code 背景工作的資料夾，種類 `personal`，不帶指令。

實測範圍：`container prune` 在 macOS 27.4 手動跑過一次，只有一個測試容器。另一次逐一刪除 16 個停用容器時，量到 77 GB，可用空間多約 23 GB。還沒有由 skill 執行過。

## 0.6.0 — 2027-01-01

清理的確認與回報照 Foresay（MacHelpdesk/mac-disk-space#24），與 mac-icloud-offload、mac-remote-offload 同一套做法。腳本與判定表沒有改。

- `disk-space` 新增〈確認協定〉：要不要確認看能不能復原，不看大小；三個會改動東西的動作（清理指令、改成僅線上、刪除本機快照）都先確認，沒有「請求本身就是確認」的動作。
- 固定的確認格式：要執行什麼、影響範圍、這次不執行的、收不回的部分、要使用者自己確認的。
- 固定的回報格式：實際結果、沒有做的、復原方式、要使用者自己確認的。
- 執行每一個同意的指令之前重查一次，和確認時不同就不執行、重新問。
- 三種要先釐清的情形。
- `snapshot-clear` 補上同一套協定與回報格式；原本的確認格式不變。

實測範圍：只有文字檢查（`tests/test_confirmation.sh`），還沒有照新格式實跑過一次清理。

## 0.5.0 — 2026-12-31

一個萬用字元一列，不再把兩百多個音源庫各列一列（MacHelpdesk/mac-disk-space#1）。規格在 Spectra change `idd-1-one-row-per-wildcard`。

- **行為改變**：`sizes` 對符合好幾個資料夾的 `*` 只印一列：大小是合計，位置是那個萬用字元，沒有指令。新的第八欄是資料夾數，其他列是空的。只符合一個資料夾時照舊，印那個資料夾。
- 有 `*` 的列最後量，不會先用掉整次的 300 秒。一列仍然最多 60 秒，合併的列是全部資料夾合起來 60 秒。
- 新用法 `sizes <GB> '<萬用字元>'`：列出那個萬用字元底下的每一個資料夾，一個一列。skill 在使用者點名合併的列時先跑這個，再請使用者點名一次。
- 合併的列裡有一個資料夾讀不到時，整列是 `not-measured`，不給少算的合計。
- 合併的列裡，同一個上層資料夾底下的資料夾不再各自重複檢查是不是雲端同步：230 個資料夾的檢查從約 20 秒變成不到 1 秒。只在家目錄與 `/Users` 底下這樣做，捷徑、進不去的資料夾等仍逐一檢查。
- 資料夾名稱含換行時，大小不再讀錯（MacHelpdesk/mac-disk-space#18 的第 3 點）。
- `sizes` 拒絕看不懂的參數（結束碼 64）。

實測範圍：macOS 27.4 上 `sizes 5` 跑過一次，另外用 230 個測試資料夾量過。兩百多個真的音源庫沒有試過，skill 的明細流程也還沒有實跑過。

## 0.4.0 — 2026-12-29

清理之前先確認指令會動到哪裡（MacHelpdesk/mac-disk-space#17）。規格在 Spectra change `idd-17-command-targets`。

- 新子命令 `acts-on PATH`：問工具自己（例如 `uv cache dir`）清理指令會動到哪個資料夾，印出 `same`、`elsewhere`、`cloud` 或 `unknown`。只查詢，不清理。skill 執行前依結果說明；`cloud` 不執行。
- 雲端同步的資料夾不論清單怎麼寫，都不會拿到清理指令；`validate` 會指出那一行。捷徑、大小寫不同的寫法、包含雲端資料夾的上層資料夾也算。
- `candidates PATH` 對含 shell 特殊字元的路徑加上 `unsafe_`；用 `DISK_SPACE_CANDIDATES` 換掉的清單，來源標成 `override`，不再是 `shipped`。
- **行為改變**：`online-only` 只接受候選清單上的位置。要處理子資料夾，先加進 `candidates.local.tsv`。
- Homebrew 那一列的理由寫明：指令也會移除已安裝套件的舊版本，不在那個資料夾裡。
- 刪除本機快照先不帶 `sudo`，被拒絕才開終端機視窗（MacHelpdesk/mac-disk-space#14）。

實測範圍：`acts-on` 在 macOS 27.4 對 `uv`、`pip`、`npm`、`brew` 查過一次；清理指令仍然沒有在實機上執行過。

## 0.3.0 — 2026-12-28

新增 skill `snapshot-clear`（MacHelpdesk/mac-disk-space#19）：只處理時光機本機快照，不必先跑整台 Mac 的量測。

- 先量快照數量與可用空間，說明會失去什麼，問一次才刪，刪完量到空間不再增加為止。
- 回答「有沒有容量上限」：`tmutil` 沒有這種設定，`setquota` 只管備份碟。
- 先用不帶 `sudo` 的 `tmutil deletelocalsnapshots /`，被拒絕才開終端機視窗（#14 的觀察）。`disk-space` skill 的文字沒有改。
- `tests/test_snapshot_skill.sh`：刪除一定在〈先問〉、程式碼區塊裡沒有別的會改動東西的 `tmutil` 指令、沒試過的做法標為未驗證。

實測範圍：刪除指令手動看過兩次（macOS 27.4、管理者帳號）；skill 本身還沒有從頭到尾實跑過。

## 0.2.2 — 2026-12-22

PR #5（0.2.0）合併時的 verify 是 FAIL，這一版修掉還在的幾項。規格在 Spectra change `idd-3-fix-agent-verify-findings`、`idd-3-fix2`、`idd-3-fix3`、`idd-3-fix4`、`idd-3-fix5`、`idd-3-fix6` 與 `idd-3-fix7`（MacHelpdesk/mac-disk-space#3）。

### Agent

- 報告多一段 `Failed commands`：失敗或被拒絕的指令與錯誤訊息原樣列出，沒有就寫 `none`；`match` 結束碼 3 不算失敗。`sizes 5` 印出幾列之後才失敗時，那幾列照樣保留。核對數字多一欄 `failed=<n>`，寫成一行文字，不放進程式碼區塊。
- 表格的列數不算表頭與分隔列；`sizes` 沒有印出任何列時不畫表、寫一句說明。`df -k /` 的輸出放在 Signals 之後。
- 表格多一欄「可釋放量」，issue 的 Expected 要求的那一欄：`cloud-sync` 列寫「改成僅線上才拿得回本機那一份」，其他列一律寫「無法估計（清了才知道）」，不填估計的數字。0.2.0 把這一欄留給 skill，沒有記錄這個改動。
- `description` 改寫：只由 `disk-space` skill 派出，使用者要清空間時先用 skill。

### Skill

- 核對列數：`failed` 不是 0、`Failed commands` 列了任何指令、`sizes_rows` 是 0、列數不同、或缺核對數字，都退回自己量。先前 `sizes 5` 失敗時 `sizes_rows=0 table_rows=0` 會被當成相同而繼續。
- 執行清理指令之前，用 `disk-space.sh candidates <路徑>` 取那一列，把腳本印出的指令與理由原樣列給使用者看，當場問一次，只執行同意的那幾個；點名幾列也只問一次。判定表上的指令不拿來執行。查找失敗、或印出的行不能執行時，不執行任何指令。
- 退回自己量時補跑 `df -k /`，和 agent 跑的指令相同。
- 量測的時間改說「約需 5 分鐘」；實測範圍加上 agent 仍是未驗證。

### Scripts

- `disk-space.sh candidates PATH`：只印路徑（`~` 與 `*` 照 `sizes` 的方式展開）等於 PATH 的候選行，沒有就結束碼 3。PATH 是空字串、或參數不只一個（路徑含空白卻沒有加引號）時拒絕，結束碼 64。讀不到清單時結束碼 2，不會說成「不在清單裡」；不需要暫存資料夾。不帶參數時輸出不變。
- `disk-space.sh sizes`：有一份候選清單讀不到時，照樣量其餘位置，但結束碼是 2；先前是 0，不完整的結果會被當成完整。候選清單不再寫成暫存檔，磁碟很滿時不會只剩一部分；那時量不了的位置印成 `not-measured`。

### 規格與測試

- 主規格裡沒有可執行檢查的 18 項 requirement 都補上 Example 或理由成立的 `No executable check:`，帶標記的測試逐格比對 Example（例如核對列數的表、退路與 agent 的指令連參數一起比）。
- `tests/test_rules_pinned.sh`：界線、核對、退路、清理步驟、整份 agent 定義與 agent 的驗證列逐字存在 `tests/pinned/`，改了任何一個字測試就失敗；要改規則時跑 `tests/pin_rules.sh`，差異會出現在 review 裡。

### 文件的更正

- 0.2.0 寫「Claude Code 不提供針對 plugin subagent 的逐指令限制」是錯的：依 Claude Code 的 hooks 文件，plugin 的 `hooks/hooks.json` 在 subagent 裡也會執行。這個 plugin 還沒有用 hook（MacHelpdesk/mac-disk-space#8）。README、SKILL.md 與封存的 design 一起改。
- agent 的驗證列照兩次實跑的紀錄重寫：第一次清單外的 `ls`、`head` 是被權限層擋下、沒有執行，agent 讀了腳本開頭；第二次 `sizes 5` 的逾時是 agent 自己給的；主對話沒有留下自己數列數的紀錄。
- 0.1.0 段改回發布時的文字（十九個位置）；變成二十一個位置記在 0.2.0 段。

### 實測範圍

- 量測與核對在實機上跑過一次（macOS 27.4，無頭模式）：45 列對 45 列，沒有指令失敗。清理指令沒有執行過，agent 仍標為未驗證（權限提示的次數沒有量到）。

## 0.2.1 — 2026-11-23

0.1.0 發布後第二、三輪 spectra-verify 與 spectra-review 找到的問題。規格在 Spectra change `fix-disk-space-stop-and-count`（MacHelpdesk/mac-helpdesk#9）。

### 修正

- `sizes` 每量完一個位置就印一行（照候選清單的順序，不排序），中途被停下時保留已量完的列；收到 TERM 或 INT 時，正在跑的量測一起停（不理會 TERM 的，2 秒後 KILL）。
- `online-only` 只把 `evict.js` 對那個路徑回報 `ok` 的檔案算成完成，其他都算失敗（結束碼 2）；被停下時停掉正在跑的步驟，仍印出三個計數，結束碼 143 或 130。判斷是否已是僅線上改用一次 `find`，不再每個檔案各跑一次 `stat`（2000 個檔案從 14 秒降到 4 秒以內）。`evict.js` 每處理完一個檔案就印出結果。
- 暫存目錄建不起來時（例如磁碟全滿），直接結束並說明原因，結束碼 1，不再回報空的或不完整的結果。

### Skill 與 agent

- `SKILL.md`：判定表依大小排序（`sizes` 不再排序）；退回自己量時 `sizes` 的 Bash 逾時、`not-measured` 的兩種原因；`online-only` 的 Bash 逾時與被停下時輸出的意思；`unsafe_` 列交給使用者；其他雲端服務的寫法改成封閉列舉；「無法估計（清了才知道）」的寫法統一。
- `disk-space-measure`：`sizes 5` 的 Bash 逾時設成 330000 毫秒。

### 測試

- 替身指令的 `sleep` 用每次不同的秒數，別的 session 留下的程序不會被當成這次的。新增：停下的 `du` 不留程序、TERM 與 INT 都保留已量完的列、路徑含 tab、個人條目的 `show`、`online-only` 被停下與重複回報、`Dropbox-*` 接受而相似名稱拒絕、暫存目錄建不起來。`test_probe` 與 `test_cleanup` 不再讀這台 Mac 的磁碟與家目錄。

### 實測範圍

- 0.2.1 的改動只在測試與替身指令上驗證，沒有重跑實機量測。另在 macOS 27.3 唯讀比對過：iCloud 雲碟與 Dropbox 裡，`find -flags +dataless` 與 `stat` 的旗標對同一批檔案的判斷一致。

## 0.2.0 — 2026-11-23

量測交給 subagent。規格在 Spectra change `idd-3-disk-space-measure-agent`（MacHelpdesk/mac-disk-space#3）。

### Agent

- 新增 `mac-disk-space:disk-space-measure`（`plugin/agents/disk-space-measure.md`，model `sonnet`，工具只有 Bash 與 Read）。它只跑五個唯讀指令（`probe`、`match`、`show`、`sizes 5`、`df -k /`），交回固定格式的報告，最後一行是核對數字。不清理、不改設定、不寫檔。
- 唯讀界線靠工具清單與定義檔裡的封閉列舉，這個 plugin 沒有用 hook 強制它。依 Claude Code 的 hooks 文件，plugin 的 `hooks/hooks.json` 在 subagent 裡也會執行，可以用來限制 agent 的指令；追蹤在 MacHelpdesk/mac-disk-space#8。

### Skill

- `disk-space` 的量測、對照知識庫、量候選位置三步合成一步：派 agent，拿回報告後核對列數，再列逐項判定表。任務清單從六項變四項。
- 四種情形退回在主對話直接量（使用者不同意、沒有 Agent 工具、agent 失敗、核對列數沒過），先跟使用者說一句。
- 「直接做」的表從四件變五件，多了派 agent。清理、問使用者、寫紀錄都留在主對話，界線不變。

### 測試

- `tests/test_agent.sh`：定義檔的 frontmatter 與工具清單、指令清單與 `disk-space.sh` 的子命令一致、報告格式、skill 的五件／四種／三種情形，以及 agent 與退路列的子命令相同。

### 修正（第一次實機執行發現）

- `disk-space.sh` 發布時不帶執行權限，直接執行回 `permission denied`（0.1.0 的 skill 也是這樣呼叫）。skill 與 agent 都改成 `/bin/bash <完整路徑> <子命令>`。
- agent 一次 Bash 呼叫只放一個指令；指令失敗時回報、不診斷。

### 實測範圍

- agent 標為未驗證：列數相符、指令都在清單內、版本都已記錄，但互動 session 的權限提示次數沒有量到。細節在 README〈驗證到哪裡〉。

### 規格

- 前一個 change `add-disk-space-measure-and-clean` 封存，四份主規格建立在 `docs/spectra/specs/`。

### 0.1.0 發布後驗證找到的修正（spectra-verify 與 spectra-review）

這些修正隨 0.2.0 發布，0.1.0 不含。0.1.0 在指令欄空白的列上會把理由印進指令欄，請更新。

- 候選清單讀取時，指令欄空白的列不再整欄位移（連續的 tab 不再被合併）。
- `candidates.tsv` 從十九個位置變成二十一個：`~/Library/CloudStorage` 拆成 Dropbox、OneDrive、Google Drive 三列。
- 每次執行只建一個暫存目錄，結束時刪除；先前 `probe` 每次會留下五個。
- 雲端同步資料夾的 `du` 與僅線上掃描共用同一個 60 秒；逾時被停止的掃描不會留在背景。`du` 以非零狀態結束時，那一列是 `not-measured`。
- `online-only` 把 `evict.js` 沒有回報的檔案算成失敗，結束碼 2。
- 時間上限的輪詢前 1 秒改為每 0.1 秒一次。
- 新增規格 `disk-space-online-only`；沒有指令的 cache、download、build 列，刪除交給使用者。

## 0.1.0 — 2026-11-22

第一個可用的版本。規格在 Spectra change `add-disk-space-measure-and-clean`（MacHelpdesk/mac-helpdesk#9）。

### Skill

- `disk-space`：量測 → 對照知識庫 → 量候選位置 → 逐項判定表 → 只做使用者點名的列（前後各量一次 `df`）→ 寫紀錄。界線是四張封閉列舉的表。

### Scripts

- `plugin/scripts/disk-space.sh`：`probe`、`sizes`、`candidates`、`match`、`list`、`show`、`validate` 只讀；`online-only` 只接受 iCloud 雲碟與 Dropbox 底下的路徑。
- `plugin/scripts/kb.js`：取自 mac-timemachine-fix。`capacity.js` 讀可清除量，`evict.js` 把檔案改成僅線上。

### 資料

- `problems.json` 六筆，全部 `unverified`。`candidates.tsv` 十九個位置，四欄（路徑、種類、指令、理由）；`personal`、`cloud-sync`、`system` 沒有指令。

### 實測範圍

- macOS 27.3（2026-11-22）：`probe` 實跑；`online-only` 的機制在 iCloud 雲碟與 Dropbox 各實測一個測試檔；`sizes` 實跑一次（見 README〈驗證到哪裡〉）。清理指令未驗證。

## 0.0.1 — 2026-11-22

骨架。只有 plugin manifest、文件、CI 與檢查腳本，還沒有 skill 或量測腳本。需求與決定見 MacHelpdesk/mac-helpdesk#9。
