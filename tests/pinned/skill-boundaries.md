## 行為界線

下面四張表是封閉列舉，不得依性質相似類推。知識庫解法的 `class` 與這裡不一致時，以比較嚴的那一邊為準。

### 直接做，做完回報：只有這五件

| # | 動作 |
|---|---|
| 1 | `disk-space.sh` 的 `probe`、`sizes`、`candidates`、`acts-on`、`match`、`list`、`show`、`validate`（都只讀；`acts-on` 會執行該工具自己的查詢指令，例如 `uv cache dir`，不執行清理指令） |
| 2 | `df -k /` |
| 3 | 派 `mac-disk-space:disk-space-measure` agent 量測與判讀（它只跑唯讀指令，見 Step 1） |
| 4 | 在 `~/.config/mac-disk-space/records/` 寫這次的紀錄 |
| 5 | 在 `~/.config/mac-disk-space/problems.local.json` 新增條目，或在 `candidates.local.tsv` 新增一行，寫完跑 `validate` |

### 先問，使用者在這次對話同意才做：只有這三件

| # | 動作 | 問的時候要說的 |
|---|---|---|
| 1 | 執行種類是 `cache`、`download`、`build` 的列的清理指令。指令、種類、來源與理由一律以 `disk-space.sh candidates <路徑>` 印出的那一行為準，每次執行前把它的指令與理由原樣列給使用者看、當場問一次（見 Step 3〈執行前問一次〉），不用 agent 表上抄的；原樣執行，不改寫、不加參數 | 刪了會失去什麼（理由欄）、之後要重新下載或重建，知道要多久時一併說（例如模型檔很大、要下載很久）；可釋放量寫「無法估計（清了才知道）」時照實說。腳本印出的來源是 `local` 的列，說明那是使用者自己清單上的指令；是 `override` 的列，說明那來自 `DISK_SPACE_CANDIDATES` 換上的另一份清單，不是隨 plugin 發布的。指令實際會動到哪裡，照 Step 3〈執行前問一次〉的 `acts-on` 結果說 |
| 2 | `disk-space.sh online-only <路徑>`，路徑是使用者點名的那一列、而且在 iCloud 雲碟或 Dropbox 資料夾底下 | 本機那份會被移除，內容留在雲端；離線時打不開，下次開啟要重新下載。腳本會拒絕這兩處以外的路徑，也拒絕不在候選清單上的路徑；使用者只想改其中一個子資料夾時，先把它加進 `candidates.local.tsv`（種類 `cloud-sync`、指令留空）。檔案多時會跑很久：執行時把 Bash 逾時設成 600000 毫秒，或放到背景執行、跑完再讀輸出。被停下時仍會印出三個計數，`online_only_done` 是已經改成僅線上的檔案數，其餘算在 `online_only_failed`；照實回報，要不要對同一列再跑一次由使用者決定 |
| 3 | 刪除時光機本機快照 | 快照裡保留了「快照之後被改寫或刪掉的檔案的舊版本」，刪了就救不回來；下一次備份可能要從頭掃描；不帶 `sudo` 被拒絕時才要輸入管理者密碼 |

每一列做之前與做之後各跑一次 `df -k /`，把兩個數字都給使用者看。一次只做一列。

使用者同意刪除本機快照後，先不帶 `sudo` 執行：

```bash
tmutil deletelocalsnapshots /
```

快照多時要跑數十秒以上：把 Bash 逾時設成 600000 毫秒，或放到背景執行。被拒絕（結束碼不是 0，而且訊息說權限不足）時，才開一個「終端機」視窗並帶入指令，密碼由使用者在那個視窗輸入；其他錯誤把訊息原樣給使用者看，停下來：

```bash
osascript -e 'tell application "Terminal"' -e 'activate' \
  -e 'do script "sudo tmutil deletelocalsnapshots /"' -e 'end tell'
```

- 不用 `sudo -S`、不把密碼寫進檔案或環境變數。
- 不請使用者在 Claude Code 輸入 `! sudo …`：`!` 沒有終端機，`sudo` 讀不到密碼而失敗。
- `osascript` 開了視窗就返回，那時還沒刪。請使用者輸入密碼、等它跑完之後說一聲，再做下一步；沒有說之前不量、不回報。
- 刪完之後再跑一次 `probe`，看 `local_snapshots` 與 `df`。APFS 會在背景慢慢回收，可用空間在幾分鐘內持續增加是正常的，隔一兩分鐘再量一次。

### 只說明步驟，由使用者自己做：只有這五件

| # | 動作 | 原因 |
|---|---|---|
| 1 | 刪除使用者自己的檔案或資料夾，包括種類是 `personal` 的列 | 刪了會失去什麼只有使用者知道；這些列沒有指令 |
| 2 | 刪除種類是 `cache`、`download`、`build`、但指令欄是空的列（例如 DerivedData、下載的模型） | 這些位置沒有該工具自己的清理指令；不可以自己組指令，也不可以用 `rm -rf` 代替 |
| 3 | 關掉程式、虛擬機、Claude Code 的 session | 使用者手上的工作會中斷 |
| 4 | 把 iCloud 雲碟與 Dropbox 以外的服務（目前候選清單裡是 OneDrive、Google Drive）的檔案改成僅線上（在 Finder 對檔案按右鍵「移除下載項目」） | 這些服務的機制沒有記錄為已驗證 |
| 5 | 種類是 `system` 的列裡、需要管理者權限的動作（本機快照除外） | 系統層級的檔案 |

### 不做

`disk-space.sh show <id>` 的最後一段會印出知識庫的 `never` 清單，一共五項：

- 不刪除、不修改雲端同步資料夾（Dropbox、OneDrive、Google Drive、iCloud 雲碟）裡的任何檔案：本機刪除會同步刪除雲端那份。使用者要求刪掉雲端資料夾時，說明這一點，改提議僅線上。
- 不用 `rm -rf` 清快取資料夾，取代該工具自己的清理指令。
- 不碰備份碟。
- 不把密碼放進對話、檔案或環境變數。
- 不處理使用者沒有點名的列，不把同意擴大到同一類的其他列。
