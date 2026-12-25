# Mô hình khớp lệnh

Tài liệu này định nghĩa quy ước khớp trong simulation và giới hạn khi chuyển sang live.

## Hai nguồn khớp

### Replay lịch sử

Indicator và test engine nhận OHLC timeframe chính, sau đó replay M1 trong nến đó.

Trình tự:

1. Tính kênh/N từ nến timeframe chính đã đóng.
2. Kiểm tra M1 history.
3. Đối chiếu OHLC tổng hợp M1 với OHLC primary.
4. Replay từng M1 theo thứ tự OHLC dùng trong engine.
5. Chặn replay khi dữ liệu không đủ hoặc không khớp.

### Live EA

EA dùng tick live, quote bid/ask và fill của broker.

- Entry/Add xác định qua quote chạm breakout hoặc mức 0.5N.
- Stop xác định theo bid/ask.
- Giá gửi lệnh có thể khác giá fill.
- Lệnh server-side có stop 2N hoặc mức stop Unit gần nhất theo chế độ position.
- EA không replay các OHLC lịch sử làm fill live.

## Gap

Giá entry/lần stop theo gap ưu tiên mức bất lợi hơn:

- Gap mua qua kênh: entry dùng mở cửa khi mở cửa cao hơn kênh cộng tick.
- Gap bán qua kênh: entry dùng mở cửa khi mở cửa thấp hơn kênh trừ tick.
- Stop gap: fill bị giới hạn từ mở cửa hoặc mức stop nếu giá mở cửa đã vượt stop.

Giá broker thực và spread có thể khác mô phỏng.

## Ưu tiên cùng nến M1

Khi một M1 nến chạm nhiều mức:

1. Stop của vị thế đang giữ được kiểm tra trước Add hoặc Entry mới.
2. Nếu stop và kênh Exit cùng chạm, engine so sánh mức stop và Exit để chọn stop hoặc Exit theo lợi hại kỳ vọng.
3. Nếu Entry mua và Entry bán cùng chạm khi flat, entry bị bỏ qua vì thứ tự trong nến không xác định.
4. Sau Entry/Add mới, stop có thể được kiểm tra lại trong cùng nến.

Trong mẫu strict entry bar, râu M1 có thể được xem là stop ngay tại nến Entry/Add. Trong mẫu không strict, stop chỉ được kiểm tra bằng close ở nến timeframe chính trong một số bước.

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
