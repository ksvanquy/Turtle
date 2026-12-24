# Manual MT5 integration checks

Run these checks with the compiled indicator in a demo/test environment. The indicator is a simulator and does not send orders.

1. **Timeframe change:** change the chart timeframe while the indicator has simulated state. Confirm channels, labels, buffers, and status are recalculated for the new timeframe.
2. **Missing M1 history:** run with incomplete M1 history. Confirm replay stops with a visible/logged reason and does not produce later signals from an unverified bar. Load the missing history and confirm replay can complete.
3. **M1 OHLC mismatch:** verify that a primary bar whose OHLC does not reconcile with its M1 bars blocks replay and reports the mismatch.
4. **Same-minute ambiguity:** confirm the simulator uses its documented conservative handling when the same M1 bar crosses multiple relevant levels; M1 OHLC does not establish order within that minute.
5. **Current bar:** observe an unfinished primary-timeframe bar and confirm its live state may change before the bar closes.
