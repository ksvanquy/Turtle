# Manual MT5 integration checks

Run these checks with the compiled indicator in a demo/test environment. The indicator is a simulator and does not send orders.

1. **Timeframe change:** change the chart timeframe while the indicator has simulated state. Confirm channels, labels, buffers, and status are recalculated for the new timeframe.
2. **Missing M1 history:** run with incomplete M1 history. Confirm replay stops with a visible/logged reason and does not produce later signals from an unverified bar. Load the missing history and confirm replay can complete.
3. **M1 OHLC mismatch:** verify that a primary bar whose OHLC does not reconcile with its M1 bars blocks replay and reports the mismatch.
4. **Same-minute ambiguity:** confirm the simulator uses its documented conservative handling when the same M1 bar crosses multiple relevant levels; M1 OHLC does not establish order within that minute.
5. **Current bar:** observe an unfinished primary-timeframe bar and confirm its live state may change before the bar closes.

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

## Strategy Tester presets

1. Select `TurtleEA_System1_D1.set` or `TurtleEA_System2_D1.set` from `Tests/Integration/Presets/` in the EA Inputs tab.
2. Select the symbol and **D1** timeframe separately; `.set` presets store EA inputs, not the Strategy Tester symbol/timeframe or date range.
3. Use **Every tick based on real ticks**. The EA uses live tick order for its simulated orders.
4. Ensure at least 500 prior D1 bars and the corresponding M1 history are available before the test start date. System 1 needs M1 history to seed its virtual-breakout filter.
5. These presets set `InpEnableTrading=true` for Strategy Tester only. Do not load them onto a live chart.
