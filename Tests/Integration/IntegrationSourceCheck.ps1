$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$presetSystem1 = Join-Path $PSScriptRoot "Presets\TurtleEA_System1_D1.set"
$presetSystem2 = Join-Path $PSScriptRoot "Presets\TurtleEA_System2_D1.set"
$indicator = Join-Path $root "Indicators\Turtle\Turtle.mq5"
$indicatorReplay = Join-Path $root "Include\Turtle\Adapter\IndicatorReplay.mqh"
$engine = Join-Path $root "Include\Turtle\Engine\TurtleEngine.mqh"
$ea = Join-Path $root "Experts\Turtle\TurtleEA.mq5"

$failed = 0

foreach ($preset in @($presetSystem1, $presetSystem2)) {
   if (-not (Test-Path $preset)) {
      Write-Host "FAIL missing preset $preset"
      $failed++
      continue
   }
   $text = Get-Content -Raw $preset
   foreach ($required in @(
      "InpEnableTrading=true",
      "InpRiskPercent=1.0",
      "InpAllowSameBarReversal=true",
      "InpStrictEntryBar=true",
      "InpMagicNumber=20261224",
      "InpWarmupBars=500"
   )) {
      if (-not $text.Contains($required)) {
         Write-Host "FAIL preset missing $required $preset"
         $failed++
      }
   }
}

$indicatorText = Get-Content -Raw $indicator
foreach ($required in @(
   "InpExecutionMode",
   "InpReplayLookbackDays"
)) {
   if (-not $indicatorText.Contains($required)) {
      Write-Host "FAIL indicator missing $required"
      $failed++
   }
}

$replayText = Get-Content -Raw $indicatorReplay
foreach ($required in @(
   "TurtleIndicatorReplayPresent",
   "TurtleIndicatorReplayHistorical",
   "TurtleReplayInitialize"
)) {
   if (-not $replayText.Contains($required)) {
      Write-Host "FAIL replay adapter missing $required"
      $failed++
   }
}

$engineText = Get-Content -Raw $engine
foreach ($required in @(
   "TurtleReplayM1Public",
   "TurtleReplayHistoricalPublic",
   "TurtleRecordBrokerExecutionPublic"
)) {
   if (-not $engineText.Contains($required)) {
      Write-Host "FAIL engine missing $required"
      $failed++
   }
}

$eaText = Get-Content -Raw $ea
foreach ($required in @(
   "TurtlePersistenceSave",
   "TurtlePersistenceLoad",
   "TurtleReconcileNettingPosition",
   "TurtleReconcileHedgingPositions",
   "TurtleBrokerSendEntry",
   "TurtleBrokerModifyNettingStop",
   "TurtleBrokerModifyHedgingStop",
   "TurtleBrokerCloseNetting",
   "TurtleBrokerCloseHedgingTicket"
)) {
   if (-not $eaText.Contains($required)) {
      Write-Host "FAIL EA missing $required"
      $failed++
   }
}

Write-Host "STATIC_INTEGRATION failed=$failed"
if ($failed -ne 0) { exit 1 }
