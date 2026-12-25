# Kiểm thử

Tài liệu này quy định cách chạy test và tiêu chí nghiệm thu.

## Cấu trúc

- `Tests/Unit/`: test công thức và quy tắc đơn giản.
- `Tests/Scenarios/`: test state machine, replay và ambiguity.
- `Tests/Integration/`: checklist MT5/EA và Strategy Tester presets.
- `Tests/TestSupport.mqh`: helper assertion và fixture chung.
- `Tests/RESULTS.md`: log kết quả chạy.

## Test unit

| Script | Phạm vi |
|---|---|
| `TestTurtleN.mq5` | khởi tạo N, gap True Range và Wilder update |
| `TestDonchian.mq5` | kênh 20/55 và Exit 10/20, loại trừ nến hiện tại |
| `TestUnitSizing.mq5` | công thức lot, tick, volume step/min/max |
| `TestTurtleRules.mq5` | độ dài kênh, Failsafe và Unit limit |
| `TestExecutionTypes.mq5` | enum, evidence/result initialization và text trace |
| `TestIndicatorRenderer.mq5` | label code, direction color và stop text của renderer |
| `TestIndicatorReplay.mq5` | context và replay start mode cho PRESENT/HISTORICAL |
| `TestBrokerReconcile.mq5` | flat conflict và missing-unit stop reconciliation |
| `TestTurtleState.mq5` | State/VirtualState/TurtleBar default invariants |
| `TestStatePersistence.mq5` | persisted runtime validation |
| `TestUnitRunner.mq5` | danh sách và entry point unit suite manual |
| Public replay API test | `TurtleReplayHistoricalPublic`, `TurtleReplayM1Public` và broker execution result |
| Engine separation | Engine không chứa implementation historical/M1; các implementation nằm trong module riêng |

Test unit không gọi lệnh broker.

## Test scenarios

| Script | Phạm vi |
|---|---|
| `TestEntry.mq5` | entry dài/ngắn, System 1 filter, Failsafe |
| `TestAdd.mq5` | nhồi 0.5N và giới hạn 4 Unit |
| `TestStop.mq5` | stop một phần, Exit kênh, reversal |
| `TestAmbiguousOHLC.mq5` | gap, OHLC cùng nến, M1 mismatch và empty history |
| `TestVirtualTrade.mq5` | virtual System 1 qua M1 và live tick |
| `TestHistoricalMode.mq5` | public HISTORICAL replay evidence và state shape |
| `TestScenarioRunner.mq5` | danh sách và entry point scenario suite manual |

## Execution semantics

Các scenario bắt buộc cho execution semantics được định nghĩa trong
[Execution Semantics Blueprint](../blueprints/execution-semantics-blueprint.md):
TC203–TC215.

Test execution phải assert:

- evidence status;
- evidence source;
- unavailable reason;
- policy được áp dụng;
- state trước/sau;
- execution events được tạo ra.

Không test nào được mặc định `Entry -> Stop` hoặc `Add -> Stop` chỉ vì OHLC
chứa các mức liên quan. Test OHLC legacy phải ghi rõ đó là legacy policy,
không chứng minh fill thực tế.

Test của compatibility primitive `TurtleStepM1` không thay thế test của
`TurtleReplayM1Public`; test semantics bắt buộc phải chạy resolver và assert
evidence/policy trước khi state được mutate.

## Chạy trong MetaTrader 5

1. Copy repo với cấu trúc `MQL5\Include\Turtle\` và `MQL5\Scripts\Tests\`.
2. Compile từng script trong `Tests/Unit/` và `Tests/Scenarios/`.
3. Chạy script trên Navigator; không bật trading.
4. Kiểm tra `PASS`/`FAIL` và tổng kết trong tab Experts.
5. Ghi kết quả vào `Tests/RESULTS.md`.

Thay đổi công thức sizing phải có test unit riêng chứng minh:

- lot giảm đúng khi stop/risk distance tăng, với khoảng stop ban đầu là `2N`;
- với cùng N/tick specs/risk, lot theo 2N bằng đúng một nửa lot theo công thức 1N;
- volume step được làm tròn xuống;
- volume dưới min trả về 0;
- volume vượt max bị clamp;
- tick size/tick value loss được áp dụng.

## Integration

Chạy [ManualIntegration.md](../Tests/Integration/ManualIntegration.md) trên demo/test environment.

Checklist bắt buộc:

- indicator xử lý thiếu M1 và mismatch OHLC;
- timeframe đổi không giữ state sai;
- live tick xác định Entry/Stop thay vì primary OHLC;
- broker fill/deal xác nhận trước khi EA advance state;
- request/partial/placed không được ghi là fill verified;
- stop/freeze level không đủ thì không gửi lệnh;
- Hedge và Netting quản lý position đúng;
- restart/reattach không nhận position ngoài state;
- Strategy Tester preset không lấy state từ lần chạy trước.

Chi tiết EA và preset nằm trong `Tests/Integration/`.

## Tiêu chí nghiệm thu

Một thay đổi được chấp nhận khi:

1. Tất cả test unit/scenario liên quan đều `PASS`.
2. Không có FAIL hoặc `EMPTY_VALUE` ngoài fixture mong đợi.
3. Test hiệu chỉnh sizing không làm tăng lot tại khoảng stop dài hơn nếu công thức cũ không được thiết kế lại có chủ đích.
4. Integration demo không có silent stop widening hoặc order không được bảo vệ.
5. Gap, stop và ambiguity đều được log hoặc kiểm thử có giá trị fill mong đợi.
6. README và tài liệu trong `docs/` không mâu thuẫn với implementation.
