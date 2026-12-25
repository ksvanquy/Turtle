# Mô hình khớp lệnh

Tài liệu này định nghĩa quy ước khớp trong simulation và giới hạn khi chuyển sang live.
Đặc tả normative đầy đủ nằm trong
[Execution Semantics Blueprint](../blueprints/execution-semantics-blueprint.md).
Nếu tài liệu này khác blueprint, blueprint được ưu tiên cho implementation.

## Hai nguồn khớp

### Replay lịch sử

Indicator và test engine nhận OHLC timeframe chính, sau đó replay M1 trong nến đó.

Trình tự:

1. Tính kênh/N từ nến timeframe chính đã đóng.
2. Kiểm tra M1 history.
3. Đối chiếu OHLC tổng hợp M1 với OHLC primary.
4. Execution Resolver xác định evidence và policy cho mỗi event.
5. Replay từng M1 theo sequence verified hoặc conservative policy.
6. Chặn replay khi dữ liệu không đủ hoặc không khớp.

`TurtleEngine` cung cấp `TurtleStepM1Resolved` để chạy resolver trước legacy
M1 replay. `TurtleStepM1` chỉ được giữ cho callers legacy/test; nó không được
dùng làm integration path mặc định cho indicator.

Primary-bar OHLC-only `TurtleStepLegacyOHLCOnly` không được compile mặc định
vì macro `TURTLE_ALLOW_LEGACY_OHLC_ONLY` không được define. Indicator và EA không có quyền
gọi legacy step.

M1 OHLC không được dùng để suy ra thứ tự open/high/low/close trong cùng một
nến M1. Khi nhiều event nằm trong cùng M1 nhưng tick/tick-history không thể
tách thứ tự, event đó là `AMBIGUOUS`.

### Live EA

EA dùng tick live, quote bid/ask và fill của broker.

- Entry/Add xác định qua quote chạm breakout hoặc mức 0.5N.
- Stop xác định theo bid/ask.
- Giá gửi lệnh có thể khác giá fill.
- Lệnh server-side có stop 2N hoặc mức stop Unit gần nhất theo chế độ position.
- EA không replay các OHLC lịch sử làm fill live.
- Entry, Add và Close chỉ advance state sau `TRADE_RETCODE_DONE` hoặc
  `TRADE_RETCODE_NO_CHANGES` với fill price hợp lệ.
- Request đã gửi nhưng chưa có fill/deal được đánh dấu
  `UNAVAILABLE/BROKER_CONFIRMATION_PENDING`; không advance state.
- Position missing đã được reconcile bằng broker state được ghi
  `BROKER_STATE/VERIFIED`; fill thực nếu có được ghi `BROKER_FILL/VERIFIED`.

## Replay lookback

Indicator replay mặc định giới hạn cửa sổ M1 gần nhất theo
`InpReplayLookbackDays`, mặc định 55 ngày. Nến cũ hơn chỉ được render channel/N;
không tạo state hay ExecutionEvent vì M1 ngoài cửa sổ không phải evidence.

State replay trong cửa sổ bắt đầu từ state rỗng tại nến đầu lookback.
Nếu không đủ dữ liệu primary warmup hoặc M1 continuity trong cửa sổ,
indicator tiếp tục display-only và không advance state. MT5/broker có thể giới
hạn M1 còn tải; giới hạn đó không được làm fallback sang OHLC-only fill.

## Execution mode

### PRESENT

- Replay M1 trong 55 ngày gần nhất mặc định.
- Chỉ tạo execution event khi evidence đủ.
- M1 missing/discontinuity/mismatch block state và setup verified.

### HISTORICAL

- Replay OHLC toàn lịch sử để hiển thị setup.
- Không gọi CopyRates M1.
- Không xem kết quả Entry/Add/Stop/Exit là fill thực.
- Evidence source bắt buộc được gắn `PRIMARY_OHLC/AMBIGUOUS`.

## Gap

Giá entry/lần stop theo gap ưu tiên mức bất lợi hơn:

- Gap mua qua kênh: entry dùng mở cửa khi mở cửa cao hơn kênh cộng tick.
- Gap bán qua kênh: entry dùng mở cửa khi mở cửa thấp hơn kênh trừ tick.
- Stop gap: fill bị giới hạn từ mở cửa hoặc mức stop nếu giá mở cửa đã vượt stop.

Giá broker thực và spread có thể khác mô phỏng.

## Ưu tiên cùng nến M1

Thứ tự chỉ được áp dụng khi evidence xác nhận. Khi có nhiều mức trong một
M1:

1. Nếu sequence verified, Engine xử lý theo sequence đó.
2. Nếu stop và kênh Exit cùng chạm nhưng không có evidence thứ tự, kết quả
   phụ thuộc thứ tự phải được đánh dấu `AMBIGUOUS`.
3. Nếu Entry mua và Entry bán cùng chạm khi flat, entry bị bỏ qua vì thứ tự
   trong nến không xác định.
4. Nếu Entry và Stop/Add/Exit cùng M1 nhưng không có sequence verified, Engine
   không được mặc định một sequence Entry -> Stop hoặc Add -> Stop.
5. Với `CONSERVATIVE_BACKTEST`, chỉ phần state chung cho mọi sequence hợp lệ
   được cập nhật; phần còn lại giữ trạng thái chưa xác định.

Trong mẫu strict entry bar, râu M1 chỉ được xem là stop verified nếu evidence
trong M1 xác nhận hoặc policy đã công bố cho phép phân giải râu M1. Trong mẫu
không strict, stop được kiểm tra theo close theo quy tắc rõ ràng của mode;
không chuyển sang fill giả định chỉ từ OHLC.

## M1 OHLC ambiguity

M1 không cho biết thứ tự OHLC trong phút. Vì vậy:

- open/high/low/close không đủ để suy ra chính xác “nào xảy ra trước”;
- engine chỉ sử dụng quy ước conservative/replay;
- tick data live hoặc mẫu tick lịch sử mới có thể thay đổi thứ tự.
- Chart đang ở M1 không cải thiện độ phân giải nếu event nằm trong một nến M1.

Kết quả OHLC-only không được xem là fill thực tế.

## Điều kiện dữ liệu hợp lệ

Replay bị chặn khi:

- không có M1;
- M1 không phủ đủ primary bar;
- OHLC tổng hợp không khớp primary bar ngoài tolerance;
- lịch sử cần thiết để seed filter System 1 không đủ.

Sau khi dữ liệu bị tải hoặc state được làm lại, replay có thể tiếp tục từ điểm hợp lệ.

## Unit sizing

EA và indicator dùng cùng công thức sizing:

- rủi ro danh nghĩa mỗi Unit là `Account Equity × InpRiskPercent`;
- khoảng rủi ro được tính bằng stop ban đầu `2N`;
- tick size/value loss quy đổi khoảng tiền thành số lượng.

Không sử dụng khoảng `N` làm khoảng rủi ro vì đó sẽ làm lỗ lý thuyết khi stop 2N xấp xỉ gấp đôi `InpRiskPercent`.

## Broker checks

Trước Entry/Add hoặc sửa stop, EA kiểm tra:

- `SYMBOL_TRADE_STOPS_LEVEL`;
- `SYMBOL_TRADE_FREEZE_LEVEL`;
- tick size/deviation;
- khoảng cách thực tế từ quote đến stop.

Nếu stop 2N không thể đặt, EA bỏ qua lệnh thay vì nới stop. Nếu broker từ chối stop sau Entry/Add, EA thực hiện emergency close và halt nếu vị thế không được bảo vệ.
