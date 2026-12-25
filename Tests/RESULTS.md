# Kết quả kiểm thử

Ghi lại kết quả chạy từng script sau mỗi lần kiểm thử.

| Ngày | Môi trường | Script | Passed | Failed | Ghi chú |
|---|---|---|---:|---:|---|
| 2026-12-25 | Static workspace validation | Integration preset/source checks | 0 | 0 | PASS. Verified both preset files, resolved M1 indicator path, legacy OHLC guard, ExecutionTypes and ExecutionResolver files, plus broker confirmation symbols. MetaTrader 5/MetaEditor not found, so demo/Strategy Tester runtime checks remain pending. |
| 2026-12-25 | Source validation | M1 unavailable/discontinuity diagnostics | 0 | 0 | PASS static. Added missing-M1 hint with CopyRates error and detailed first M1 gap trace. Runtime demo replay remains expected to block until M1 history is continuous. |
| 2026-12-25 | Source validation | Indicator rendering on M1 block | 0 | 0 | PASS static. Replay-block branches now preserve Entry/Exit channel buffers and N-buffer, and the indicator no longer clears buffers from the blocked replay index. M1/EA replay remains blocked until evidence is available. |
| 2026-12-25 | Source validation | M1 asynchronous retry timer | 0 | 0 | PASS static. Added `InpM1RetrySeconds`, timer retry request, chart redraw, and replay resume on subsequent M1 availability. Real MT5 runtime validation remains pending. |
| 2026-12-25 | Source validation | Full chart drawing after replay block | 0 | 0 | PASS static. Added display-only buffer pass for bars after the first unavailable M1; replay state remains blocked but Entry/Exit/N channels continue to the latest bar. Real MT5 runtime validation remains pending. |
| 2026-12-25 | Source validation | 55-day M1 replay lookback | 0 | 0 | PASS static. Added `InpReplayLookbackDays=55`, replay start index, precomputed N, and display-only bars before the window. Real MT5 runtime validation remains pending. |
| 2026-12-25 | Source validation | PRESENT/HISTORICAL mode split | 0 | 0 | PASS static. Added execution mode enum, PRESENT M1 replay, HISTORICAL full-chart OHLC visualization, mode-specific timer behavior, and setup labels for historical mode. Real MT5 runtime validation remains pending. |
