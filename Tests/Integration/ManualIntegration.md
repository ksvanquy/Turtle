# Manual MT5 integration checks

Run these checks with the compiled indicator in a demo/test environment. The indicator is a simulator and does not send orders.

1. **Timeframe change:** change the chart timeframe while the indicator has simulated state. Confirm channels, labels, buffers, and status are recalculated for the new timeframe.
2. **Missing M1 history:** run with incomplete M1 history. Confirm replay stops with a visible/logged reason and does not produce later signals from an unverified bar. Load the missing history and confirm replay can complete.
3. **M1 OHLC mismatch:** verify that a primary bar whose OHLC does not reconcile with its M1 bars blocks replay and reports the mismatch.
4. **Same-minute ambiguity:** confirm the simulator uses its documented conservative handling when the same M1 bar crosses multiple relevant levels; M1 OHLC does not establish order within that minute.
5. **Current bar:** observe an unfinished primary-timeframe bar and confirm its live state may change before the bar closes.
6. **Replay block rendering:** even when M1 is missing or discontinuous, confirm Entry/Exit channel lines and N remain visible for bars already calculated; replay events and signals remain stopped.
7. **M1 asynchronous retry:** set `InpM1RetrySeconds=2`, open a chart, and confirm the indicator retries the blocked M1 bar; if data arrives, replay resumes from the blocked bar and chart redraws. If the M1 gap remains (for example 300 seconds between consecutive M1 bars), replay remains `UNAVAILABLE/M1_DISCONTINUITY` and must not fall back to OHLC-only fill.
8. **Full chart drawing after replay block:** with M1 missing or discontinuous at any historical bar, confirm Entry/Exit channel lines and N continue across all later bars. Replay events before the block remain visible, while bars at/after the block show no Entry/Add/Stop/Exit state unless evidence becomes available and replay resumes.
9. **55-day replay window:** set `InpReplayLookbackDays=55`. Confirm bars older than the window are display-only and do not trigger M1 CopyRates replay; M1 availability limits outside the window do not block setup in the 55-day window.
10. **HISTORICAL mode:** set `InpExecutionMode=EXECUTION_MODE_HISTORICAL`. Confirm the indicator draws Entry/Add/Stop/Exit across the full available chart without CopyRates M1 or M1 retry. Confirm Comment and status explicitly mark the result as `PRIMARY_OHLC-only`.

## EA checks (demo account only)

Keep `InpEnableTrading=false` until the following checks pass on a demo account.

1. Confirm the EA refuses to initialize with insufficient primary-timeframe history or missing/mismatched M1 history needed to seed the System 1 virtual filter.
2. With trading disabled, confirm breakout events are logged but no order is sent.
3. Enable trading and verify a market Entry is sent only after a live quote crosses the channel; confirm the server-side 2N stop and Unit volume are calculated with `InpRiskPercent` at the 2N stop distance, not the 1N distance.
4. Verify each Add uses the actual fill for the next 0.5N step and updates stops; do not exceed four Units.
5. Test stop/channel exits on both Hedging and Netting demo accounts. On Netting, confirm the most protective Unit stop closes the aggregated position.
6. Restart/re-attach the EA with an open EA-managed position. Confirm it restores the saved state and keeps managing the position; alter the position manually and confirm the EA halts instead of adopting it.
7. Confirm a different Magic Number, symbol, timeframe, System, or account does not load another configuration's saved state.
8. Use a symbol/tester configuration where the broker stop/freeze distance is greater than 2N. Confirm Entry/Add is rejected before sending an order, the Journal reports the required distance, and no stop is silently widened.
9. Confirm Entry/Add/Close records `BROKER_FILL/VERIFIED` only after a confirmed fill.
10. For partial, placed or missing confirmation, confirm state remains tied to `BROKER_CONFIRMATION_PENDING` or `BROKER_FILL_UNKNOWN`.
11. Confirm startup/restart missing-position reconciliation records `BROKER_STATE/VERIFIED` and never falsely records a fill price.

## Strategy Tester presets

1. Select `TurtleEA_System1_D1.set` or `TurtleEA_System2_D1.set` from `Tests/Integration/Presets/` in the EA Inputs tab.
2. Select the symbol and **D1** timeframe separately; `.set` presets store EA inputs, not the Strategy Tester symbol/timeframe or date range.
3. Use **Every tick based on real ticks**. The EA uses live tick order for its simulated orders.
4. Ensure at least 500 prior D1 bars and the corresponding M1 history are available before the test start date. System 1 needs M1 history to seed its virtual-breakout filter.
5. These presets set `InpEnableTrading=true` for Strategy Tester only. Do not load them onto a live chart.

## Integration evidence log

For each demo/test run, record:

| Field | Required value |
|---|---|
| Date/build | MT5 terminal build and repo commit |
| Account/symbol/timeframe | Demo account, symbol, chart timeframe |
| Execution mode | `PRESENT` or `HISTORICAL` |
| Account mode | Hedging or Netting |
| M1 coverage | Available/partial/continuous and first gap |
| Broker result | Entry/Add/close retcode, deal ticket, fill price |
| State result | Units, stop, direction, restart reconcile |
| Evidence | Screenshot/JPEG or journal line reference |
| Final status | PASS/BLOCKED/FAIL and blocker reason |

Run [IntegrationSourceCheck.ps1](./IntegrationSourceCheck.ps1) before any
MetaTrader runtime test. A static PASS is not a demo/runtime PASS.
