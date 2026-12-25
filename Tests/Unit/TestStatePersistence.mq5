#property script_show_inputs

#include "..\TestSupport.mqh"
#include <Turtle\Broker\TurtleStatePersistence.mqh>

void OnStart()
{
   TurtlePersistedRuntime runtime;
   ZeroMemory(runtime);
   Check("TC020_empty_persisted_runtime_valid",
         TurtlePersistenceValidate(runtime));

   runtime.state.dir = 1;
   runtime.state.units = 1;
   runtime.state.n = 1.0;
   runtime.state.lastFill = 100.0;
   runtime.state.stop[0] = 98.0;
   runtime.unitLots = 0.1;
   runtime.nextUnitId = 2;
   runtime.unitIds[0] = 1;
   Check("TC021_valid_flat_or_one_unit_runtime",
         TurtlePersistenceValidate(runtime));

   runtime.state.units = 5;
   Check("TC022_reject_units_above_max",
         !TurtlePersistenceValidate(runtime));

   runtime.state.units = 1;
   runtime.nextUnitId = 1;
   Check("TC023_reject_invalid_next_unit_id",
         !TurtlePersistenceValidate(runtime));

   runtime.nextUnitId = 2;
   runtime.unitIds[1] = 1;
   runtime.state.units = 2;
   runtime.state.stop[1] = 99.0;
   Check("TC024_reject_duplicate_unit_id",
         !TurtlePersistenceValidate(runtime));

   PrintFormat("TestStatePersistence: %d passed, %d failed",
               g_passed, g_failed);
}
