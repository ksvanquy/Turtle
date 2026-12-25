#ifndef TURTLE_BROKER_STATE_PERSISTENCE_MQH
#define TURTLE_BROKER_STATE_PERSISTENCE_MQH

struct TurtlePersistedRuntime
{
   State state;
   double unitLots;
   ulong unitTickets[4];
   int unitIds[4];
   int nextUnitId;
   int fsArmedDir;
   datetime fsBar;
};

string TurtlePersistenceStateKey(ENUM_TIMEFRAMES timeframe,
                                 ENUM_TURTLE system,
                                 ulong magicNumber,
                                 const string field)
{
   string identity =
      _Symbol + "|" +
      AccountInfoString(ACCOUNT_SERVER) + "|" +
      StringFormat("%I64d", AccountInfoInteger(ACCOUNT_LOGIN));
   uint hash = 2166136261;
   for(int i = 0; i < StringLen(identity); i++)
   {
      hash ^= (uint)StringGetCharacter(identity, i);
      hash *= 16777619;
   }
   return StringFormat("TurtleEA.%d.%d.%d.%I64u",
                       (int)hash, (int)timeframe, (int)system,
                       magicNumber);
}

bool TurtlePersistenceIsTesterRun()
{
   return MQLInfoInteger(MQL_TESTER) ||
          MQLInfoInteger(MQL_OPTIMIZATION);
}

bool TurtlePersistenceWriteValue(const string key,
                                 const string field,
                                 double value)
{
   if(GlobalVariableSet(key + "." + field, value) == 0)
   {
      PrintFormat("TurtleEA persistence: failed to write %s (error %d)",
                  field, GetLastError());
      return false;
   }
   return true;
}

bool TurtlePersistenceReadValue(const string key,
                                const string field,
                                double &value)
{
   string name = key + "." + field;
   if(!GlobalVariableCheck(name)) return false;
   value = GlobalVariableGet(name);
   return true;
}

bool TurtlePersistenceValidate(const TurtlePersistedRuntime &runtime)
{
   if(runtime.state.units < 0 ||
      runtime.state.units > MAX_UNITS)
      return false;

   if(runtime.state.units == 0 && runtime.state.dir != 0)
      return false;
   if(runtime.state.units > 0 && runtime.state.dir == 0)
      return false;

   if(runtime.state.units > 0)
   {
      if(runtime.state.n <= 0.0 ||
         runtime.unitLots <= 0.0 ||
         runtime.state.lastFill <= 0.0 ||
         runtime.nextUnitId < 2 ||
         runtime.nextUnitId > MAX_UNITS + 1)
         return false;

      for(int i = 0; i < runtime.state.units; i++)
      {
         if(runtime.state.stop[i] <= 0.0 ||
            runtime.unitIds[i] <= 0 ||
            runtime.unitIds[i] >= runtime.nextUnitId)
            return false;

         for(int j = i + 1; j < runtime.state.units; j++)
         {
            if(runtime.unitIds[i] == runtime.unitIds[j])
               return false;
         }
      }
   }

   if(runtime.state.dir != 0 &&
      runtime.state.dir != 1 &&
      runtime.state.dir != -1)
      return false;
   if(runtime.fsArmedDir != 0 &&
      runtime.fsArmedDir != 1 &&
      runtime.fsArmedDir != -1)
      return false;
   if(runtime.state.virt.active &&
      runtime.state.virt.dir != 1 &&
      runtime.state.virt.dir != -1)
      return false;

   return true;
}

bool TurtlePersistenceSave(
   const TurtlePersistedRuntime &runtime,
   ENUM_TIMEFRAMES timeframe,
   ENUM_TURTLE system,
   ulong magicNumber)
{
   if(TurtlePersistenceIsTesterRun()) return true;
   if(!TurtlePersistenceValidate(runtime))
   {
      Print("TurtleEA: invalid persisted runtime state");
      return false;
   }

   string key = TurtlePersistenceStateKey(
      timeframe, system, magicNumber, "");
   bool ok = true;

   ok = TurtlePersistenceWriteValue(key, "version", 1) && ok;
   ok = TurtlePersistenceWriteValue(key, "dir", runtime.state.dir) && ok;
   ok = TurtlePersistenceWriteValue(key, "units", runtime.state.units) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "reduced", runtime.state.reduced ? 1 : 0) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "failsafe", runtime.state.isFailsafe ? 1 : 0) && ok;
   ok = TurtlePersistenceWriteValue(key, "n", runtime.state.n) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "lastfill", runtime.state.lastFill) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "unitlots", runtime.unitLots) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "nextid", runtime.nextUnitId) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "fsdir", runtime.fsArmedDir) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "fsbar", (double)runtime.fsBar) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "vactive",
      runtime.state.virt.active ? 1 : 0) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "vdir", runtime.state.virt.dir) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "ventry", runtime.state.virt.entry) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "vstop", runtime.state.virt.stop) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "vwin", runtime.state.virt.lastWin ? 1 : 0) && ok;
   ok = TurtlePersistenceWriteValue(
      key, "vhist", runtime.state.virt.hasHistory ? 1 : 0) && ok;

   for(int i = 0; i < MAX_UNITS; i++)
   {
      ok = TurtlePersistenceWriteValue(
         key, "stop" + IntegerToString(i),
         runtime.state.stop[i]) && ok;
      ok = TurtlePersistenceWriteValue(
         key, "unitid" + IntegerToString(i),
         runtime.unitIds[i]) && ok;
   }

   if(ok) GlobalVariablesFlush();
   return ok;
}

bool TurtlePersistenceLoad(
   TurtlePersistedRuntime &runtime,
   bool &exists,
   ENUM_TIMEFRAMES timeframe,
   ENUM_TURTLE system,
   ulong magicNumber)
{
   if(TurtlePersistenceIsTesterRun())
   {
      exists = false;
      return true;
   }

   string key = TurtlePersistenceStateKey(
      timeframe, system, magicNumber, "");
   exists = GlobalVariableCheck(key + ".version");
   if(!exists) return true;

   double value = 0.0;
   if(!TurtlePersistenceReadValue(key, "version", value) ||
      value != 1)
   {
      Print("TurtleEA persistence: unsupported or incomplete version");
      return false;
   }

   ZeroMemory(runtime);
   if(!TurtlePersistenceReadValue(key, "dir", value)) return false;
   runtime.state.dir = (int)value;
   if(!TurtlePersistenceReadValue(key, "units", value)) return false;
   runtime.state.units = (int)value;
   if(!TurtlePersistenceReadValue(key, "reduced", value)) return false;
   runtime.state.reduced = value != 0.0;
   if(!TurtlePersistenceReadValue(key, "failsafe", value)) return false;
   runtime.state.isFailsafe = value != 0.0;
   if(!TurtlePersistenceReadValue(key, "n", runtime.state.n) ||
      !TurtlePersistenceReadValue(key, "lastfill",
                                  runtime.state.lastFill) ||
      !TurtlePersistenceReadValue(key, "unitlots",
                                  runtime.unitLots))
      return false;
   if(!TurtlePersistenceReadValue(key, "nextid", value)) return false;
   runtime.nextUnitId = (int)value;
   if(!TurtlePersistenceReadValue(key, "fsdir", value)) return false;
   runtime.fsArmedDir = (int)value;
   if(!TurtlePersistenceReadValue(key, "fsbar", value)) return false;
   runtime.fsBar = (datetime)value;
   if(!TurtlePersistenceReadValue(key, "vactive", value)) return false;
   runtime.state.virt.active = value != 0.0;
   if(!TurtlePersistenceReadValue(key, "vdir", value)) return false;
   runtime.state.virt.dir = (int)value;
   if(!TurtlePersistenceReadValue(key, "ventry",
                                  runtime.state.virt.entry) ||
      !TurtlePersistenceReadValue(key, "vstop",
                                  runtime.state.virt.stop))
      return false;
   if(!TurtlePersistenceReadValue(key, "vwin", value)) return false;
   runtime.state.virt.lastWin = value != 0.0;
   if(!TurtlePersistenceReadValue(key, "vhist", value)) return false;
   runtime.state.virt.hasHistory = value != 0.0;

   for(int i = 0; i < MAX_UNITS; i++)
   {
      if(!TurtlePersistenceReadValue(
            key, "stop" + IntegerToString(i),
            runtime.state.stop[i]) ||
         !TurtlePersistenceReadValue(
            key, "unitid" + IntegerToString(i), value))
         return false;
      runtime.unitIds[i] = (int)value;
   }

   if(!TurtlePersistenceValidate(runtime))
   {
      Print("TurtleEA persistence: invalid loaded position state");
      return false;
   }
   return true;
}

#endif
