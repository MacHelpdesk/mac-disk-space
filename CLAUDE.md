<!-- SPECTRA:START v1.3.0 -->

# Spectra Instructions

This project uses Spectra for Spec-Driven Development(SDD). Specs live in `docs/spectra/specs/`, change proposals in `docs/spectra/changes/`.

## Skills

Each `/spectra-*` skill carries its own trigger description; these are the groups:

- Shape and plan → `/spectra-discuss`, `/spectra-propose`
- Continue tasks for an identified change → `/spectra-apply`
- Update requirements or plans for an identified change → `/spectra-ingest`
- Quality gate → `/spectra-verify`, `/spectra-review`, `/spectra-analyze`, `/spectra-audit`, `/spectra-drift`, `/spectra-debug`
- Finish → `/spectra-archive`, `/spectra-commit`

Explicit skill invocation takes precedence. Apply existing authorization within its unchanged scope.

## Workflow

discuss? → propose → apply ⇄ ingest → verify / review → archive

- `discuss` is optional — skip if requirements are clear
- Requirements change mid-work? Plan mode → `ingest` → resume `apply`

## Parked Changes

Changes can be parked（暫存）— temporarily moved out of `docs/spectra/changes/`. Parked changes won't appear in `spectra list` but can be found with `spectra list --parked`. To restore: `spectra unpark <name>`. The `/spectra-apply` and `/spectra-ingest` skills disclose parking and restore when the named operation is already explicitly requested; respect a known refusal, otherwise ask for missing authorization.

<!-- SPECTRA:END -->

# CLAUDE.md

MacHelpdesk 系列的磁碟空間工具。整個系列共用的規則（公開 repo 不寫任何人的環境、只寫實測過的行為、會改設定的動作寫明界線、`/bin/bash` 3.2 相容、Git 流程）在 umbrella repo `MacHelpdesk/mac-helpdesk` 的 CLAUDE.md，這裡不重抄。

## 狀態

0.8.0。需求與決定在 MacHelpdesk/mac-helpdesk#9 與 MacHelpdesk/mac-disk-space#1、#3、#17、#19、#24、#25、#27，主規格在 `docs/spectra/specs/`。每週背景量測與通知（#9 的決定 6–8）是之後另一個 change，會重用 `disk-space.sh probe`。

## 這個工具特有的

- **確認與回報照 Foresay（#24）。** 要不要確認看能不能復原，不看大小；會改動東西的動作都走確認，沒有「請求本身就是確認」的動作。確認與回報都要寫「要你自己確認的」，回報寫實際結果與復原方式。新增會改動東西的動作時，〈會改動東西的動作〉、〈先問〉、〈復原方式〉三張表一起加；`tests/test_confirmation.sh` 會檢查。
- **能不能重建逐項判定。** 候選清單只決定「要量哪裡」，不決定「可以刪」。每一項都要說明刪了會失去什麼。
- **雲端同步資料夾（Dropbox、OneDrive、Google Drive、iCloud 雲碟）不屬於可重建。** 本機刪除會同步刪掉雲端；能做的只有改成僅線上，且要先問。
- **可釋放量估不出時照實寫「無法估計」。** APFS clone 與本機快照讓「刪了能拿回多少」常常無法事前得知；清前清後各量一次 `df`。
- **列程序時不印完整指令列**：有些程式把憑證放在參數裡。
- **量測由 `disk-space-measure` agent 做，清理留在主對話。** agent 的指令清單（`plugin/agents/disk-space-measure.md`）與 skill 退路列的子命令必須相同，`tests/test_agent.sh` 會比對；改一邊就要改另一邊。agent 的工具只有 Bash 與 Read，不要加會寫檔的工具。
- **清理一列之前，主對話用 `disk-space.sh candidates <路徑>` 重新取那一列的種類、指令與來源**，不用 agent 表上抄的（MacHelpdesk/mac-disk-space#3）。再用 `acts-on` 問工具指令會動到哪裡（#17）；清單新增有指令的列時，把那個工具的查詢指令加進 `query_for`，`tests/test_targets.sh` 會檢查。
- **一個萬用字元一列。** 符合好幾個資料夾的 `*` 合成一列（合計、第八欄是資料夾數、沒有指令），排在最後量；要處理裡面的東西，先用 `sizes 1 '<萬用字元>'` 列出每一個資料夾（#1）。改 `sizes` 的欄位時，agent 的表頭與 skill 的欄位說明要一起改。
- **`online-only` 是唯一會改動東西的子命令**，只接受 iCloud 雲碟與 Dropbox（spike 1.2 驗證過的兩個）。要加別的服務，先在實機驗證並記錄，再擴充 `online_only_roots`。
- 系統輸入都有 `DISK_SPACE_*` 覆寫，測試用 `tests/fixtures/` 與 `tests/stubs/`，不碰真的磁碟、快照與雲端。
- macOS 沒有 `timeout`，時間上限用 `run_limited` 輪詢；背景工作被結束時 bash 會印提示，只在那兩個呼叫上擋 stderr，不要整段擋（會吞掉候選清單的錯誤回報）。
- 個人紀錄放 `~/.config/mac-disk-space/`，`.gitignore` 已擋相關檔名。
- **Spectra 會把 git 的信箱寫進 `.openspec.yaml`**（`created_by`、`archived_by` 寫成「名字 <信箱>」），而且沒有設定可以關掉。每次 `spectra new change` 或 `spectra archive` 之後，把信箱拿掉、只留名字；`scripts/check-privacy.sh` 會擋下忘了拿掉的（MacHelpdesk/mac-disk-space#9）。封存的檔案在 `archive/` 底下，先跑 `/archive-first:archived-unlock`，改完重新上鎖。
