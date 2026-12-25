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
- `Domain/ExecutionTypes.mqh`: evidence status/source, policy, unavailable reason,
  ExecutionEvent và ExecutionResult.
- `Domain/TurtleRules.mqh`: độ dài kênh, chu kỳ N, số Unit tối đa và mốc Failsafe.
- `Domain/TurtleState.mqh`: trạng thái vị thế, lệnh virtual và kết quả của một nến.

Domain không đọc chart, symbol hoặc tài khoản broker.

### Indicators

- `Indicators/Donchian.mqh`: hàm lấy đỉnh/đáy Donchian loại trừ nến hiện tại.
- `Indicators/TurtleN.mqh`: tính True Range và N Wilder 20 nến.
- `Adapter/IndicatorRenderer.mqh`: cấu hình plot, buffer empty, label queue,
  collision layout, live channel/stop labels và object cleanup.
- `Adapter/IndicatorReplay.mqh`: mode context, replay lookback và điều hướng
  PRESENT/HISTORICAL cho indicator.

Các hàm này chỉ nhận dữ liệu OHLC hoặc giá trị đã nạp.

### Engine

- `Engine/TurtleEngine.mqh`: điều phối vòng đời Entry, Add, Stop, Exit và đảo chiều.
- `Engine/ExecutionEventBuilder.mqh`: capture state snapshot, so sánh trước/sau
  và append ExecutionEvent chung.
- `Engine/TurtleHistoricalReplay.mqh`: replay OHLC visualization cho mode
  HISTORICAL.
- `Engine/TurtleM1ReplayCompatibility.mqh`: primitive M1 compatibility cho test
  cũ; production adapter dùng public M1 replay API.
- `Engine/ExecutionResolver.mqh`: chuyển market evidence thành ExecutionResult
  hoặc kết quả không xác định.
- `Engine/ExecutionEventBuilder.mqh`: snapshot state trước/sau, so sánh thay đổi
  và append ExecutionEvent dùng chung cho replay/broker.
- `Engine/VirtualTrade.mqh`: mô phỏng lệnh virtual System 1 để xác định breakout kế tiếp được nhận hay bỏ qua.
- `Engine/PositionManager.mqh`: thao tác giảm Unit và ghi kết quả stop.

### Broker modules

- `Broker/TurtleStatePersistence.mqh`: key, save/load và validation persisted
  State. EA chỉ capture/restore runtime.
- `Broker/TurtleBrokerReconcile.mqh`: reconcile flat/netting/hedging position
  verdict và missing Unit stop check.
- `Broker/TurtleBrokerTrade.mqh`: CTrade request/result, entry/add/modify/close
  wrapper và fill confirmation.

Engine không trực tiếp gọi order trade API hoặc buffer indicator.
TurtleEngine không suy ra thứ tự giữa các event sau khi đã nhận dữ liệu;
thứ tự thuộc ExecutionResolver hoặc broker confirmation.

Public replay API:

- `TurtleReplayHistoricalPublic` cho visualization OHLC-only.
- `TurtleReplayM1Public` cho replay M1 evidence.
- `TurtleRecordBrokerExecutionPublic` cho broker-confirmed execution event.

Internal primitive `TurtleStepM1` và snapshot/append helpers không được adapter
production gọi trực tiếp. Primitive compatibility được giữ cho scenario test
cũ; adapter production chỉ gọi public replay/broker API.

OHLC historical implementation đã được tách khỏi `TurtleEngine.mqh` sang
`Engine/TurtleHistoricalReplay.mqh`. M1 compatibility primitive được tách sang
`Engine/TurtleM1ReplayCompatibility.mqh`. `TurtleEngine.mqh` chỉ orchestrate
resolver, public replay và execution event.

Legacy primary-bar OHLC-only step không được compile mặc định.
`TurtleStepLegacyOHLCOnly` chỉ tồn tại khi
`TURTLE_ALLOW_LEGACY_OHLC_ONLY` được define rõ ràng, và không được adapter
indicator/EA gọi. `TurtleStepM1` là compatibility primitive; production path
dùng `TurtleStepM1Resolved`.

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
