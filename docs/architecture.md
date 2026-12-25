# Kiến trúc

## Mục tiêu

Hệ thống cung cấp ba đầu ra dùng chung:

- mô phỏng chiến lược trong indicator;
- quản lý lệnh live trong EA;
- kiểm thử đơn vị và kịch bản replay.

Các luồng dùng chung logic domain/engine trong `Include/Turtle/`; phần adapter chart và broker chỉ thay đổi cách lấy dữ liệu và gửi lệnh.

## Phân lớp module

### Domain

- `Domain/TurtleTypes.mqh`: enum System và tham số runtime chung.
- `Domain/TurtleRules.mqh`: độ dài kênh, chu kỳ N, số Unit tối đa và mốc Failsafe.
- `Domain/TurtleState.mqh`: trạng thái vị thế, lệnh virtual và kết quả của một nến.

Domain không đọc chart, symbol hoặc tài khoản broker.

### Indicators

- `Indicators/Donchian.mqh`: hàm lấy đỉnh/đáy Donchian loại trừ nến hiện tại.
- `Indicators/TurtleN.mqh`: tính True Range và N Wilder 20 nến.

Các hàm này chỉ nhận dữ liệu OHLC hoặc giá trị đã nạp.

### Engine

- `Engine/TurtleEngine.mqh`: điều phối vòng đời Entry, Add, Stop, Exit và đảo chiều.
- `Engine/VirtualTrade.mqh`: mô phỏng lệnh virtual System 1 để xác định breakout kế tiếp được nhận hay bỏ qua.
- `Engine/PositionManager.mqh`: thao tác giảm Unit và ghi kết quả stop.

Engine không trực tiếp gọi order trade API hoặc buffer indicator.

### Risk

- `Risk/UnitSizing.mqh`: tính khối lượng Unit từ equity, risk input và thông số tick/lot.
- Công thức dùng khoảng stop `2N` làm cơ sở rủi ro, theo quy tắc Turtle gốc. Đây phải được kiểm thử ở mức unit để bảo đảm lot tương ứng với rủi ro tối đa tại stop ban đầu.

### Adapters

- `Indicators/Turtle/Turtle.mq5`: hiển thị buffer, nhãn, trạng thái, replay M1 và cảnh báo.
- `Experts/Turtle/TurtleEA.mq5`: tick live, xác nhận quote, tạo/sửa/đóng lệnh, persistence và broker stop/freeze checks.

## Phụ thuộc

Thứ tự phụ thuộc mong muốn:

```text
Types -> Rules -> State
Rules + State -> Indicators
Rules + State -> Engine
Risk <- (không phụ thuộc engine)
TurtleEngine -> Indicator/Position/Virtual modules
Indicator adapter -> TurtleEngine
EA adapter -> TurtleEngine + Risk
Tests -> public module functions
```

Quy tắc phụ thuộc:

1. Không import adapter (`.mq5`) từ module dùng chung.
2. Engine không gọi `CTrade` hoặc hàm lấy dữ liệu broker.
3. Indicator và EA không sao chép công thức chiến lược vào adapter nếu công thức đã thuộc Engine.
4. Thay đổi state/rules phải cập nhật cả hai adapter nếu ảnh hưởng hành vi hiển thị hoặc broker.

## Luồng chính

### Indicator/replay

1. Tính kênh Entry/Exit và N từ nến timeframe chính đã đóng.
2. Đối chiếu OHLC primary bar với M1 history.
3. Replay M1 cho Entry, Add, Stop và Exit.
4. Cập nhật State và TurtleBar.
5. Ghi buffer, nhãn và trạng thái vào chart.

### EA live

1. Khởi tạo/khôi phục state và xác thực cấu hình.
2. Xây dựng N và kênh từ nến timeframe chính.
3. Xử lý tick live để xác định Entry/Add/Stop/Exit.
4. Kiểm tra stop/freeze level trước khi gửi hoặc sửa lệnh.
5. Đồng bộ hedge/netting position và lưu state.

Indicator và EA chia luật Entry/Add/Stop nhưng khác nguồn giá: replay M1 cho indicator, tick live và fill broker cho EA.
