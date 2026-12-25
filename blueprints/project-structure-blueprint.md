# Blueprint -- Project Structure

## 1. Mục tiêu

Tài liệu này quy định cách tổ chức repository Turtle để:

- mỗi module có một trách nhiệm rõ;
- adapter chart, EA và broker không chứa chiến lược trùng lặp;
- Engine chỉ expose API replay/execution công khai;
- dữ liệu OHLC/M1/tick/broker không bị trộn với state domain;
- test có thể chạy theo unit, scenario và integration;
- refactor không tạo phụ thuộc vòng hoặc module “god file”.

Blueprint này mô tả cấu trúc mục tiêu. Các file legacy tạm thời được ghi
và phải đạt criteria migration trước khi loại bỏ.

Tài liệu liên quan:

- [Execution Semantics Blueprint](./execution-semantics-blueprint.md)
- [Kiến trúc runtime](../docs/architecture.md)

## 2. Cấu trúc repository mục tiêu

```text
Turtle/
├── Include/
│   └── Turtle/
│       ├── Domain/
│       │   ├── TurtleTypes.mqh
│       │   ├── TurtleRules.mqh
│       │   ├── TurtleState.mqh
│       │   └── ExecutionTypes.mqh
│       ├── Indicators/
│       │   ├── Donchian.mqh
│       │   └── TurtleN.mqh
│       ├── Engine/
│       │   ├── TurtleEngine.mqh
│       │   ├── ExecutionResolver.mqh
│       │   ├── ExecutionEventBuilder.mqh
│       │   ├── TurtleM1Replay.mqh
│       │   ├── TurtleHistoricalReplay.mqh
│       │   ├── TurtleM1ReplayCompatibility.mqh
│       │   ├── VirtualTrade.mqh
│       │   └── PositionManager.mqh
│       ├── Adapter/
│       │   ├── IndicatorReplay.mqh
│       │   └── IndicatorRenderer.mqh
│       ├── Broker/
│       │   ├── TurtleStatePersistence.mqh
│       │   └── TurtleBrokerReconcile.mqh
│       └── Risk/
│           └── UnitSizing.mqh
├── Indicators/
│   └── Turtle/
│       └── Turtle.mq5
├── Experts/
│   └── Turtle/
│       └── TurtleEA.mq5
├── Tests/
│   ├── TestSupport.mqh
│   ├── Unit/
│   ├── Scenarios/
│   └── Integration/
├── docs/
└── blueprints/
```

Cấu trúc trên là mapping trực tiếp sang thư mục MQL5:

```text
MQL5\Include\Turtle\
MQL5\Indicators\Turtle\
MQL5\Experts\Turtle\
MQL5\Scripts\Tests\
```

## 3. Phân lớp trách nhiệm

### 3.1 Domain

Domain chứa type và state thuần, không biết chart, MQL order API, terminal
Global Variable hoặc file adapter.

#### TurtleTypes.mqh

- enum System;
- tham số runtime chung;
- execution mode;
- không chứa state mutate.

#### TurtleRules.mqh

- độ dài kênh;
- fail-safe period;
- số Unit tối đa;
- rule constant thuần.

#### TurtleState.mqh

- Turtle State;
- Virtual Trade State;
- TurtleBar compatibility shape;
- không đọc dữ liệu thị trường hoặc broker.

#### ExecutionTypes.mqh

- Evidence status/source/policy;
- unavailable reason;
- ExecutionEvent;
- ExecutionStateSnapshot;
- ExecutionResult.

### 3.2 Indicators

Các module indicator thuần chỉ nhận OHLC hoặc giá trị đã nạp.

#### Donchian.mqh

- tính Entry/Exit channel;
- loại nến hiện tại;
- không biết state hoặc execution evidence.

#### TurtleN.mqh

- tính True Range;
- N Wilder 20 nến;
- không biết position, broker hoặc chart label.

### 3.3 Engine

Engine không gọi `CTrade`, không gọi chart object API và không gọi
terminal Global Variable.

#### TurtleEngine.mqh

Chỉ gồm public facade và orchestration:

- `TurtleReplayHistoricalPublic`;
- `TurtleReplayM1Public`;
- `TurtleRecordBrokerExecutionPublic`;
- M1 aggregation compatibility check.

`TurtleEngine.mqh` không chứa implementation OHLC state machine hoặc
M1 primitive state machine. State snapshot, so sánh state trước/sau và
execution event được cung cấp bởi `ExecutionEventBuilder.mqh`.

#### ExecutionEventBuilder.mqh

- capture `ExecutionStateSnapshot`;
- so sánh snapshot trước/sau;
- append `ExecutionEvent` vào `ExecutionResult`;
- là helper duy nhất cho snapshot/event trong Engine.
- Engine, M1 Replay và Broker record phải dùng helper này; không duplicate
  implementation.

#### ExecutionResolver.mqh

- kiểm tra M1;
- tạo evidence;
- xác định ambiguity/unavailable;
- trả ExecutionResult;
- không mutate Turtle State.

#### TurtleHistoricalReplay.mqh

- OHLC-only historical visualization;
- đánh dấu evidence `PRIMARY_OHLC/AMBIGUOUS`;
- không xem là fill thực;
- không được adapter live EA gọi.

#### TurtleM1Replay.mqh

- apply resolved M1 replay;
- mutate Turtle State chỉ sau evidence cho phép;
- dùng `ExecutionEventBuilder.mqh` để snapshot và append event;
- trả ExecutionResult cho public `TurtleReplayM1Public`.

#### TurtleM1ReplayCompatibility.mqh

- compatibility primitive cho test hiện tại;
- không được indicator/EA production gọi trực tiếp;
- production phải đi qua `TurtleReplayM1Public`.

#### VirtualTrade.mqh

- System 1 virtual position;
- virtual win/loss filter;
- virtual stop/channel close.

#### PositionManager.mqh

- giảm Unit;
- ghi stop/exit result;
- không đọc broker hoặc UI.

### 3.4 Adapter

Adapter chỉ chuyển dữ liệu adapter sang engine hoặc buffer/event sang UI.

#### IndicatorReplay.mqh

- PRESENT/HISTORICAL replay dispatch;
- replay lookback;
- M1 retry context;
- không chứa label layout.

#### IndicatorRenderer.mqh

- plot/buffer configuration;
- chart labels;
- live channel/stop labels;
- label collision layout;
- object cleanup;
- không đổi Turtle State hoặc execution evidence.

### 3.5 Broker

Broker module không dùng trong domain hoặc indicator.

#### TurtleStatePersistence.mqh

- tạo state key theo symbol/server/account/timeframe/system/magic;
- save/load Terminal Global Variables;
- validate persisted runtime;
- Strategy Tester không persist state.
- EA capture/restore state qua module này.

#### TurtleBrokerReconcile.mqh

- flat conflict;
- netting mismatch/missing;
- hedging foreign/missing/count mismatch;
- Unit missing và stop reached verdict;
- không mutate broker position hoặc Turtle State.

### 3.6 Risk

#### UnitSizing.mqh

- lot sizing;
- tick value/tick size;
- volume step/min/max;
- không import Engine hoặc broker adapter.

### 3.7 Adapters top-level

#### Indicators/Turtle/Turtle.mq5

- lifecycle indicator;
- input mode PRESENT/HISTORICAL;
- copy OHLC;
- gọi Engine/public replay;
- gọi IndicatorReplay/Renderer;
- không implement state strategy.

#### Experts/Turtle/TurtleEA.mq5

- tick live;
- broker trade API;
- broker confirmation;
- persistence/reconcile call;
- không implement replay OHLC hoặc renderer.

## 4. Dependency graph

```text
Domain
  ^  ^  ^
  |  |  |
  |  +-- Indicators
  |
  +----- Engine
           |
           +-- ExecutionResolver
           +-- HistoricalReplay
           +-- M1Compatibility
           +-- VirtualTrade
           +-- PositionManager

Indicator Adapter
  -> Adapter/IndicatorReplay
  -> Adapter/IndicatorRenderer
  -> Engine

EA Adapter
  -> Engine
  -> Risk
  -> Broker/Persistence
  -> Broker/Reconcile

Tests
  -> public domain/engine functions
  -> adapter unit helpers
```

Quy tắc định hướng dependency:

1. Domain không import Engine, Adapter hoặc Broker.
2. Indicators không import Broker hoặc Adapter.
3. Engine không import chart object API hoặc `CTrade`.
4. Engine không import Indicator adapter hoặc EA adapter.
5. Adapter không import adapter khác trừ module renderer/replay dùng chung.
6. Broker module không import Indicator adapter.
7. EA có thể import Engine, Risk, Broker và Domain; không import
   Historical Replay implementation trực tiếp.
8. Indicator có thể import Engine, Risk, Adapter; không import broker module.

## 5. Public API

Mọi adapter production phải ưu tiên API công khai sau:

```text
TurtleReplayHistoricalPublic(...)
TurtleReplayM1Public(...)
TurtleRecordBrokerExecutionPublic(...)
TurtleM1MatchesPrimaryBar(...)
TurtlePersistenceSave(...)
TurtlePersistenceLoad(...)
TurtleReconcileNettingPosition(...)
TurtleReconcileHedgingPositions(...)
TurtleReconcileUnitMissingStopReached(...)
TurtleUnitLots(...)
```

Adapter không được gọi:

- `TurtleHistoricalReplayStep`;
- `TurtleStepM1`;
- `TurtleExecutionSnapshotCapture`;
- `TurtleExecutionAppendEvent`;
- `TurtleExecutionStateChanged`;
- persistence/global variable implementation nội bộ.

Các hàm internal có thể tồn tại trong Engine module nhưng không là public
contract của adapter.

## 6. Replay modes

### PRESENT

- replay M1 mặc định trong cửa sổ gần nhất;
- lookback mặc định 55 ngày;
- evidence status được trả từ resolver;
- missing/discontinuity/mismatch không advance state;
- execution event chỉ được tạo khi evidence cho phép.

### HISTORICAL

- replay OHLC toàn lịch sử;
- không CopyRates M1;
- không xem fill là execution evidence;
- evidence source `PRIMARY_OHLC`;
- evidence status mặc định `AMBIGUOUS`;
- chỉ dùng visualization/backtest OHLC, không là broker fill proof.

Chế độ phải được hiển thị rõ trong Input, Comment, label và log.
Không được ẩn swap giữa PRESENT và HISTORICAL.

## 7. Execution và state ownership

Một module chỉ được mutate một loại state:

| Module | State được mutate |
|---|---|
| ExecutionResolver | không mutate Turtle State |
| TurtleEngine | public facade, execution event và ExecutionResult |
| TurtleM1Replay | Turtle State và ExecutionResult cho replay M1 |
| ExecutionEventBuilder | không mutate Turtle State; tạo snapshot/event |
| HistoricalReplay | visualization State |
| EA live | broker-confirmed Turtle State |
| Persistence | snapshot serialization |
| Reconcile | không mutate, chỉ trả verdict |
| IndicatorReplay | orchestration state giữa bar |
| IndicatorRenderer | chart object/buffer, không mutate Turtle State |

Broker fill/deal chỉ được ghi `VERIFIED` sau confirmation.
Broker request chưa có fill ghi `UNAVAILABLE`.
M1 OHLC không được lấy làm fill thực.

## 8. Quy tắc file size và responsibility

Không module nào được gánh ba nhóm trách nhiệm:

- market replay;
- chart rendering;
- broker trade/persistence.

Ngưỡng kiến nghị:

- Engine facade: chỉ public API/orchestration;
- Engine implementation module: một state machine hoặc evidence concern;
- Indicator `.mq5`: lifecycle và wiring, không > 300–400 LOC;
- EA `.mq5`: tick/orchestrator, persistence/reconcile bằng module riêng;
- Renderer: không import Engine hoặc Domain state mutator;
- Replay adapter: không xử lý label layout.

Nếu một file vượt ngưỡng hoặc có nhiều include domain song song, module phải
được tách trước khi thêm feature.

## 9. Kế hoạch migration

### Giai đoạn 1 — Domain and evidence

- **Trạng thái: IMPLEMENTED**
- Evidence/Source/Policy/Reason enum đã thống nhất.
- Evidence và ExecutionResult có validator.
- State snapshot và event data contract đã được thống nhất.
- Test unit assert valid/invalid evidence và state-change invariant.
- Domain không import Engine, Adapter hoặc Broker.

- thống nhất ExecutionTypes;
- test enum/data contract;
- không thay đổi behavior.

### Giai đoạn 2 — Engine split

- **Trạng thái: IMPLEMENTED**
- Historical replay nằm trong `TurtleHistoricalReplay.mqh`.
- M1 resolved replay nằm trong `TurtleM1Replay.mqh`.
- M1 compatibility primitive chỉ tồn tại cho test, không import trong production Engine.
- `TurtleEngine.mqh` orchestrate public replay/broker API và execution event.
- Scenario execution tests đã chuyển sang `TurtleReplayM1Public`.

- tách Historical Replay;
- tách M1 compatibility primitive;
- Engine chỉ public/API orchestration;
- adapter chuyển sang public API.

### Giai đoạn 3 — Adapter split

- **Trạng thái: IMPLEMENTED**
- `Turtle.mq5` chỉ giữ lifecycle, input, gọi replay/renderer và báo cáo hiện tại.
- `IndicatorReplay.mqh` owns PRESENT/HISTORICAL/display-only replay.
- `IndicatorRenderer.mqh` owns plot, label, buffer cleanup và live layout.
- Replay and renderer được include tự đầy đủ, không phụ thuộc thứ tự biến toàn cục.

- tách IndicatorRenderer;
- tách IndicatorReplay;
- OnCalculate chỉ lifecycle + dispatch.

### Giai đoạn 4 — Broker split

- **Trạng thái: IMPLEMENTED**
- `TurtleBrokerTrade.mqh` owns CTrade request/result/modify/close helpers.
- EA no longer calls `Buy/Sell/PositionModify/PositionClose` directly.
- Persistence and reconcile remain in dedicated broker modules.
- Broker trade result requires fill price for fill-confirmed result.

- tách Persistence;
- tách Reconcile;
- EA chỉ capture/restore và process broker verdict.

### Giai đoạn 5 — Cleanup

- **Trạng thái: IMPLEMENTED**
- Legacy persistence implementation đã bị loại khỏi EA.
- Compatibility M1 primitive chỉ include trong `Tests/TestSupport.mqh`.
- Production Engine no longer includes compatibility primitive.
- README/docs đã đồng bộ cấu trúc module mới.

- loại compatibility primitive khỏi production include;
- loại legacy OHLC body khỏi Engine;
- xóa duplicate test API;
- cập nhật README/docs;
- compile toàn bộ unit/scenario scripts.

Không migration nào được xem hoàn tất nếu vẫn còn:

- M1 primitive call trong Indicator/EA production;
- Global Variable code trong EA;
- reconciliation logic duplicate trong EA;
- OHLC implementation trong Engine core;
- label/layout code trong replay module.

## 10. Kế hoạch test theo module

### Unit

- TurtleN;
- Donchian;
- Rules;
- UnitSizing;
- ExecutionTypes;
- IndicatorRenderer;
- IndicatorReplay;
- BrokerReconcile;
- Persistence validation.
- Turtle State defaults.

### Scenario

- Entry/Add/Stop/Exit;
- ambiguity TC203–TC215;
- M1 missing/discontinuity/mismatch;
- historical OHLC;
- present M1;
- broker confirmation.

### Integration

- **Trạng thái source: IMPLEMENTED**
- Static checker verifies presets and public module contracts.
- Demo/Strategy Tester runtime: PENDING environment validation.

- indicator PRESENT;
- indicator HISTORICAL;
- chart label layout;
- EA hedge/netting;
- restart/re-attach;
- stop/freeze broker check;
- Strategy Tester independence.

#### Integration matrix

| Area | Evidence required | Pass condition | Blocker |
|---|---|---|---|
| Indicator PRESENT | M1 copy result, aggregate match, gap trace | Replay resumes in 55-day window and no fill beyond evidence | Missing/discontinuous M1 |
| Indicator HISTORICAL | `PRIMARY_OHLC/AMBIGUOUS` status | Full chart draws; no broker fill claim | None for visualization |
| Chart labels | Created/moved object state | Entry/Add/Stop/Exit and live labels do not overlap | Layout/text size error |
| EA Entry/Add | Deal ticket, fill price, retcode | State mutates only after confirmed fill | No fill/unknown confirmation |
| EA close | Deal ticket or reconciled broker state | State removes only confirmed positions | Partial/placed confirmation |
| EA hedge | Position ticket/volume/direction per Unit | Saved Units match positions exactly | Foreign/missing/mismatched position |
| EA netting | Aggregate volume/direction/SL | Protective stop matches aggregate policy | Position mismatch |
| Restart | Saved key, ticket/state, broker positions | Reattach restores or halts safely | State mismatch |
| Broker stop/freeze | Stops/freeze level, tick size, quote | Reject before send; no silent stop widening | Stop/Trade retcode |
| Strategy Tester | Symbol/timeframe/preset/date/M1 seed | Independent run state | Saved state leak |

## 11. Tiêu chí hoàn thành

Cấu trúc được xem là hoàn tất khi:

1. Không module production import adapter `.mq5`.
2. Engine không chứa historical/M1 compatibility implementation.
3. Indicator `.mq5` không chứa label/layout implementation.
4. EA không chứa Global Variable persistence implementation.
5. EA không chứa reconciliation state machine duplicate.
6. PRESENT và HISTORICAL được đánh dấu rõ ở UI/log.
7. Public API là đường duy nhất adapter production sử dụng.
8. Test unit/scenario/integration liên quan đều PASS.
9. README/docs không mâu thuẫn cấu trúc thực tế.
10. Không có circular include dependency.
