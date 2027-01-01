# mac-disk-space

磁碟快滿時，量出空間去哪了、哪些能清、清了能拿回多少。

與 [`mac-dropbox-fix`](https://github.com/MacHelpdesk/mac-dropbox-fix)、[`mac-timemachine-fix`](https://github.com/MacHelpdesk/mac-timemachine-fix) 同一個系列：先量測，再判讀，最後才動手。

> **狀態：v0.8.0。** `build-clear.sh` 找編譯產物在一台 Mac 上實跑過，只讀；還沒有由這個 skill 刪除過。 確認與回報照 [Foresay](https://github.com/kiki830621/foresay)：收不回的動作先列固定的確認格式，做完回報實際結果與復原方式；這套格式還沒有實跑過。 `snapshot-clear` skill 還沒有從頭到尾實跑過，它用的刪除指令手動看過兩次（macOS 27.4）。 `probe` 在實機上跑過三次，`sizes` 五次（最近一次是 0.8.0 發布前，macOS 27.4）；`online-only` 的機制在 iCloud 雲碟與 Dropbox 各實測一個測試檔。`disk-space-measure` agent 實跑三次，仍是未驗證（權限提示的次數沒有量到）。知識庫每一筆都是 `unverified`，候選清單裡的清理指令沒有由這個 skill 在實機上執行過。見〈驗證到哪裡〉。

## 它解決什麼

磁碟快滿時，直覺的量法常常互相誤導：

| 你看到的 | 實際上 |
|---|---|
| `du` 量到某個快取幾百 GB，清了 `df` 卻幾乎沒變 | APFS 用 clone 讓快取與其他檔案共用磁碟區塊，刪一邊不一定釋放 |
| 刪了大檔，空間沒有回來 | 時光機的本機快照還保留著那些檔案 |
| `df` 與 `du` 加起來對不上 | 記憶體交換檔在同一個容器的另一個卷，兩者都看不到 |
| 雲端資料夾很大，想刪掉本機那份 | 本機刪除會同步刪除雲端；只能改成僅線上 |

**候選清單只決定「要量哪裡」，不決定「可以刪」。** 每個位置刪了會失去什麼都寫在那一列，由你逐列決定。

範圍是封閉的：Mac 內建磁碟的空間。外接碟、網路磁碟、備份碟都不處理（時光機的問題見 `mac-timemachine-fix`）。

## 八個部分

| 部分 | 位置 | 做什麼 |
|---|---|---|
| skill | `/mac-disk-space:disk-space` | 派 agent 量測 → 核對列數 → 逐項判定表 → 只做你點名的列，前後各量一次 `df` → 寫紀錄 |
| skill | `/mac-disk-space:snapshot-clear` | 只處理時光機本機快照：量數量 → 說明會失去什麼並問一次 → 刪除 → 量到空間不再增加。也回答「有沒有容量上限」（沒有可以設的） |
| agent | `mac-disk-space:disk-space-measure` | 由 skill 派出，跑唯讀的量測指令、對照知識庫，交回逐項的報告。不清理、不寫檔；不是給你直接呼叫的入口 |
| 知識庫 | `plugin/data/problems.json` | 每種情況的症狀、訊號、原因、解法、驗證到哪裡，以及任何情況都不做的事 |
| 候選清單 | `plugin/data/candidates.tsv` | 要量的位置，四欄：路徑、種類、清理指令、理由。`personal`、`cloud-sync`、`system` 沒有指令 |
| 腳本 | `plugin/scripts/disk-space.sh` | 量測、比對；`online-only` 是它唯一會改動東西的子命令 |
| 編譯產物清單 | `plugin/data/build-folders.tsv` | 去哪裡找、找哪些資料夾、旁邊必須有什麼檔案才算 |
| 腳本 | `plugin/scripts/build-clear.sh` | 找出可以重建的編譯產物，分三組；`delete` 只刪你同意的那一組 |

## 腳本

```bash
disk-space.sh probe             # signal=value，一行一個；不到一秒
disk-space.sh sizes 5           # 候選位置的大小（GB），量完一列印一列，最多 5 分鐘；沒量到的標 not-measured
disk-space.sh sizes 1 '<萬用字元>'  # 清單上一個萬用字元底下的每一個資料夾，一個一列
disk-space.sh match             # 比對到的已知情況；結束碼 3 是沒有比對到
disk-space.sh show <id>         # 一種情況的完整內容
disk-space.sh validate          # 檢查知識庫與候選清單（含你自己的追加）
disk-space.sh acts-on PATH      # 那一列的清理指令實際會動到哪個資料夾（問工具自己，不執行清理）
disk-space.sh candidates [PATH] # 候選清單的每一行；給了 PATH 只印展開後等於 PATH 的那幾行，沒有就結束碼 3
disk-space.sh online-only PATH  # 把 PATH 底下已下載的檔案改成僅線上（只限 iCloud 雲碟與 Dropbox）

build-clear.sh scan [DAYS]      # 找編譯產物（只讀），每一組寫一個計畫檔；預設保留 7 天內變更過的
build-clear.sh show PLAN        # 計畫檔裡的每一個資料夾，由大到小
build-clear.sh delete PLAN      # 刪除那一組；刪每一個之前重新檢查一次
```

### 編譯產物

散在各個專案裡的 `.build`、`DerivedData`（`build` 組）、`.lake`（`lean` 組）、`node_modules`（`node` 組）。只找 `~/Developer` 與 `~/.claude/jobs`，三組分開同意。下面任何一項成立，或查不出來，就保留：

- 7 天內變更過；有程式正在用；有捷徑或設定檔指到裡面
- 旁邊沒有專案檔；git 有追蹤裡面的檔案，或 git 沒有忽略它
- 裡面的套件有還沒 commit、還沒推上去的改動
- 裡面有打包好的成品；在雲端同步資料夾或封存資料夾裡
- 屬於還沒結束的 Claude Code 背景工作

腳本分不出你有沒有把自己的結果放在這些資料夾裡，所以刪之前先看 `show`。

`probe` 輸出的範例（數字是虛構的）：

```
container_free_pct=4
container_free_gb=40
volume_used_gb_Data=900
volume_used_gb_VM=40
purgeable_gb=120
local_snapshots=2
swap_used_gb=38
probe_result=ok
```

`purgeable_gb` 是系統可以從可清除資料拿回的總量，包含本機快照與其他可清除的資料，不是只有快照；快照單獨佔多少量不出來。

不解析會隨系統語言改變的文字：容量讀 `diskutil … -plist` 與系統的容量值，快照只認 `YYYY-MM-DD-HHMMSS` 格式的名稱。

## 這個 repo 只放方法與工具

你的量測紀錄與個人設定放在 `~/.config/mac-disk-space/`，不放在這個 repo 裡：

```
~/.config/mac-disk-space/
├── candidates.local.tsv   # 你自己要量的位置（選用，格式同 candidates.tsv）
├── build-folders.local.tsv # 編譯產物還要去哪裡找、哪些不要動（選用，格式同 build-folders.tsv）
├── problems.local.json    # 你自己的條目（選用）
└── records/               # 每次處理的紀錄
```

## 驗證到哪裡

| 行為 | 狀態 |
|---|---|
| `probe` 讀出容器各卷、可清除量、本機快照、swap | 已實測一次（macOS 27.3，2026-11-22），不到一秒；可用空間與 `df` 一致 |
| `purgeable_gb` 的量法 | 已實測一次；它包含哪些資料沒有逐項驗證 |
| `sizes` 的時間上限與 `not-measured` | 已實測五次。0.8.0 發布前（macOS 27.4，2027-01-01，電腦很忙時）清單加長後印出 29 列，其中 8 列 `not-measured`，整次的 300 秒剛好用完；之後拿掉其中一個量不完的位置，還沒有重跑。0.5.0（macOS 27.4，2026-12-31）印出 15 列，約 3 分鐘，其中 5 列 `not-measured`；三個 Google Drive 資料夾合成一列。另外用 230 個測試資料夾量過一次，合成一列。兩百多個真的音源庫合起來能不能在 60 秒內量完，沒有試過。0.2.2（macOS 27.4）印出 45 列，其中 5 列 `not-measured`；中途被停下時保留已量完的列，沒有在實機試過。0.2.0（macOS 27.3）那次印出 58 列，其中 4 列 `not-measured`。0.1.0 那次整次 300 秒用完：萬用字元 `/Users/Shared/* Library` 在那台 Mac 上展開成兩百多個資料夾、每個一列，大部分沒量到；一個很大的套件快取超過 60 秒。0.5.0 起一個萬用字元合成一列、最後量（MacHelpdesk/mac-disk-space#1） |
| `online-only` 的機制（`evictUbiquitousItemAtURL`） | iCloud 雲碟、Dropbox 各實測一個測試檔：1 秒內變成僅線上，再讀一次內容完整。子命令本身只在 `tests/test_online_only.sh` 驗過 |
| `build-clear.sh` 找出並刪除編譯產物 | `scan` 在 macOS 27.4 實跑過（2027-01-01）。早期版本完整跑過兩次：約 3400 個資料夾，775 個符合條件，量到約 620 GB，要 9 到 15 分鐘。審查後條件變嚴，加嚴的版本在電腦很忙時跑了約半小時、檢查到八成就停下來：295 個符合條件，110 個因為裡面的套件有查不到遠端的 commit 而保留；抽查的三個其實都在 GitHub 上，之後改成也問 SwiftPM 自己的快取。改完的版本還沒有在實機完整跑過。保留的裡面約 1900 個旁邊沒有專案檔，多數是另一種用途、剛好也叫 `.build` 的資料夾。`delete` 只在 `tests/test_build_clear.sh` 用假的家目錄驗過，還沒有刪過真的資料夾。複製或搬移過的 `.build` 裡，套件常常讀不出來，會保留。`du` 量到的大小會高估能拿回的量：同一台 Mac 上手動刪 801 個編譯產物，多了約 179 GB |
| 刪除本機快照後可用空間回升 | 手動做過，不是由 skill 執行：刪完後幾分鐘內持續增加。macOS 27.4 上不帶 `sudo` 看過兩次（MacHelpdesk/mac-disk-space#14、#19） |
| 候選清單裡的清理指令 | `container prune` 手動跑過一次（macOS 27.4，container 1.7.1，2027-01-01）：刪掉一個測試容器，映像檔沒有少；不是由 skill 執行。其他指令未驗證 |
| OneDrive 與 Google Drive 的僅線上 | 未驗證 |
| `disk-space-measure` agent（由 skill 派出量測與判讀） | 未驗證：四項裡缺一項。最近一次是 0.2.2 發布前（macOS 27.4，Claude Code 2.1.354，2026-12-22，無頭模式，從 skill 派出），照 transcript 寫。(1) 列數：`sizes` 印出 45 列，其中 5 列 `not-measured`；agent 交回 45 列，核對數字相符，主對話也寫出自己數到 45 列。(2) 指令：agent 跑了 8 個指令（`probe`、`match`、`df -k /`、`sizes 5`、四次 `show`），全部在清單內、一次一個，`sizes 5` 照規定設了 330000 毫秒的逾時，沒有指令失敗。(3) 權限提示：**沒有量到**。這次事先允許了清單上的指令，所以沒有提示；一般互動 session 會跳幾次還不知道。(4) 版本如上。整個 session 約 6 分 45 秒。更早在 0.2.0 跑過兩次（macOS 27.3，Claude Code 2.1.330，2026-11-23）：第一次腳本回 `permission denied`，agent 接著試了清單外的指令，被權限層擋下，又讀了腳本開頭；第二次交回 58 列對 58 列。唯讀界線目前靠工具清單（只有 Bash 與 Read）與定義檔裡的封閉列舉；依 Claude Code 的 hooks 文件，plugin 的 `hooks/hooks.json` 在 subagent 裡也會執行，可以用來限制 agent 的指令，這個 plugin 還沒有用它（MacHelpdesk/mac-disk-space#8），也沒有在實機上測過 |
| 其他 macOS 版本 | 未驗證。讀不到的訊號不會出現，也不會被當成比對到 |

## 開發

```bash
for t in tests/test_*.sh; do /bin/bash "$t"; done
/bin/bash scripts/check-privacy.sh
```

測試用合成的 plist 與替身指令（`tests/fixtures/`、`tests/stubs/`），不讀這台 Mac 的磁碟、快照與雲端。腳本維持 macOS 內建 `/bin/bash` 3.2 相容，不用 `timeout`、`jq`、`python3`。

## License

MIT
