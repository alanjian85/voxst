#set page(
  paper: "a4",
  margin: 2.2cm,
  numbering: "1",
)

#set text(
  font: ("Noto Sans CJK TC", "PingFang TC", "Microsoft JhengHei", "Liberation Sans"),
  size: 10.5pt,
  lang: "zh",
)

#set par(leading: 0.7em, justify: true)
#set heading(numbering: "1.1")

#align(center)[
  #text(size: 16pt, weight: "bold")[Voxst：終端機多人 3D 方塊沙盒]
  #v(0.4em)
  第 20 組 簡煦恩（114550017）、張秩嘉（114550095）、毛宥鈞（114550020）
]

#v(1em)

= 簡介

== 專題題目簡介
本專題是一款運行於 ANSI 終端機的多人 3D 方塊沙盒遊戲。我們的設計不依賴圖形視窗或 GPU，而是完全透過 CPU 計算與用 ASCII 字元呈現 3D 場景。玩家可透過鍵盤在世界中移動、轉動視角，並放置或破壞方塊。整體架構採用 Client-Server 模式（同時提供單人本機啟動模式），支援多人同時連線互動、即時聊天與共同建造，並結合 Lua 腳本負責地圖生成與遊戲存檔。

== 成員分工

#table(
  columns: (1fr, 1.2fr, 2.8fr),
  inset: 6pt,
  stroke: 0.5pt,
  [*姓名*], [*學號*], [*負責項目*],
  [簡煦恩], [114550017], [Client 渲染與遊戲邏輯、通訊協定設計、部分 Server],
  [張秩嘉], [114550095], [C Server、狀態同步、簡報],
  [毛宥鈞], [114550020], [初始畫面與介面文字、操作說明、簡報],
)

== 開發與執行環境
- 程式語言：C（主要 Server）、Rust 2024（Client 渲染與邏輯）、Lua 5.4
- 建置工具：GCC 與 liblua5.4（需在編譯參數加上 `-DUSE_LUA`）、Cargo
- 主要 Rust 套件：
  - `crossterm`：終端機鍵盤事件處理與 ANSI Escape Sequence 輸出
  - `glam`：3D 向量運算與線性代數
  - `indexmap`：方塊儲存結構，提升世界存取的演算法效率
  - `mlua`：輔助版 Server 的 Lua API 與直譯器
  - `clap`：command line 參數解析
  - `image`：輔助貼圖轉換工具讀取圖片格式（`texture.rs`）

== 特殊需求
Voxst 執行時不需 GPU 和 GUI，只要終端機支援 24-bit true color 與 ANSI 顏色即可運作。目前已在 Linux 的 Kitty、macOS 上的 iTerm2 與 Ghostty 上測試，其中以 Kitty 的效果最為穩定。我們設計操作按鍵時故意避開了 Shift 與方向鍵，以免部分終端機無法正確辨識。此外，這個專案也可在純 TTY 環境運作（建議搭配 fbterm 或 kmscon 等工具），不過因為不像 Kitty 能直接讀取鍵盤狀態，必須依賴字元輸入，所以遊戲流暢度會稍微下降。

= 研究方法與設計

== Server 與 Client 分工
我們將畫面渲染與世界狀態拆分，由 C Server 負責維護所有方塊變更，以及判定和廣播玩家座標，Client 則採用 Stateful Client 的設計，在本地維護場景與互動狀態並進行圖形運算。協定上使用 TCP 負責同步世界狀態與傳送玩家座標，UDP 負責將 Client 端的鍵盤輸入交給 Server 處理。

1. *Server（主要為 C `server.c`，另附 Rust 輔助版本 `src/bin/server.rs`）*
   - *通訊與多工架構*：主要 Server 以 C 實作，並將 TCP/UDP socket 設為 `O_NONBLOCK`，透過 `select()` 進行 I/O 多工，再將 timeout 設為距離下一個 20 ms tick 的剩餘時間，統一處理新連線與 UDP/TCP 封包和狀態廣播（預設上限 64 名玩家）。另外我們也寫了一份協定與功能完全相同的 Rust 版本（採 thread per connection 與 MPSC 佇列）作為開發對照與輕量測試用。
   - *世界狀態管理*：維護世界邊界（`x, z` 介於 `-32` 至 `31`，`y` 介於 `-8` 至 `23`）內的方塊陣列與玩家狀態，同時擋掉不合法的請求（例如座標超出世界邊界或方塊編號不合法），確保所有玩家看到一樣的世界。
   - *狀態更新與廣播*：以固定 20 ms（50 Hz）的時間單位執行移動步進與碰撞檢查，再把更新後的座標廣播給所有連線。
   - *地圖載入與存檔*：啟動時讀取 `world.lua` 載入地圖；每當有合法的方塊創建或破壞發生，就在 `world.lua` 尾端追加 `set(x, y, z, b)` 並呼叫 `fflush` 存檔。

2. *Client（Rust）*
   - *Stateful 狀態維護*：Client 本地端保存完整的方塊地圖、玩家清單、相機視角、選取材質與聊天視窗狀態，並先在本地確保方塊在互動距離內，才送出 `SET` 請求；收到 Server 廣播後再同步更新本地場景。
   - *畫面渲染*：針對終端機每個字元格發射射線，用 CPU 計算碰撞方塊、紋理採樣與漫反射光影，再畫出天空漸層、準星、其他玩家（以及頭上顯示的名稱）及聊天室訊息。
   - *輸入事件處理*：偵測鍵盤事件，把移動狀態打包成 `move_mask`，連同視角（`yaw`、`pitch`）透過 UDP 送給 Server。收到 Server 回傳的座標後用 `lerp` 做線性內插，避免畫面跳動。
   - *單人模式伺服器*：Listen address 設為 `127.0.0.1` 且在本機沒有伺服器執行時，會自動啟動同目錄下的 `server` 執行檔，程式結束時再一併關閉。

== 互動規則與資料傳輸格式
網路採用 TCP 與 UDP 混合協定，預設共用 port `46000`。封包內容都是純文字 ASCII，欄位用空格隔開，結尾加上 `\n`。

*典型連線與互動流程*
#table(
  columns: (0.8fr, 0.9fr, 3.3fr),
  inset: 5pt,
  stroke: 0.5pt,
  [*階段*], [*通道*], [*訊息順序與行為*],
  [登入], [TCP], [Client 送出 `HELLO` → Server 回傳 `WELCOME`、現有地圖狀態 `SET` 與在線玩家列表的 `JOIN` → 廣播新玩家 `JOIN`],
  [移動], [UDP → TCP], [Client 於固定週期截取鍵盤並送出 `INPUT` → Server 依序號過濾並以 50 Hz 更新位置 → 以 TCP `POS` 廣播新座標],
  [編輯], [TCP], [Client 送出 `SET` → Server 驗證座標與編號、追加存檔 → 向所有玩家廣播 `SET`],
  [聊天], [TCP], [Client 送出 `CHAT <msg>` → Server 補上發言人名稱後廣播給所有人（包含發送者）],
  [離開], [TCP], [Client 關閉連線或異常斷線（EOF / 寫入失敗）→ Server 關閉 socket 並釋放 slot → 向其他在線玩家廣播 `LEAVE <id>`],
)

*連線與互動循序圖*
#align(center)[
  #let x-a = 2cm
  #let x-s = 7.5cm
  #let x-b = 13cm
  #let total-h = 13.5cm

  #let actor(x, title) = place(
    top + left,
    dx: x - 1.5cm,
    dy: 0cm,
    box(
      width: 3cm,
      height: 0.72cm,
      fill: luma(242),
      stroke: 0.6pt + luma(80),
      radius: 3pt,
      align(center + horizon, text(size: 9pt, weight: "bold")[#title]),
    ),
  )

  #let lifeline(x) = place(
    top + left,
    line(
      start: (x, 0.72cm),
      end: (x, total-h),
      stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed"),
    ),
  )

  #let seq-msg(y, x-from, x-to, label, dashed: false) = {
    let dir = if x-to > x-from { 1 } else { -1 }
    let mid = (x-from + x-to) / 2
    let s = if dashed {
      (paint: luma(50), thickness: 0.7pt, dash: (4pt, 2.5pt))
    } else {
      (paint: luma(20), thickness: 0.75pt)
    }
    place(top + left, line(start: (x-from, y), end: (x-to, y), stroke: s))
    place(
      top + left,
      line(
        start: (x-to - dir * 0.16cm, y - 0.09cm),
        end: (x-to, y),
        stroke: (paint: luma(20), thickness: 0.75pt),
      ),
    )
    place(
      top + left,
      line(
        start: (x-to - dir * 0.16cm, y + 0.09cm),
        end: (x-to, y),
        stroke: (paint: luma(20), thickness: 0.75pt),
      ),
    )
    place(
      top + left,
      dx: mid - 2.45cm,
      dy: y - 0.36cm,
      box(
        width: 4.9cm,
        align(
          center,
          box(
            fill: white,
            inset: (x: 2.5pt, y: 0.5pt),
            text(size: 7.5pt)[#label],
          ),
        ),
      ),
    )
  }

  #let self-note(y, x, label) = place(
    top + left,
    dx: x - 2.1cm,
    dy: y,
    box(
      width: 4.2cm,
      fill: rgb("#fff8e1"),
      stroke: 0.5pt + luma(140),
      radius: 2pt,
      inset: (x: 4pt, y: 3pt),
      align(center, text(size: 7.5pt)[#label]),
    ),
  )

  #box(width: 15cm, height: total-h)[
    #lifeline(x-a)
    #lifeline(x-s)
    #lifeline(x-b)

    #actor(x-a, [玩家 A])
    #actor(x-s, [Server])
    #actor(x-b, [玩家 B（已在線）])

    #seq-msg(1.35cm, x-a, x-s, [`TCP HELLO <name>`])
    #seq-msg(2.05cm, x-s, x-a, [`TCP WELCOME <id> <port>`], dashed: true)
    #seq-msg(2.75cm, x-s, x-a, [`TCP SET`（現有地圖）與 `JOIN`], dashed: true)
    #seq-msg(3.45cm, x-s, x-a, [`TCP JOIN <id> <name>`], dashed: true)
    #seq-msg(4.15cm, x-s, x-b, [`TCP JOIN <id> <name>`], dashed: true)

    #seq-msg(4.95cm, x-a, x-s, [`UDP INPUT <id> <seq> <mask> ...`])
    #seq-msg(5.65cm, x-s, x-a, [`TCP POS`（更新位置）], dashed: true)
    #seq-msg(6.35cm, x-s, x-b, [`TCP POS`（更新座標）], dashed: true)

    #seq-msg(7.15cm, x-a, x-s, [`TCP SET <x> <y> <z> <blk>`])
    #self-note(7.45cm, x-s, [驗證座標與編號、追加存檔])
    #seq-msg(8.55cm, x-s, x-a, [`TCP SET <x> <y> <z> <blk>`], dashed: true)
    #seq-msg(9.25cm, x-s, x-b, [`TCP SET <x> <y> <z> <blk>`], dashed: true)

    #seq-msg(10.05cm, x-a, x-s, [`TCP CHAT <msg>`])
    #seq-msg(10.75cm, x-s, x-a, [`TCP CHAT <name> <msg>`], dashed: true)
    #seq-msg(11.45cm, x-s, x-b, [`TCP CHAT <name> <msg>`], dashed: true)

    #seq-msg(12.25cm, x-a, x-s, [`TCP EOF` / 異常斷線])
    #seq-msg(12.95cm, x-s, x-b, [`TCP LEAVE <id>`], dashed: true)
  ]
]

*TCP 指令（世界同步、方塊編輯、聊天）*
#table(
  columns: (0.9fr, 1.9fr, 2.2fr),
  inset: 5pt,
  stroke: 0.5pt,
  [*方向*], [*格式*], [*說明*],
  [C → S], [`HELLO <name>`], [連線握手並註冊玩家名稱（上限 24 字元）],
  [S → C], [`WELCOME <id> <port>`], [回傳分配的玩家 ID 與 UDP port],
  [S → C], [`JOIN <id> <name>`], [廣播玩家加入事件],
  [S → C], [`LEAVE <id>`], [廣播玩家離線事件],
  [C ↔ S], [`SET <x> <y> <z> <blk>`], [建立或破壞方塊（`0` 為空氣，`1..4` 為材質）],
  [S → C], [`POS <id> <x> <y> <z> <yaw> <pitch>`], [廣播玩家位置與視角],
  [C ↔ S], [`CHAT <msg>` / `CHAT <name> <msg>`], [發送與廣播聊天訊息],
)

*UDP 指令（即時移動輸入）*
- 格式：`INPUT <id> <seq> <move_mask> <yaw> <pitch>`（由 Client 送往 Server）。
- `seq` 是遞增的封包編號，Server 只會套用比上次紀錄大的封包，避免亂序或舊封包蓋掉新狀態。
- `move_mask` 用 6 個 bit 表示移動方向：`W(0x01)`、`S(0x02)`、`A(0x04)`、`D(0x08)`、`Space(0x10)`、`'(0x20)`。

*Server 狀態與訊息處理表（State-Message Type）*
#table(
  columns: (1.2fr, 1.9fr, 1.9fr),
  inset: 5pt,
  stroke: 0.5pt,
  [*訊息 / 事件*], [*未登入狀態*], [*已加入狀態（Active）*],
  [`HELLO <name>`], [分配 ID，轉為已加入，回傳 `WELCOME`、`SET` 與 `JOIN`], [忽略],
  [`SET <x> <y> <z> <blk>`], [判定非法握手，標記斷線], [檢查座標界線與方塊 index，寫入存檔並廣播],
  [`CHAT <msg>`], [判定為非法連線，標記斷線], [補上發言人名稱後廣播給所有人],
  [`INPUT`（UDP）], [找不到 active 玩家，直接忽略], [檢查 `seq`、`move_mask` 與浮點數合法性，更新輸入],
  [UDP 逾時（≥ 250 ms）], [不適用], [停止套用移動，維持目前位置],
  [TCP EOF / 寫入失敗], [關閉 socket 並釋放 slot], [關閉 socket、釋放 slot 並廣播 `LEAVE`],
  [`SIGINT` / `SIGTERM`], [結束主迴圈，關閉所有 socket], [關閉所有 socket 與存檔後退出],
)

== 例外狀況分析與處理
1. *非法握手與異常封包*：還沒完成 `HELLO` 握手就送出其他指令的連線會直接斷開。收到 `SET` 與 `INPUT` 時會檢查座標範圍、方塊編號（`0..=4`）、`move_mask`（`0..=63`）和浮點數是否是合法數值。
2. *UDP 掉包與逾時*：超過 250 ms 沒收到某個玩家的 `INPUT` 封包，Server 就停止套用他的移動，避免斷線或掉包時角色一直往前走。
3. *TCP 斷線與非阻塞寫入*：C Server 將 socket 設成 `O_NONBLOCK`，確保能同時處理遊戲邏輯與網路 IO。寫入遇到 `EAGAIN` 或 `EWOULDBLOCK` 時會短暫重試，超過次數就標記斷線，等主迴圈統一清理並廣播 `LEAVE`。
4. *終端機狀態復原*：Client 用 `TerminalGuard` 實作 `Drop` trait，不管程式是正常退出、收到斷線還是發生錯誤，都能恢復游標跟原本的輸入模式。

== 渲染與資料結構設計
開發初期我們原先採用 Pineda 的光柵化演算法 [7]，後來考量到在終端機環境下實作完整的渲染管線太過繁瑣（還需要處理 clipping 等問題），且提案階段規劃的 chunk 分塊、greedy meshing [4] 與 SQLite 存檔也不符合實際需求，因此改採不同的技術方案：例如將渲染端轉為 ray tracing 並搭配 3D DDA 優化效能，存檔則改以 Lua 腳本記錄。

- *Ray tracing 與 3D DDA*：對終端機畫面上每個字元格發射射線 [1][8]，先判斷射線是否進入場景整體的 AABB，再以 3D DDA [3] 沿不同方塊前進，停在第一個命中的方塊。準星選取方塊也是共用同一套光線碰撞邏輯。
- *方塊儲存*：原先採用 `Vec` 儲存方塊，每次創建和破壞方塊都要線性搜尋。改用 `IndexMap<IVec3, usize>` 後，既可以直接用座標快速查詢，渲染時也能維持線性遍歷。
- *自製貼圖格式*：透過 `src/bin/texture.rs` 離線將 16×16 圖片轉成自訂的 `.bin` 格式，先將顏色透過 HashMap 對應並選出適合的 ASCII 字元，再依序寫入（1 byte ASCII 字元與 3 bytes RGB）。此外，貼圖採用數字+名稱的儲存方式（例如 `00_dirt.bin`），遊戲載入時會將資料夾以字典序排序，這樣做可以確保讀出的順序一定和存檔的 index 一樣。

= 成果

== 主要功能與特色
- *`select()` 多工與協定*：C Server 不依賴大型框架（啟用存檔僅需 `liblua`），單執行緒透過 `select()` 搭配 `O_NONBLOCK` socket 同時處理最多 64 名玩家連線，並以固定 20 ms（50 Hz）更新與廣播狀態。TCP 負責登入握手、世界同步、方塊編輯與聊天；UDP 負責高頻率的移動輸入，並加上遞增的封包編號（`seq`）過濾亂序封包、逾時 250 ms 自動停止移動，避免掉包或斷線時角色一直往前走。
- *Stateful Client 與互動判定*：Client 本地端維護完整的方塊地圖（`IndexMap`）、玩家清單與視角狀態，先在本地計算光線碰撞並確認在 5 格互動距離內（可創建或破壞泥土、草地、原木、木板 4 種方塊），才送出 `SET` 請求；收到 Server 廣播的座標後再用 `lerp` 做線性內插，避免畫面跳動。
- *多人即時互動與斷線處理*：支援多位玩家在同一個世界建造與聊天，場上會即時顯示其他玩家的位置與頭頂名稱（並做遮擋判斷），聊天訊息也會隨時間淡出。無論玩家是正常離開、觸發 EOF 還是寫入失敗，Server 都會釋放 slot 並廣播 `LEAVE`；Client 則透過 `TerminalGuard` 確保結束或斷線時能還原終端機。
- *純終端機 ANSI 3D 渲染*：不依賴 GPU 與圖形視窗，完全以 CPU 透過 3D DDA 計算射線與方塊碰撞、對自製 `.bin` 貼圖採樣，並依光源夾角計算漫反射明暗（加上基礎環境光），最後藉由 ANSI Escape Sequence 在終端機畫出 24-bit 色彩與天空漸層，準星選取的方塊面則以淺灰色 `*` 標示。
- *Lua 自訂地形、存檔與單人模式*：地圖由 `world.lua` 腳本負責產生，玩家可以自己改寫裡面的邏輯，做出想要的地形或建築，不用重編譯程式就能套用。遊戲中每次合法的方塊創建或破壞，也會自動追加 `set(x, y, z, b)` 到檔案尾端並 `fflush` 存檔。如果 listen address 設為 `127.0.0.1` 且本機沒有伺服器在跑，Client 會自動啟動同目錄下的 `server` 執行檔，結束時再一併關閉。

== 效能實測與驗證
- *3D DDA 加速效果*：在 `200 × 60` 的終端機視窗與固定視角下，改用 3D DDA 前後一個畫面的光線碰撞時間比較如下：火山地形由 *344 ms* 降至 *2.5 ms*，峽谷地形由 *326 ms* 降至 *3.4 ms*。
- *同步與例外驗證*：以本機連線測試先送較新序號（`seq=2`）前進，再送舊序號（`seq=1`）後退，舊封包有被正確忽略，停止輸入逾時後角色也會停下；重複送出同一格 `SET` 請求時，存檔後重啟 Server 方塊也還在。

== 操作方式
#table(
  columns: (1fr, 1.5fr, 2.5fr),
  inset: 5pt,
  stroke: 0.5pt,
  [*類別*], [*按鍵*], [*功能*],
  [移動], [`W` / `A` / `S` / `D`], [前進 / 左移 / 後退 / 右移],
  [升降], [`Space` / `'`], [上升 / 下降],
  [視角], [`H` / `J` / `K` / `L`], [向左 / 向下 / 向上 / 向右轉],
  [方塊], [`C` / `X`], [放置方塊 / 破壞方塊],
  [材質], [`-` / `=`], [切換上一種 / 下一種材質],
  [聊天], [`T` / `Enter` / `Esc`], [開啟輸入 / 送出訊息 / 取消輸入],
  [離開], [`Q`], [結束遊戲],
)

= 結論

== 專題製作心得
做完 Voxst 後，我們對終端機環境、3D 繪圖與網路同步有比較實際的經驗。平常寫圖形介面不太會碰到的限制——像是字元長寬比、不同終端機的按鍵行為、純 CPU 渲染效能——這次全部都遇到了。另外在查跨平台連線斷線問題時，把「建立連線、完成登入、收到場景」拆開逐段檢查，才找出是作業系統對 socket 狀態繼承的差異。

== 遭遇困難及解決經過
1. *macOS 與 Linux 的 `accept()` flag 差異*：測試 Rust 輔助版 Server 時曾出現 macOS 成功連線卻立即斷開的情況。調查後發現 macOS 上新接受的連線會繼承 listener 的 non-blocking 狀態，暫時沒資料時回傳 `WouldBlock` 導致讀取執行緒直接結束。明確將新連線設為 blocking 後問題就解決了（這是 Linux 和 BSD 網路 API 明確不相容的一部分）。
2. *單執行緒 CPU 渲染效能瓶頸*：終端機視窗開太大時，逐格做 ray tracing 會明顯超出 CPU 負載。後來先做場景整體的 AABB 相交篩選，再搭配 3D DDA（fast voxel traversal）[3] 減少不必要的碰撞計算，將一個畫面的渲染時間壓低到數毫秒。
3. *方塊儲存結構取捨*：原本用 `Vec` 與 `HashMap` 儲存方塊，編輯跟查詢效率都不好，改成 `IndexMap` 後才同時解決了查找速度與渲染遍歷的問題。
4. *部分終端機缺少按鍵放開事件*：有些終端機不會回報 key release，角色會一直卡在移動狀態。啟動時改成先偵測支援度，不支援就在每個畫面更新時清除按鍵集合，避免卡鍵。

== 未來改進或延伸方向
目前系統的連線架構仍需要單一主機管理世界狀態，後續希望往以下方向繼續改進：
- *類似 Tailscale 的 P2P 與 NAT 穿透（STUN / TURN）*：現在還得由其中一位玩家或獨立主機開房，而且需要雙方能直連。未來想參考 Tailscale 的做法，先透過 STUN 伺服器取得對外位址並嘗試 UDP 打洞直連；若卡在對稱型 NAT 或防火牆後面無法直連，再自動切到 TURN 中繼伺服器轉發封包。
- *分佈式遊戲邏輯與狀態同步*：將目前集中在單一 Server 的碰撞判定、方塊編輯與區域狀態拆成可分散執行的架構，由不同節點分擔不同區塊的計算與驗證，並加上衝突處理與節點離線接管機制，減少單點故障跟單一玩家電腦的負擔。
- *加密與身分驗證*：目前協定完全依賴純文字 ASCII，沒有傳輸加密與身分確認。後續可加上 TLS 或公私鑰握手驗證，以及更進階的帳號管理機制，或是採用類似 WireGuard 的傳輸方式。
- *多執行緒渲染與畫面增強*：導入 thread pool 將終端機畫面分塊平行計算，提升大視窗下的 frame rate，並加入 Ambient Occlusion [9] 增加方塊邊角的立體感。
- *音效與內容擴充*：加上創建方塊、破壞方塊與聊天的音效回饋，並擴充 Lua API（例如 Perlin noise 地形生成），再加入更多材質與世界管理指令。

= 參考文獻與附錄

== 參考文獻
1. Peter Shirley, Trevor David Black, Steve Hollasch. *Ray Tracing in One Weekend*. https://raytracing.github.io/books/RayTracingInOneWeekend.html
2. Roberto Ierusalimschy. *Programming in Lua, 4th Edition*. Lua.org, 2016.
3. John Amanatides, Andrew Woo. *A Fast Voxel Traversal Algorithm for Ray Tracing*. Eurographics, 1987.
4. Mikola Lysenko. *Meshing in a Minecraft Game*. https://0fps.net/2012/06/30/meshing-in-a-minecraft-game/
5. *Minecraft Wiki — Rendering*. https://minecraft.wiki/w/Rendering
6. *The Rust Programming Language*. https://doc.rust-lang.org/book/
7. Juan Pineda. *A Parallel Algorithm for Polygon Rasterization*. SIGGRAPH, 1988.
8. Turner Whitted. *An Improved Illumination Model for Shaded Display*. Communications of the ACM, 1980.
9. Mikola Lysenko. *Ambient Occlusion for Minecraft-like Worlds*. https://0fps.net/2013/07/03/ambient-occlusion-for-minecraft-like-worlds/

== AI 使用聲明
本專題的圖形渲染與網路通訊核心大部分皆為手寫，並由組員人工檢視與精簡，確保程式碼結構清楚、沒有多餘部分；例如圖形渲染部分便是花兩三天純手寫完成大致架構，過程中不依賴 AI，直到最後階段才用於效能改進，server 的程式碼也儘量精簡。製作過程中僅少量使用 AI 工具（如 Gemini）輔助，主要用於：
- *程式碼除錯與效能改進*：協助排查部分 bug，以及在完成實作後討論與改進效能瓶頸。
- *報告潤飾與排版*：報告內容皆由本組成員撰寫，AI 僅用於文字潤飾與調整 Typst 排版格式。

所有程式碼與最終報告內容皆經由組員親自確認、測試並負責。
