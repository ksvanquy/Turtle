# Blueprint -- Execution Semantics

## 1. Mục tiêu

Quy định rõ cách Engine xử lý Entry, Add, Stop và Exit khi dữ liệu OHLC
không xác định được thứ tự biến động giá.

Blueprint này là đặc tả bắt buộc cho implementation; behavior OHLC-only,
backtest M1, replay tick và live broker được tách biệt nhưng chia cùng data
contract và event model.

Các từ "bắt buộc", "không được", "phải" trong tài liệu này mang nghĩa
normative. Các mô tả implementation hiện tại không được thay thế chính tả
này nếu hai tài liệu mâu thuẫn; implementation phải được cập nhật hoặc đánh
dấu rõ là legacy mode.

## 1.1 Khóa đặc tả

Đặc tả execution semantics được khóa khi:

1. `ExecutionEvidenceStatus`, evidence source, unavailable reason và policy
   enum đã được thống nhất.
2. Data contract giữa resolver và engine đã được test bằng fixture.
3. TC203–TC215 đã có expected evidence và state mutation.
4. Live EA không advance state trước broker confirmation.
5. Legacy OHLC-only được đánh dấu và không là path mặc định.

## 2. Nguyên tắc thiết kế

-   Không suy diễn thứ tự sự kiện từ OHLC.
-   Không mặc định Entry xảy ra trước Stop hoặc Add xảy ra trước Stop.
-   Phân biệt mô phỏng lịch sử và khớp lệnh thực tế.
-   Mọi trường hợp không đủ bằng chứng phải được đánh dấu rõ ràng.
-   Mọi quyết định replay phải có evidence source, evidence status và
    policy đã áp dụng.
-   Không được âm thầm chọn đường đi thuận lợi hoặc bất lợi khi dữ liệu
    không chứng minh thứ tự.
-   Legacy OHLC-only chỉ được giữ làm mode phụ trợ có cờ rõ ràng; không được
    gọi mặc định bởi replay M1 hoặc live EA.
-   Mỗi ExecutionEvent chỉ được tạo ra từ một ExecutionDecision hợp lệ.

## 3. Execution Evidence

  Trạng thái      Ý nghĩa
  --------------- ---------------------------------------------------------
  `VERIFIED`      Có bằng chứng xác định thứ tự hoặc fill đã được xác nhận.
  `AMBIGUOUS`     Có nhiều thứ tự hoặc kết quả hợp lệ.
  `UNAVAILABLE`   Thiếu dữ liệu hoặc dữ liệu không liên tục/không khớp.

Evidence source bắt buộc thuộc một trong các loại sau:

  Source             Ý nghĩa
  ------------------ -------------------------------------------------------
  `PRIMARY_OHLC`     OHLC của timeframe chính.
  `M1_OHLC`          Chuỗi OHLC M1 đã phủ đủ và khớp timeframe chính.
  `TICK_HISTORY`     Tick/lịch sử dữ liệu có timestamp đủ độ phân giải.
  `LIVE_QUOTE`       Quote bid/ask live tại thời điểm xử lý.
  `BROKER_FILL`      Fill hoặc deal confirmation từ broker.
  `BROKER_STATE`     Trạng thái position/order đã reconcile.

`PRIMARY_OHLC` chỉ có thể xác nhận rằng một mức đã xuất hiện trong nến.
Không được dùng `PRIMARY_OHLC` để suy ra thứ tự Inside nến.

Một nến M1 có thể xác định thứ tự giữa các nến M1, nhưng OHLC bên trong
cùng M1 không xác nhận thứ tự `open/high/low/close`. Nếu dữ liệu tick không
tách các event trong cùng M1, evidence của cặp event đó là `AMBIGUOUS`.

## 4. ExecutionTypes.mqh

Module domain mới được dự kiến tại
`Include/Turtle/Domain/ExecutionTypes.mqh`.

Types tối thiểu:

```text
enum ENUM_EXECUTION_EVIDENCE_STATUS
  VERIFIED
  AMBIGUOUS
  UNAVAILABLE

enum ENUM_EXECUTION_EVIDENCE_SOURCE
  PRIMARY_OHLC
  M1_OHLC
  TICK_HISTORY
  LIVE_QUOTE
  BROKER_FILL
  BROKER_STATE

enum ENUM_EXECUTION_POLICY
  VERIFIED_ONLY
  CONSERVATIVE_BACKTEST
  BROKER_CONFIRMED

enum ENUM_EXECUTION_EVENT_TYPE
  ENTRY
  ADD
  STOP
  EXIT

enum ENUM_EXECUTION_UNAVAILABLE_REASON
  MISSING_M1
  M1_DISCONTINUITY
  M1_PRIMARY_MISMATCH
  MISSING_TICKS
  BROKER_CONFIRMATION_PENDING
  BROKER_FILL_UNKNOWN
  INSUFFICIENT_EVIDENCE
```

Mỗi evidence record phải chứa:

```text
ExecutionEvidence
  status
  source
  unavailableReason
  datetime sourceFrom
  datetime sourceTo
  string[]? verifiedSequence
  string[]? possibleSequences
```

MQL5 không bắt buộc dùng string array; implementation có thể dùng cấu trúc
tương đương hoặc danh sách EventId với ràng buộc append-only.

Mỗi resolver result phải chứa:

```text
ExecutionResult
  ExecutionEvidence evidence
  ENUM_EXECUTION_POLICY policy
  ExecutionEvent[] events
  bool stateChanged
  string trace
```

## 5. Luồng xử lý

``` text
Market Data
    |
    v
Execution Resolver
    |
    +--> Execution Evidence
    |         |
    |         v
    +----> Execution Decision
              |
              v
         TurtleEngine
              |
              v
      State Update / ExecutionEvents
```

Resolver chỉ được phép tạo event nếu evidence và policy cho phép event đó.
Engine không được tự suy ra thứ tự hay fill sau khi nhận ExecutionDecision.

## 6. Data contract

### 6.1 Đầu vào replay M1

```text
ResolveInput
  primaryBar Open/High/Low/Close/Time
  M1Rates[] M1
  TurtleState stateBefore
  TurtleParams params
  N
  entryHigh
  entryLow
  exitHigh
  exitLow
  evidenceSource
  policy
```

Replay M1 trước khi xử lý phải kiểm tra:

- có ít nhất một nến M1;
- M1 không gián đoạn;
- M1 phủ đủ khoảng thời gian primary bar;
- OHLC tổng hợp khớp primary bar trong tolerance đã công bố;
- first M1 open khớp primary open;
- last M1 close khớp primary close;
- dữ liệu cần seed đủ cho System 1.

Nếu fail, resolver trả `UNAVAILABLE` với reason tương ứng và không thay đổi
state.

### 6.2 Đầu vào live

Live EA bắt buộc lấy evidence từ tick/quote và broker. OHLC primary chỉ dùng
để refresh channels/N và không được coi là fill lịch sử.

Mỗi fill hoặc position reconciliation phải ghi nhận:

- deal/order/ticket;
- timestamp;
- direction;
- requested price;
- fill price;
- volume;
- broker result code;
- policy evidence source `BROKER_FILL` hoặc `BROKER_STATE`.

Nếu fill chưa được xác nhận, state không được advance dựa trên request thành
công.

## 7. ExecutionEvent

Mỗi event phải chứa tối thiểu:

```text
ExecutionEvent
  type
  direction
  unitIndex
  level
  fillPrice
  timestamp
  evidence
  policy
  stateBefore
  stateAfter
```

TurtleBar hoặc TurtleResult có thể giữ danh sách events; không chỉ ghi một
Add hoặc một Exit cuối cùng. Trường `TurtleBar` cũ không được giả định đủ để
truy vết nhiều Unit trong cùng nến.

## 8. Chính sách xử lý

  -------------------------------------------------------------------------
  Trường hợp                          Chính sách
  ----------------------------------- ---------------------------------------
  `VERIFIED`                          Xử lý đúng thứ tự đã xác định.

  `AMBIGUOUS`                         Không tự động suy ra thứ tự. Với
                                      `CONSERVATIVE_BACKTEST`, chỉ cập nhật
                                      phần state có thể xác định ở mọi
                                      sequence hợp lệ; phần phụ thuộc thứ tự
                                      phải ghi `AMBIGUOUS` và không đổi.

  `UNAVAILABLE`                       Không thay đổi state bởi event phụ
                                      thuộc dữ liệu thiếu.

  Broker xác nhận fill/deal          Cập nhật theo event thực tế đã được
                                      reconcile và đánh dấu `VERIFIED`.
  -------------------------------------------------------------------------

**Lưu ý:** Với backtest, chính sách xử lý `AMBIGUOUS` cần được cấu hình
và công bố rõ ràng. Không được âm thầm chọn một đường đi giá thuận lợi.

Chính sách mặc định cho historical replay là `VERIFIED_ONLY` hoặc
`CONSERVATIVE_BACKTEST`, không phải auto-best-fill. Repo phải tường minh
policy đang bật trong indicator, EA và test results.

Ví dụ:

- Entry và Stop trong cùng M1 không có tick evidence: state giữ
  `AMBIGUOUS`; không ghi nhận duy nhất `Entry -> Stop` hoặc `Stop -> Entry`.
- Entry verified trước Stop: tạo Entry rồi Stop.
- Stop verified trước Entry: không entry nếu vẫn held position có stop đã
  exit; nếu reversal được bật, chỉ tạo reversal theo thứ tự đã xác nhận.
- Add và Stop trong cùng M1 không có tick evidence: không shift stop cho
  Add; không ghi nhận duy nhất một sequence.
- Thứ tự Add khác nhau nhưng add level và stop cuối cùng giống nhau phải
  chỉ emit event đã xác nhận, không đoán event trung gian.

## 9. Gap

Gap không được dùng làm cơ chế mặc định suy ra thứ tự giữa các event.

Gap được coi là evidence xác định khi mức mở cửa đã vượt qua ranh giới theo
đúng hướng và không còn sequence nào đặt event sau khi gap đã xảy ra.

- Gap mua qua Entry: entry fill dùng open nếu open vượt Entry threshold.
- Gap bán qua Entry: entry fill dùng open nếu open vượt Entry threshold.
- Gap qua Stop: fill bị giới hạn từ open hoặc stop theo hướng bất lợi, theo
  rule gap hiện hành.
- Gap qua Exit: chỉ fill verified sau khi gap chạm Exit level.
- Gap vừa qua Entry vừa qua Stop: state và thứ tự phải được đánh dấu
  `AMBIGUOUS`, trừ khi live tick/broker fill xác nhận thứ tự.
- Gap qua nhiều mức Add: không được giả định tất cả Add đã fill; chỉ Add
  level có evidence hợp lệ mới được tạo.

## 10. Phạm vi triển khai dự kiến

``` text
Include/Turtle/
├── Domain/
│   ├── ExecutionTypes.mqh
│   └── TurtleState.mqh
└── Engine/
    ├── TurtleEngine.mqh
    ├── ExecutionResolver.mqh
    ├── ExecutionEventBuilder.mqh
    ├── TurtleM1Replay.mqh
    ├── TurtleHistoricalReplay.mqh
    └── TurtleM1ReplayCompatibility.mqh
```

-   `ExecutionTypes.mqh`: định nghĩa evidence status, source, policy,
    unavailable reason, event và resolver result.
-   `ExecutionResolver.mqh`: phân tích dữ liệu đầu vào, xác định sự kiện
    và mức độ tin cậy.
-   `ExecutionEventBuilder.mqh`: duy nhất xây snapshot, so sánh state và
    append ExecutionEvent.
-   `TurtleM1Replay.mqh`: apply resolved M1 replay và tạo execution result.
-   `TurtleHistoricalReplay.mqh`: visualization OHLC-only, không xác nhận fill.
-   `TurtleM1ReplayCompatibility.mqh`: primitive test-only, không là
    production public API.
-   `TurtleEngine.mqh`: cập nhật state theo ExecutionResult hợp lệ.
-   `TurtleEA.mq5`: tiếp nhận và phản ánh xác nhận giao dịch từ broker.

Đây là cấu trúc dự kiến; chỉ bổ sung module khi đặc tả và test đã thống
nhất.

## 11. Scenario tests bắt buộc

  Test     Tình huống cần kiểm tra                         Evidence mong đợi
  -------- ------------------------------------------------ ------------------
  TC203    Entry và Stop cùng nến                           AMBIGUOUS nếu
                                                            không có tick
  TC204b   Add và Stop mới cùng nến                         AMBIGUOUS nếu
                                                            không có tick
  TC208    Nhiều mức Add trong cùng nến                     VERIFIED từng Add
                                                            hoặc AMBIGUOUS
  TC209    Entry và Exit cùng nến                           AMBIGUOUS nếu
                                                            không có sequence
  TC210    Gap qua Entry                                    VERIFIED hoặc
                                                            AMBIGUOUS theo gap
  TC211    Gap qua Stop                                     Fill verified khi
                                                            live/broker
  TC212    Thiếu dữ liệu M1                                 UNAVAILABLE
  TC213    Dữ liệu M1 bị gián đoạn                         UNAVAILABLE
  TC214    Broker fill xác nhận sau request                 VERIFIED/BROKER_FILL
  TC215    Broker request thành công không có fill          UNAVAILABLE

Quy định bổ sung cho test:

- Không test nào mặc định thứ tự `Entry -> Stop` hoặc `Add -> Stop` chỉ dựa
  trên OHLC.
- Test legacy OHLC-only phải đặt tên/policy và không dùng để chứng minh fill
  thực.
- Test M1 chỉ được gọi khi aggregation khớp primary bar.
- Test tick/broker phải cung cấp timestamp, fill và ticket/deal evidence.
- Test được thêm cho `PRIMARY_OHLC -> AMBIGUOUS` và
  `BROKER_FILL -> VERIFIED`.

## 12. Tiêu chí hoàn thành

Không có test nào được mặc định thứ tự `Entry → Stop` hoặc `Add → Stop`
chỉ dựa trên OHLC.

Mỗi quyết định xử lý phải có đủ thông tin để truy vết:

- dữ liệu đầu vào được sử dụng;
- trạng thái bằng chứng (`VERIFIED`, `AMBIGUOUS` hoặc `UNAVAILABLE`);
- evidence source;
- unavailable reason, nếu có;
- chính sách đã áp dụng;
- sequence possible hoặc verified;
- ExecutionEvent và thay đổi state được tạo ra;
- request/confirmation/rejection từ broker, nếu liên quan.

Không thay đổi state ẩn khi evidence không đủ.

## 13. Thứ tự thực hiện

1.  Viết và thống nhất đặc tả Execution Semantics.
2.  Bổ sung `ExecutionTypes.mqh`.
3.  Bổ sung scenario tests TC203–TC215.
4.  Viết `ExecutionResolver`.
5.  Tích hợp với `TurtleEngine`.
6.  Loại bỏ hoặc đánh dấu legacy OHLC-only step.
7.  Tích hợp broker confirmation với `TurtleEA`.
8.  Kiểm thử integration demo/test environment.

**Phạm vi:** Chưa refactor toàn bộ kiến trúc hiện tại. Chỉ thay đổi
những phần cần thiết để thực thi đúng đặc tả.
