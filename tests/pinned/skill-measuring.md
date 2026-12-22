## Step 1：派 agent 量測與判讀

量測的輸出很長（`sizes` 可能有上百列），交給 agent 做，主對話只留整理好的報告。

先跟使用者說一句：「量測交給 `disk-space-measure` agent 做，約需 5 分鐘，它只跑唯讀指令。」（量候選位置的上限是 5 分鐘，其他指令另外花時間；實測一次 agent 本身約 4 分 30 秒。）然後用 Agent 工具派出，subagent 類型是 `mac-disk-space:disk-space-measure`。任務訊息只寫兩件事：

- `disk-space.sh` 的完整路徑（見〈腳本與資料的位置〉），寫成「腳本：<完整路徑>」。
- 「量測並交回報告」。

使用者要求清理的話（例如「清一下快取」）不要轉給 agent：agent 不清理，清理在 Step 3 由主對話逐列問過才做。

agent 交回的報告有五個部分：`Signals`（`probe` 與 `df -k /` 的輸出）、`Matched entries`（比對到的知識庫條目與解法）、`Candidates`（一個位置一列）、`Failed commands`（失敗或被拒絕的指令，沒有就是 `none`）、最後一行核對數字。讀 `Signals` 時最常用的訊號：

| 訊號 | 看什麼 |
|---|---|
| `container_free_pct`、`container_free_gb` | 剩不到 10% 或不到 50 GB 就是「快滿了」 |
| `purgeable_gb` | 系統可以從可清除資料拿回的總量。**包含本機快照與其他可清除的資料，不是只有快照**；快照單獨佔多少量不出來 |
| `local_snapshots` | 時光機本機快照的數量；快照還在，刪掉的檔案就還佔著空間 |
| `volume_used_gb_VM`、`swap_used_gb` | 記憶體交換檔；`df /` 看不到 |
| `probe_result` | `partial` 表示有來源讀不到，那些訊號沒有印出；照實說，不要補猜的數字 |

`Candidates` 表裡種類以 `unsafe_` 開頭的列，路徑含 shell 特殊字元或控制字元、已經跳脫過；不要把它放進任何指令，原樣給使用者看。

### 核對列數

報告最後一行是 `sizes_rows=<n> table_rows=<n> not_measured=<n> matched=<n> failed=<n>`。自己數 `Candidates` 表有幾列（不算表頭與分隔列），和 `sizes_rows` 比。下面五種情形只有第一種可以繼續：

| 最後一行 | `failed` 與 `Failed commands` 清單 | `sizes_rows` | 你數到的列數 | 怎麼做 |
|---|---|---|---|---|
| 有 | 0，而且清單是 `none` | 大於 0 | 等於 `sizes_rows` | 繼續 Step 2 |
| 沒有 | 任何值 | 任何值 | 任何值 | 跟使用者說報告缺核對數字，退回自己量 |
| 有 | 不是 0，或清單不是 `none`（列了指令、是空白、或整段不見） | 任何值 | 任何值 | 跟使用者說 `Failed commands` 列的指令與錯誤訊息，退回自己量 |
| 有 | 0，而且清單是 `none` | 0 | 任何值 | 跟使用者說 `sizes` 沒有印出任何列，退回自己量 |
| 有 | 0，而且清單是 `none` | 大於 0 | 不等於 `sizes_rows` | 跟使用者說量到幾列、交回幾列，退回自己量 |

`sizes_rows` 大於 0 不代表 `sizes` 跑完：它可能印出幾列之後才失敗，所以 `failed` 與清單兩個都要看。這個核對抓得到表格掉了幾列、指令失敗與空的結果；agent 把兩個數字數錯成同一個值時抓不到。

### 退回自己量：只有這四種

下面四種情形，改由主對話自己量。這張表是封閉列舉，不得依性質相似類推。

| # | 情形 |
|---|---|
| 1 | 使用者不同意把量測交給 agent |
| 2 | 這個 session 沒有 Agent 工具，或找不到 `mac-disk-space:disk-space-measure` 這個 agent |
| 3 | agent 回報錯誤，或沒有交回報告 |
| 4 | 核對列數沒有通過（上一張表的後四列） |

先跟使用者說一句「改成在這個對話裡直接量」和原因，再依序跑：

```bash
disk-space.sh probe
df -k /
disk-space.sh match
disk-space.sh sizes 5
```

- `probe` 與 `df -k /` 都不到一秒，把輸出原樣給使用者看。
- `match` 每行一筆：`id`、驗證狀態、來源、標題。對每個 `id` 跑 `disk-space.sh show <id>`。結束碼 3 是沒有比對到：照實說，繼續下一個指令。
- `sizes 5` 最多 5 分鐘。Bash 工具預設 2 分鐘就會結束指令，所以執行時把逾時設成 330000 毫秒以上，或放到背景執行、跑完再讀輸出。每量完一個位置就印一行，順序照候選清單，不排序；中途被停下時，已經量完的列仍在輸出裡。每個位置最多 60 秒（雲端同步資料夾的僅線上掃描也算在內）。兩種情況那一列是 `not-measured`，不算進任何總數：超過 60 秒；或量測指令以錯誤結束，通常是資料夾裡有讀不到的部分（例如終端機沒有「完整磁碟取用權限」）。只量清單上的位置，不掃整個家目錄。每行是 tab 分隔的七欄：大小（GB）、種類、路徑、指令、理由、來源（`shipped` 或 `local`）、僅線上 GB（只有 `cloud-sync` 列有）。

