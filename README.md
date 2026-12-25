# Turtle Trading System - MetaTrader 5

`Indicators/Turtle/Turtle.mq5` là indicator mô phỏng chiến lược Turtle Trading trên MetaTrader 5. Phiên bản hiện tại: **1.90**.

Indicator tính trạng thái mô phỏng, hiển thị kênh breakout, Unit, mức stop, nhãn và cảnh báo. Indicator **không mở, sửa hoặc đóng lệnh giao dịch thực**.

## Cấu trúc dự án

Repo phản chiếu các thư mục cần chép vào `MQL5\`:

```text
Include/Turtle/
  Domain/       TurtleTypes.mqh, TurtleRules.mqh, TurtleState.mqh, ExecutionTypes.mqh
  Indicators/   Donchian.mqh, TurtleN.mqh
  Engine/       TurtleEngine.mqh, ExecutionResolver.mqh, TurtleM1Replay.mqh,
                TurtleHistoricalReplay.mqh, VirtualTrade.mqh, PositionManager.mqh
  Adapter/      IndicatorRenderer.mqh, IndicatorReplay.mqh
  Broker/       TurtleStatePersistence.mqh, TurtleBrokerReconcile.mqh,
                TurtleBrokerTrade.mqh
  Risk/         UnitSizing.mqh
Indicators/Turtle/Turtle.mq5
Experts/Turtle/TurtleEA.mq5
Tests/
├── Unit/
│   ├── TestTurtleN.mq5
│   ├── TestDonchian.mq5
│   ├── TestUnitSizing.mq5
│   └── TestTurtleRules.mq5
├── Scenarios/
│   ├── TestEntry.mq5
│   ├── TestAdd.mq5
│   ├── TestStop.mq5
│   ├── TestAmbiguousOHLC.mq5
│   └── TestVirtualTrade.mq5
└── Integration/
    ├── ManualIntegration.md
    └── Presets/
docs/
├── architecture.md
├── strategy-rules.md
├── execution-model.md
└── testing.md
```

EA tái sử dụng các module dùng chung trong `Include/Turtle/`; indicator vẫn chỉ mô phỏng và không gửi lệnh.

Tài liệu kiến trúc chính thức:

- [Blueprint cấu trúc dự án](blueprints/project-structure-blueprint.md)
- [Blueprint execution semantics](blueprints/execution-semantics-blueprint.md)
- [Kiến trúc module](docs/architecture.md)
- [Luật chiến lược](docs/strategy-rules.md)
- [Mô hình khớp lệnh](docs/execution-model.md)
- [Kiểm thử và nghiệm thu](docs/testing.md)

## EA giao dịch tự động

`Experts/Turtle/TurtleEA.mq5` xử lý Entry/Add/Stop/Exit theo **tick live** trên symbol và timeframe của chart. Donchian và N vẫn lấy từ các nến timeframe chính đã đóng; tick live xác định thứ tự sự kiện và giá gửi lệnh. EA đặt stop broker-side. M1 lịch sử chỉ được dùng để dựng lại bộ lọc virtual System 1 khi khởi chạy lần đầu; EA không dùng replay OHLC lịch sử làm giá khớp lệnh live.

- `InpEnableTrading=false` mặc định để tránh gửi lệnh ngoài ý muốn. Chỉ bật sau khi kiểm thử trên tài khoản demo.
- `InpStrictEntryBar` chỉ áp dụng cho lịch sử M1 dựng bộ lọc virtual; trong live, tick thực xác định Entry/Stop.
- Khối lượng mỗi Unit dùng `InpRiskPercent` trên equity và tick specs của symbol, theo rủi ro tại stop ban đầu `2N`. Add tối đa 4 Unit; volume từng Unit được giữ theo N của Entry.
- EA không đặt Take Profit cố định: thoát theo stop 2N hoặc kênh Exit của System đang chọn.
- Trước Entry/Add, EA kiểm tra khoảng cách SL theo `SYMBOL_TRADE_STOPS_LEVEL` và `SYMBOL_TRADE_FREEZE_LEVEL`, cộng buffer cho tick size/deviation. Nếu stop 2N không đặt được, lệnh bị bỏ qua (không tự nới stop làm tăng rủi ro); Journal ghi khoảng cách yêu cầu và khoảng cách broker cho phép.
- Sau khi khớp, EA chỉ sửa SL nếu mức SL server-side chưa đúng. Nếu broker vẫn từ chối đặt stop, EA đóng khẩn cấp vị thế và halt để không tiếp tục giao dịch khi thiếu bảo vệ.
- Trạng thái được lưu trong Terminal Global Variables theo server/account, symbol, timeframe, System và Magic Number; timer làm mới mỗi ngày khi terminal đang chạy. MT5 tự xóa Global Variables sau 4 tuần không truy cập; nếu terminal tắt lâu hơn hoặc lệnh không khớp state, EA từ chối tiếp tục thay vì tự nhận lệnh.
- Trong Strategy Tester, lưu trạng thái Terminal Global Variables bị tắt để các lượt backtest bắt đầu độc lập và không nhận state của lần chạy trước.
- Dùng một EA/Magic Number cho mỗi symbol/timeframe/System. Không chạy đồng thời vị thế khác trên cùng symbol: đặc biệt với Netting, MT5 gộp exposure theo symbol.
- Hedging đặt stop từng Unit; Netting chỉ có một SL server-side nên dùng mức bảo vệ gần nhất và đóng toàn bộ vị thế khi mức đó bị chạm. Đây là quy ước bảo thủ khi các Unit có stop khác nhau do gap/slippage.
- Giá khớp thực tế, spread, trượt giá và commission có thể làm kết quả khác mô phỏng. Dữ liệu M1 thiếu/lệch trong phần lịch sử cần dựng bộ lọc System 1 sẽ làm EA không khởi chạy.
- Preset Strategy Tester: [`TurtleEA_System1_D1.set`](Tests/Integration/Presets/TurtleEA_System1_D1.set) và [`TurtleEA_System2_D1.set`](Tests/Integration/Presets/TurtleEA_System2_D1.set). Chọn symbol và D1 riêng trong Strategy Tester; dùng mô hình **Every tick based on real ticks**. Hai preset bật `InpEnableTrading` vì giao dịch trong Strategy Tester là mô phỏng.

## Nội dung

- [Hai chế độ hệ thống](#hai-chế-độ-hệ-thống)
- [N và 1 Unit](#n-và-1-unit)
- [Luật giao dịch mô phỏng](#luật-giao-dịch-mô-phỏng)
- [Xác minh trình tự bằng M1](#xác-minh-trình-tự-bằng-m1)
- [Đọc chart D1 thủ công](#đọc-chart-d1-thủ-công)
- [Tham số đầu vào](#tham-số-đầu-vào)
- [Buffer và đường trên biểu đồ](#buffer-và-đường-trên-biểu-đồ)
- [Nhãn và cảnh báo](#nhãn-và-cảnh-báo)
- [Cài đặt và sử dụng](#cài-đặt-và-sử-dụng)
- [Kiểm thử](#kiểm-thử)
- [Lưu ý](#lưu-ý)

## Hai chế độ hệ thống

| Tham số | System 1 | System 2 |
|---|---:|---:|
| Kênh vào | 20 nến | 55 nến |
| Kênh thoát | 10 nến | 20 nến |
| Failsafe 55 nến | Có | Không |

- **System 1:** nhận breakout 20 nến, trừ trường hợp bộ lọc virtual xác định breakout gần nhất là thắng.
- **Failsafe 55:** khi breakout 20 nến bị bỏ qua, indicator kiểm tra thêm breakout 55 nến. Tín hiệu vào này được đánh dấu `FS55`.
- **System 2:** nhận breakout 55 nến và thoát theo kênh 20 nến.

Luật gốc Turtle được thiết kế chủ yếu cho khung ngày. Khi chạy khung khác `D1`, indicator vẫn tính trạng thái nhưng hiển thị cảnh báo: `Luật gốc dùng khung D1`.

## N và 1 Unit

`N` là true range trung bình động 20 nến:

```text
true range = max(high, close_n-1) - min(low, close_n-1)
N = average(true range, 20)
```

Khối lượng tham chiếu cho 1 Unit tuân theo Turtle gốc: `InpRiskPercent` là rủi ro tối đa tại stop ban đầu `2N`, tính từ equity và thông số lot của symbol:

```text
lots = equity * InpRiskPercent / 100 / (2N / tick_size * tick_value_loss)
lots = floor(lots / volume_step) * volume_step
lots = clamp(lots, volume_min, volume_max)
```

Nếu symbol không có dữ liệu tick hoặc volume hợp lệ, khối lượng hiển thị là `0.00 lot`. Giá trị này chỉ để tham khảo; indicator không đặt lệnh và không quản lý tài khoản thực.
Chi phí giao dịch và trượt giá có thể làm lỗ thực tế tại stop `2N` cao hơn mức `InpRiskPercent` lý thuyết.

## Luật giao dịch mô phỏng

### Vào lệnh

- Giá trên đỉnh breakout: mở vị thế mua mô phỏng.
- Giá dưới đáy breakout: mở vị thế bán mô phỏng.
- Giá breakout mua/sell được điều chỉnh ít nhất thêm một tick so với kênh.

#### Bộ lọc System 1

System 1 duy trì một lệnh virtual đơn giản để theo dõi breakout 20 nến gần nhất:

- Lệnh virtual thoát khi chạm stop ban đầu `2N` hoặc thoát kênh 10 nến.
- Nếu breakout đóng với lợi nhuận, breakout 20 nến kế tiếp bị bỏ qua.
- Nếu breakout đóng thua, breakout 20 nến kế tiếp được nhận.
- Khi breakout 20 nến bị bỏ qua, indicator vẫn kiểm tra breakout 55 nến.
- Với `InpStrictEntryBar=true`, râu nến vào chạm stop ngay `2N` được xem là lệnh virtual thua.

Lệnh virtual không nhồi Unit và không phải lệnh giao dịch thật.

### Nhồi lệnh

- Tối đa 4 Unit.
- Unit mới được nhồi khi giá theo hướng vị thế thêm `0.5N` so với mức nhồi trước.
- Khi thêm Unit, toàn bộ stop hiện có dời theo hướng lệnh `0.5N`.
- Khi có đủ 4 Unit, indicator không thêm nữa.
- Nhãn nhồi chỉ được vẽ khi `InpShowAddLabels=true`.

### Stop và thoát

- Stop ban đầu cách giá vào **2N**.
- Nếu râu nến chạm stop, các Unit có thể giảm dần; nhãn `STOP 2N`/`STOP 2N -> nU` cho biết số Unit còn lại.
- System 1 thoát bằng kênh 10 nến; System 2 dùng kênh 20 nến.
- Nhãn thoát tương ứng là `EXIT 10D` hoặc `EXIT 20D`.
- Nếu nến thoát toàn bộ vị thế, `InpAllowSameBarReversal=true` cho phép vào đảo chiều ngay trên cùng nến.

### Xác minh trình tự bằng M1

- Donchian, N và các mức tín hiệu vẫn được tính từ timeframe gắn indicator.
- Indicator đọc các nến M1 bên trong mỗi nến timeframe chính để xử lý Entry, Add Unit, Stop và thoát kênh; lệnh virtual dùng cho bộ lọc System 1 cũng được cập nhật theo M1.
- Nếu cùng một nến M1 chạm stop vị thế đang giữ và mức nhồi, stop được ưu tiên. Nếu cùng một nến M1 chạm cả kênh breakout mua và bán khi đang flat, entry bị bỏ qua vì thứ tự không xác định.
- Trước khi replay, OHLC tổng hợp từ M1 được đối chiếu với OHLC timeframe chính. Nếu không có M1 hoặc hai bộ OHLC không khớp, indicator dừng replay tại đó và báo lỗi; không thay thế bằng OHLC timeframe chính.
- M1 vẫn chỉ có OHLC: nếu nhiều mức được chạm trong cùng một nến M1, thứ tự chính xác vẫn không thể biết. Cần dữ liệu tick để xác định chi tiết hơn. Khi chart đang ở M1, việc xác minh không tăng độ phân giải hơn nữa.
- Với `InpStrictEntryBar=false`, stop của Entry/Add mới chỉ được kiểm tra theo giá đóng cửa nến timeframe chính; các stop đã có vẫn được replay theo M1.

## Đọc chart D1 thủ công

Indicator chỉ mô phỏng và hiển thị tín hiệu; **không đặt lệnh**. Các bước dưới đây giúp đọc một setup, không phải khuyến nghị giao dịch.

### 1. Chuẩn bị chart

1. Mở đúng symbol và đặt timeframe là **D1**.
2. Gắn `Turtle.mq5`, chọn `InpSystem` và kiểm tra dòng trạng thái: `N`, `1 Unit=... lot` và `Trình tự khớp: Đã replay bằng M1`.
3. Nếu thấy `Replay dừng`, `Thiếu M1` hoặc `OHLC M1 không khớp`, **không dùng trạng thái/buffer phía sau vị trí lỗi**. Tải lịch sử M1 và chờ indicator replay lại.
4. Chọn System 1 hoặc 2 trước khi đọc kênh:

| Hệ thống | Entry | Exit |
|---|---:|---:|
| System 1 | Breakout 20 ngày, có bộ lọc virtual | Kênh 10 ngày |
| System 2 | Breakout 55 ngày | Kênh 20 ngày |

Các kênh được tính từ những nến D1 trước đó, không gồm nến D1 hiện tại. Entry, Add và Stop được replay theo các nến M1 bên trong ngày.

### 2. Tìm setup BUY/SELL

- **BUY:** giá M1 vượt Entry High; indicator đánh dấu `Buy` và nhãn `LONG 1U`.
- **SELL:** giá M1 xuống dưới Entry Low; indicator đánh dấu `Sell` và nhãn `SHORT 1U`.
- Giá mô phỏng tối thiểu cách kênh một tick. Nếu giá mở M1 đã gap qua mức Entry, giá mô phỏng dùng giá mở M1 theo hướng bất lợi hơn.
- **System 1:** nếu breakout virtual 20 ngày gần nhất thắng, breakout 20 ngày kế tiếp bị lọc; nếu thua, breakout kế tiếp được phép. Khi bị lọc, breakout 55 ngày vẫn có thể tạo entry `FS55`.
- Nếu cùng một nến M1 chạm cả Entry High và Entry Low khi đang flat, thứ tự không biết được nên indicator bỏ qua entry đó.

Mũi tên/marker và nhãn chỉ ra sự kiện đã mô phỏng; đường kênh xanh là Entry High/Low, đường cam chấm là Exit High/Low. Nến D1 đang chạy là trạng thái live và có thể thay đổi khi có M1 mới.

### 3. Đọc Unit, Add và Stop

- Dòng trạng thái cho biết số Unit và khối lượng tham khảo của **1 Unit**. `InpRiskPercent` dùng để tính khối lượng tham khảo; đây không phải khối lượng lệnh đã gửi broker.
- Stop ban đầu cách giá Entry `2N`. Đường hồng đứt là Stop hiện tại của Unit cuối; nhãn `STOP 2N → nU` nghĩa là còn `n` Unit sau khi stop một phần.
- Add xảy ra mỗi `0.5N` theo hướng vị thế, tính từ giá khớp gần nhất; tối đa 4 Unit. Nhãn `2U`, `3U`, `4U` cho biết tổng Unit sau lần Add.
- Khi có Add, stop các Unit đang giữ dịch theo hướng lệnh `0.5N`. Nếu Stop cũ và mức Add cùng bị chạm trong một phút M1, Stop cũ được ưu tiên. Stop mới chỉ có hiệu lực sau khi Add được khớp.

**Ví dụ minh họa:** nếu `N=2` và BUY khớp tại 100, stop ban đầu là 96. Mức Add kế tiếp là 101; sau khi khớp, stop dịch lên 97. Mức Add tiếp theo là 102. Giá thực tế mô phỏng có thể khác do tick hoặc gap.

### 4. Đọc Exit — không có TP cố định

Indicator **không đặt Take Profit cố định**. Vị thế được mô phỏng thoát khi:

- Stop 2N bị chạm; hoặc
- Giá phá kênh Exit: vị thế BUY dùng Exit Low 10D/20D, vị thế SELL dùng Exit High 10D/20D theo System đang chọn.

Nhãn `EXIT 10D`/`EXIT 20D` là thoát theo kênh, không phải TP. Nếu bật `InpAllowSameBarReversal`, sau khi thoát toàn bộ có thể xuất hiện entry ngược chiều ngay trong cùng nến D1.

### 5. Đọc Alert và giới hạn

- Alert trạng thái kèm lý do như `FLAT do STOP 2N`, `FLAT do EXIT 10D` hoặc Entry/Add, cùng trạng thái replay M1.
- Nếu dữ liệu M1 thiếu hoặc OHLC M1 không khớp nến chính, indicator ghi nguyên nhân vào Journal và cảnh báo riêng; đó là lỗi dữ liệu/replay, không phải tín hiệu `FLAT` giao dịch.
- OHLC M1 vẫn không cho biết thứ tự bên trong cùng một phút. Đây là mô phỏng theo quy ước, không đảm bảo khớp giá thực; spread, trượt giá, commission và thanh khoản không được mô phỏng đầy đủ.

## Tham số đầu vào

| Input | Mặc định | Mô tả |
|---|---:|---|
| `InpSystem` | `SYSTEM_1` | Chọn System 1 (20/10) hoặc System 2 (55/20). |
| `InpRiskPercent` | `1.0` | Phần trăm equity rủi ro tối đa tại stop ban đầu 2N cho 1 Unit. |
| `InpAlerts` | `true` | Gửi `Alert` khi tổ hợp trạng thái và số Unit thay đổi. |
| `InpShowLabels` | `true` | Hiển thị nhãn vào, nhồi, stop, thoát và nhãn live. |
| `InpShowAddLabels` | `true` | Hiển thị nhãn nhồi Unit 2U-4U. |
| `InpAllowSameBarReversal` | `true` | Cho phép đảo chiều ngay trên nến thoát toàn bộ vị thế. |
| `InpLabelLookback` | `300` | Số nến gần nhất gắn nhãn lịch sử; `0` hiển thị toàn bộ. |
| `InpStrictEntryBar` | `true` | Râu nến vào/nhồi chạm stop được xét là stop. |
| `InpFontSize` | `8` | Cỡ chữ nhãn, giới hạn trong code từ 7 đến 12. |
| `InpLabelGapPx` | `6` | Khoảng cách tối thiểu giữa nhãn và marker/nhãn khác. |

## Buffer và đường trên biểu đồ

Indicator có 11 buffer và 11 plot:

| Buffer | Plot | Ý nghĩa |
|---|---|---|
| 0 | Entry High | Đỉnh breakout theo System đang chọn |
| 1 | Entry Low | Đáy breakout theo System đang chọn |
| 2 | Exit High | Kênh thoát cho vị thế bán |
| 3 | Exit Low | Kênh thoát cho vị thế mua |
| 4 | Stop 2N | Mức stop của Unit cuối cùng |
| 5 | Buy | Marker vào mua |
| 6 | Sell | Marker vào bán |
| 7 | Add Buy | Marker nhồi Unit mua |
| 8 | Add Sell | Marker nhồi Unit bán |
| 9 | Exit/Stop | Marker thoát kênh hoặc stop |
| 10 | N | Buffer biến động trung bình N |

Plot `N` dùng `DRAW_NONE`, vì vậy không hiển thị riêng trên biểu đồ.

## Nhãn và cảnh báo

### Nhãn Turtle

- `LONG nU` / `SHORT nU`: vị thế mô phỏng đang giữ `n` Unit.
- `FS55 LONG nU` / `FS55 SHORT nU`: vị thế mở bằng tín hiệu Failsafe 55.
- `STOP 2N`: toàn bộ vị thế bị stop hoặc nhãn tổng hợp của lần stop cuối.
- `STOP 2N -> nU`: stop một phần, còn `n` Unit.
- `EXIT 10D` / `EXIT 20D`: thoát theo kênh tương ứng.

Nhãn được bố trí bên trái marker và tự đẩy sang trái nếu xảy ra đụng nhau. Khi thay đổi kích thước biểu đồ hoặc scale, indicator bố trí lại nhãn qua `CHARTEVENT_CHART_CHANGE`.

### Comment và cảnh báo

Góc trái trên biểu đồ hiển thị:

```text
Turtle Sx | LONG/SHORT/FLAT n Unit | N=... | 1 Unit=... lot | Lbl=...
STOP=...  (khi đang có vị thế)
Lưu ý: luật gốc dùng khung D1  (khi không dùng D1)
```

Với `InpAlerts=true`, indicator gửi cảnh báo khi trạng thái vị thế hoặc số Unit thay đổi; cảnh báo kèm sự kiện Entry/Add/Stop/Exit gần nhất và trạng thái replay M1. Nếu replay bị chặn do thiếu M1 hoặc OHLC không khớp, indicator ghi nguyên nhân vào Journal; khi bật alert, nguyên nhân cũng được cảnh báo một lần cho mỗi lần phát hiện cho đến khi dữ liệu xử lý lại thành công.

## Cài đặt và sử dụng

1. Copy các thư mục `Include`, `Indicators`, `Experts` và `Tests` của repo vào thư mục:

   ```text
   MT5 Data Folder\MQL5\
   ```

   Giữ nguyên cấu trúc thư mục để các `#include <Turtle\...>` được tìm thấy.
   Khi copy `Tests/`, đặt thư mục này tại `MQL5\Scripts\Tests\` để các script Unit/Scenario tìm thấy `TestSupport.mqh`.
2. Trong MetaEditor, compile `Indicators\Turtle\Turtle.mq5` và `Experts\Turtle\TurtleEA.mq5`.
3. Kéo indicator hoặc EA lên chart của symbol/timeframe mong muốn.
4. Indicator: chọn `InpSystem`, `InpRiskPercent` và tùy chọn hiển thị. EA: giữ `InpEnableTrading=false` cho lần chạy đầu, xem checklist tích hợp, và chỉ bật giao dịch sau khi xác nhận trên demo.
5. Xem trạng thái/tín hiệu trong chart và tab **Experts**.

## Kiểm thử

Các script trong [`Tests/Unit/`](Tests/Unit/) và [`Tests/Scenarios/`](Tests/Scenarios/) kiểm thử logic lõi với dữ liệu OHLC/M1 giả lập; mỗi script tập trung vào một nhóm chức năng và không đặt lệnh giao dịch. Sau khi chép cấu trúc repo vào `MQL5\`, compile từng script trong MetaEditor rồi chạy từ Navigator. Xem các dòng `PASS`/`FAIL` và tổng kết trong tab **Experts**.

Các kiểm tra cần chạy trực tiếp trên indicator trong MT5 được ghi trong [`Tests/Integration/ManualIntegration.md`](Tests/Integration/ManualIntegration.md):

- Đổi timeframe khi đang có trạng thái mô phỏng; xác nhận state, buffer và nhãn được tính lại.
- Chạy khi lịch sử M1 chưa tải đủ; xác nhận replay dừng, rồi tải M1 và xác nhận replay tiếp tục.
- Kiểm tra trường hợp OHLC M1 mơ hồ; không xem thứ tự bên trong cùng một phút là đã được xác định.

## Lưu ý

- Indicator là mô phỏng; không tự đặt lệnh, không có take profit và không tự quản lý rủi ro tài khoản.
- Trạng thái nến hiện tại được tính bằng bản sao live, có thể thay đổi trước khi nến đóng.
- M1 chỉ dùng để mô phỏng thứ tự sự kiện; nó không thay thế dữ liệu timeframe chính để tính tín hiệu và N.
- Khi có dữ liệu mới, indicator xử lý lại các nến lịch sử chưa tính và giữ trạng thái mô phỏng trong phiên.
- Lệnh virtual của System 1 chỉ dùng để lọc breakout 20 nến; không bao gồm nhồi Unit và không phản ánh đầy đủ rủi ro thực.
- Trước khi dùng làm tín hiệu giao dịch, nên kiểm tra hành vi trên dữ liệu lịch sử của symbol, khung thời gian và broker cụ thể..