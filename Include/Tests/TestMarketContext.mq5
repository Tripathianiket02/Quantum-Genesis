#property script_show_inputs

#include "../Core/MarketContext.mqh"

//+------------------------------------------------------------------+
//| Project Quantum — Phase 1.4 Market Context / Snapshot Checks      |
//+------------------------------------------------------------------+

void AssertEqualBool(const bool actual,
                     const bool expected,
                     const string test_name,
                     int &tests_run,
                     int &tests_failed)
{
   tests_run++;

   if(actual != expected)
   {
      tests_failed++;
      Print("FAIL: ", test_name, " expected=", expected, " actual=", actual);
      return;
   }

   Print("PASS: ", test_name);
}

void AssertEqualLong(const long actual,
                     const long expected,
                     const string test_name,
                     int &tests_run,
                     int &tests_failed)
{
   tests_run++;

   if(actual != expected)
   {
      tests_failed++;
      Print("FAIL: ", test_name, " expected=", expected, " actual=", actual);
      return;
   }

   Print("PASS: ", test_name);
}

void AssertEqualString(const string actual,
                       const string expected,
                       const string test_name,
                       int &tests_run,
                       int &tests_failed)
{
   tests_run++;

   if(actual != expected)
   {
      tests_failed++;
      Print("FAIL: ", test_name, " expected=", expected, " actual=", actual);
      return;
   }

   Print("PASS: ", test_name);
}

void AssertEqualDouble(const double actual,
                       const double expected,
                       const string test_name,
                       int &tests_run,
                       int &tests_failed)
{
   tests_run++;

   if(!MathIsValidNumber(actual) || !MathIsValidNumber(expected) || MathAbs(actual - expected) > 0.0000001)
   {
      tests_failed++;
      Print("FAIL: ", test_name, " expected=", expected, " actual=", actual);
      return;
   }

   Print("PASS: ", test_name);
}

bool InitializeIdentity(CQuantumRuntimeIdentity &identity, const string symbol)
{
   SQuantumResult result;
   return identity.Initialize("Q01", "MarketContextTest", symbol, result) && result.IsOk();
}

MqlTick MakeTick(const double bid, const double ask, const datetime tick_time)
{
   MqlTick tick;
   tick.time = tick_time;
   tick.bid = bid;
   tick.ask = ask;
   tick.last = 0.0;
   tick.volume = 0;
   tick.time_msc = 0;
   tick.flags = 0;
   tick.volume_real = 0.0;
   return tick;
}

void TestInitialState(int &tests_run, int &tests_failed)
{
   CQuantumMarketContext context;

   AssertEqualBool(context.IsInitialized(), false, "new context is not initialized", tests_run, tests_failed);
   AssertEqualLong((long)context.CycleId(), 0, "new context cycle id is zero", tests_run, tests_failed);
   AssertEqualString(context.Symbol(), "", "new context symbol is empty", tests_run, tests_failed);
   AssertEqualLong((long)context.Timeframe(), (long)PERIOD_CURRENT, "new context timeframe is PERIOD_CURRENT", tests_run, tests_failed);
   AssertEqualDouble(context.AccountBalance(), 0.0, "new context account balance is zero", tests_run, tests_failed);
   AssertEqualDouble(context.AccountEquity(), 0.0, "new context account equity is zero", tests_run, tests_failed);
   AssertEqualDouble(context.Tick().bid, 0.0, "new context tick bid is zero", tests_run, tests_failed);
   AssertEqualDouble(context.Tick().ask, 0.0, "new context tick ask is zero", tests_run, tests_failed);
   const MqlTick tick = context.Tick();
   AssertEqualBool(tick.time == 0 && tick.last == 0.0 && tick.volume == 0 && tick.time_msc == 0 &&
                   tick.flags == 0 && tick.volume_real == 0.0, true,
                   "all other fields of a new context tick are zero", tests_run, tests_failed);
}

void TestInvalidRuntimeIdentityRejected(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity uninitialized_identity;
   CQuantumMarketContext context;
   SQuantumResult result;
   MqlTick tick = MakeTick(1.10500, 1.10520, D'2026.01.05 08:00:00');

   AssertEqualBool(context.Initialize(uninitialized_identity, PERIOD_M15, 1, tick, 10000.0, 10000.0, result),
                   false, "uninitialized RuntimeIdentity rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.Status, (long)QUANTUM_STATUS_ERROR, "uninitialized identity status error", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_NOT_INITIALIZED, "uninitialized identity error code", tests_run, tests_failed);
   AssertEqualBool(context.IsInitialized(), false, "context remains uninitialized after rejected identity", tests_run, tests_failed);
}

void TestInvalidTimeframeRejected(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   CQuantumMarketContext context;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   MqlTick tick = MakeTick(1.10500, 1.10520, D'2026.01.05 08:00:00');

   AssertEqualBool(context.Initialize(identity, PERIOD_CURRENT, 1, tick, 10000.0, 10000.0, result),
                   false, "PERIOD_CURRENT timeframe rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.Status, (long)QUANTUM_STATUS_ERROR, "invalid timeframe status error", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_INVALID_ARGUMENT, "invalid timeframe error code", tests_run, tests_failed);
   AssertEqualBool(context.IsInitialized(), false, "context remains uninitialized after rejected timeframe", tests_run, tests_failed);
}

void TestInvalidCycleIdRejected(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   CQuantumMarketContext context;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   MqlTick tick = MakeTick(1.10500, 1.10520, D'2026.01.05 08:00:00');

   AssertEqualBool(context.Initialize(identity, PERIOD_M15, 0, tick, 10000.0, 10000.0, result),
                   false, "zero cycle id rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.Status, (long)QUANTUM_STATUS_ERROR, "invalid cycle id status error", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_INVALID_ARGUMENT, "invalid cycle id error code", tests_run, tests_failed);
   AssertEqualBool(context.IsInitialized(), false, "context remains uninitialized after rejected cycle id", tests_run, tests_failed);
}

void TestInvalidTickRejected(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);

   CQuantumMarketContext zero_tick_context;
   MqlTick zero_tick = MakeTick(0.0, 0.0, D'2026.01.05 08:00:00');
   AssertEqualBool(zero_tick_context.Initialize(identity, PERIOD_M15, 1, zero_tick, 10000.0, 10000.0, result),
                   false, "zeroed bid/ask tick rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_VALIDATION_FAILED, "zeroed tick error code", tests_run, tests_failed);

   result.Reset();
   CQuantumMarketContext crossed_tick_context;
   MqlTick crossed_tick = MakeTick(1.10520, 1.10500, D'2026.01.05 08:00:00');
   AssertEqualBool(crossed_tick_context.Initialize(identity, PERIOD_M15, 1, crossed_tick, 10000.0, 10000.0, result),
                   false, "crossed bid/ask tick rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_VALIDATION_FAILED, "crossed tick error code", tests_run, tests_failed);

   result.Reset();
   CQuantumMarketContext zero_time_context;
   MqlTick zero_time_tick = MakeTick(1.10500, 1.10520, 0);
   AssertEqualBool(zero_time_context.Initialize(identity, PERIOD_M15, 1, zero_time_tick, 10000.0, 10000.0, result),
                   false, "zero timestamp tick rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_VALIDATION_FAILED, "zero timestamp tick error code", tests_run, tests_failed);

   AssertEqualBool(zero_tick_context.IsInitialized(), false, "rejected tick leaves context uninitialized", tests_run, tests_failed);
}

void TestValidConstruction(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   CQuantumMarketContext context;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   MqlTick tick = MakeTick(1.10534, 1.10551, D'2026.01.05 08:30:00');
   tick.last = 1.10540;
   tick.volume = 17;
   tick.time_msc = (long)tick.time * 1000 + 250;
   tick.flags = TICK_FLAG_BID | TICK_FLAG_ASK | TICK_FLAG_LAST | TICK_FLAG_VOLUME;
   tick.volume_real = 17.25;

   AssertEqualBool(context.Initialize(identity, PERIOD_M15, 42, tick, 10250.75, 10180.40, result),
                   true, "valid MarketContext construction succeeds", tests_run, tests_failed);
   AssertEqualBool(result.IsOk(), true, "valid construction result ok", tests_run, tests_failed);
   AssertEqualLong((long)result.Component, (long)QUANTUM_COMPONENT_PLATFORM, "valid construction result component", tests_run, tests_failed);
   AssertEqualBool(context.IsInitialized(), true, "constructed context reports initialized", tests_run, tests_failed);
   AssertEqualString(context.Symbol(), "EURUSD", "constructed context symbol correct", tests_run, tests_failed);
   AssertEqualLong((long)context.Timeframe(), (long)PERIOD_M15, "constructed context timeframe correct", tests_run, tests_failed);
   AssertEqualLong((long)context.CycleId(), 42, "constructed context cycle id correct", tests_run, tests_failed);
   AssertEqualDouble(context.Tick().bid, 1.10534, "constructed context tick bid correct", tests_run, tests_failed);
   AssertEqualDouble(context.Tick().ask, 1.10551, "constructed context tick ask correct", tests_run, tests_failed);
   AssertEqualLong((long)context.Tick().time, (long)D'2026.01.05 08:30:00', "constructed context tick time correct", tests_run, tests_failed);
   const MqlTick captured = context.Tick();
   AssertEqualDouble(captured.last, 1.10540, "constructed context last price correct", tests_run, tests_failed);
   AssertEqualBool(captured.volume == 17 && captured.time_msc == (long)D'2026.01.05 08:30:00' * 1000 + 250 &&
                   captured.flags == (TICK_FLAG_BID | TICK_FLAG_ASK | TICK_FLAG_LAST | TICK_FLAG_VOLUME),
                   true, "constructed context volume, millisecond timestamp and flags correct", tests_run, tests_failed);
   AssertEqualDouble(captured.volume_real, 17.25, "constructed context real volume correct", tests_run, tests_failed);
   AssertEqualDouble(context.AccountBalance(), 10250.75, "constructed context account balance correct", tests_run, tests_failed);
   AssertEqualDouble(context.AccountEquity(), 10180.40, "constructed context account equity correct", tests_run, tests_failed);
}

void TestImmutabilityAfterPublish(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   CQuantumRuntimeIdentity other_identity;
   CQuantumMarketContext context;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   AssertEqualBool(InitializeIdentity(other_identity, "GBPUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   MqlTick original_tick = MakeTick(1.10534, 1.10551, D'2026.01.05 08:30:00');
   MqlTick other_tick = MakeTick(1.27100, 1.27130, D'2026.01.05 09:00:00');

   AssertEqualBool(context.Initialize(identity, PERIOD_M15, 42, original_tick, 10250.75, 10180.40, result), true,
                   "setup context.Initialize returns success", tests_run, tests_failed);

   result.Reset();
   AssertEqualBool(context.Initialize(other_identity, PERIOD_H1, 99, other_tick, 5000.0, 4800.0, result),
                   false, "re-initializing a published context is rejected", tests_run, tests_failed);
   AssertEqualLong((long)result.Status, (long)QUANTUM_STATUS_BLOCKED, "re-initialization status blocked", tests_run, tests_failed);
   AssertEqualLong((long)result.ErrorCode, (long)QUANTUM_ERROR_INVALID_STATE, "re-initialization error code", tests_run, tests_failed);

   AssertEqualString(context.Symbol(), "EURUSD", "symbol unchanged after rejected re-initialization", tests_run, tests_failed);
   AssertEqualLong((long)context.Timeframe(), (long)PERIOD_M15, "timeframe unchanged after rejected re-initialization", tests_run, tests_failed);
   AssertEqualLong((long)context.CycleId(), 42, "cycle id unchanged after rejected re-initialization", tests_run, tests_failed);
   AssertEqualDouble(context.Tick().bid, 1.10534, "tick bid unchanged after rejected re-initialization", tests_run, tests_failed);
   AssertEqualDouble(context.AccountBalance(), 10250.75, "account balance unchanged after rejected re-initialization", tests_run, tests_failed);
}

void TestSnapshotIsolation(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity_a;
   CQuantumRuntimeIdentity identity_b;
   CQuantumMarketContext context_a;
   CQuantumMarketContext context_b;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity_a, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   AssertEqualBool(InitializeIdentity(identity_b, "GBPUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   MqlTick tick_a = MakeTick(1.10534, 1.10551, D'2026.01.05 08:30:00');
   MqlTick tick_b = MakeTick(1.27100, 1.27130, D'2026.01.05 09:00:00');

   AssertEqualBool(context_a.Initialize(identity_a, PERIOD_M15, 1, tick_a, 10250.75, 10180.40, result), true,
                   "setup context_a.Initialize returns success", tests_run, tests_failed);
   result.Reset();
   AssertEqualBool(context_b.Initialize(identity_b, PERIOD_H1, 2, tick_b, 5000.0, 4800.0, result), true,
                   "setup context_b.Initialize returns success", tests_run, tests_failed);

   AssertEqualString(context_a.Symbol(), "EURUSD", "snapshot A retains its own symbol", tests_run, tests_failed);
   AssertEqualString(context_b.Symbol(), "GBPUSD", "snapshot B retains its own symbol", tests_run, tests_failed);
   AssertEqualLong((long)context_a.CycleId(), 1, "snapshot A retains its own cycle id", tests_run, tests_failed);
   AssertEqualLong((long)context_b.CycleId(), 2, "snapshot B retains its own cycle id", tests_run, tests_failed);
   AssertEqualDouble(context_a.Tick().bid, 1.10534, "snapshot A tick bid unaffected by snapshot B", tests_run, tests_failed);

   // Mutate the source tick variable after construction; the published
   // snapshot must not observe the change.
   tick_a.bid = 9.99999;
   tick_a.ask = 9.99999;
   AssertEqualDouble(context_a.Tick().bid, 1.10534, "snapshot A tick bid unaffected by later source mutation", tests_run, tests_failed);
   AssertEqualDouble(context_a.Tick().ask, 1.10551, "snapshot A tick ask unaffected by later source mutation", tests_run, tests_failed);
}

void TestRuntimeIdentityUsage(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   CQuantumMarketContext context;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   const string original_symbol = identity.Symbol();
   const long original_magic = identity.MagicNumber();
   MqlTick tick = MakeTick(1.10534, 1.10551, D'2026.01.05 08:30:00');

   AssertEqualBool(context.Initialize(identity, PERIOD_M15, 1, tick, 10000.0, 10000.0, result), true,
                   "setup context.Initialize returns success", tests_run, tests_failed);

   AssertEqualString(context.Symbol(), identity.Symbol(), "context symbol matches RuntimeIdentity symbol", tests_run, tests_failed);
   AssertEqualBool(identity.IsInitialized(), true, "RuntimeIdentity remains initialized after MarketContext construction", tests_run, tests_failed);
   AssertEqualString(identity.Symbol(), original_symbol, "RuntimeIdentity symbol not mutated by MarketContext", tests_run, tests_failed);
   AssertEqualLong(identity.MagicNumber(), original_magic, "RuntimeIdentity magic number not mutated by MarketContext", tests_run, tests_failed);
}

void TestDeterminism(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity_one;
   CQuantumRuntimeIdentity identity_two;
   CQuantumMarketContext context_one;
   CQuantumMarketContext context_two;
   SQuantumResult result_one;
   SQuantumResult result_two;
   AssertEqualBool(InitializeIdentity(identity_one, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   AssertEqualBool(InitializeIdentity(identity_two, "EURUSD"), true, "identity fixture initializes", tests_run, tests_failed);
   MqlTick tick_one = MakeTick(1.10534, 1.10551, D'2026.01.05 08:30:00');
   MqlTick tick_two = MakeTick(1.10534, 1.10551, D'2026.01.05 08:30:00');

   AssertEqualBool(context_one.Initialize(identity_one, PERIOD_M15, 7, tick_one, 10250.75, 10180.40, result_one), true,
                   "setup context_one.Initialize returns success", tests_run, tests_failed);
   AssertEqualBool(context_two.Initialize(identity_two, PERIOD_M15, 7, tick_two, 10250.75, 10180.40, result_two), true,
                   "setup context_two.Initialize returns success", tests_run, tests_failed);

   AssertEqualString(context_one.Symbol(), context_two.Symbol(), "identical inputs produce identical symbol", tests_run, tests_failed);
   AssertEqualLong((long)context_one.Timeframe(), (long)context_two.Timeframe(), "identical inputs produce identical timeframe", tests_run, tests_failed);
   AssertEqualLong((long)context_one.CycleId(), (long)context_two.CycleId(), "identical inputs produce identical cycle id", tests_run, tests_failed);
   AssertEqualDouble(context_one.Tick().bid, context_two.Tick().bid, "identical inputs produce identical tick bid", tests_run, tests_failed);
   AssertEqualDouble(context_one.Tick().ask, context_two.Tick().ask, "identical inputs produce identical tick ask", tests_run, tests_failed);
   AssertEqualDouble(context_one.AccountBalance(), context_two.AccountBalance(), "identical inputs produce identical account balance", tests_run, tests_failed);
   AssertEqualDouble(context_one.AccountEquity(), context_two.AccountEquity(), "identical inputs produce identical account equity", tests_run, tests_failed);
}


void TestExplicitTimeframes(int &tests_run, int &tests_failed)
{
   const ENUM_TIMEFRAMES supported[] = {
      PERIOD_M1, PERIOD_M2, PERIOD_M3, PERIOD_M4, PERIOD_M5, PERIOD_M6, PERIOD_M10,
      PERIOD_M12, PERIOD_M15, PERIOD_M20, PERIOD_M30, PERIOD_H1, PERIOD_H2,
      PERIOD_H3, PERIOD_H4, PERIOD_H6, PERIOD_H8, PERIOD_H12, PERIOD_D1, PERIOD_W1, PERIOD_MN1
   };
   const int unsupported[] = {-1, 7, 16391, 999999};
   SQuantumResult result;
   CQuantumRuntimeIdentity identity;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true,
                   "timeframe fixture identity initializes", tests_run, tests_failed);
   const MqlTick tick = MakeTick(1.10000, 1.10020, D'2026.01.02 12:00');
   for(int index = 0; index < ArraySize(supported); index++)
   {
      CQuantumMarketContext context;
      const ENUM_TIMEFRAMES period = supported[index];
      AssertEqualBool(context.Initialize(identity, period, 1, tick, 10000.0, 10025.0, result), true,
                      "MarketContext accepts " + EnumToString(period), tests_run, tests_failed);
      AssertEqualLong((long)context.Timeframe(), (long)period,
                      "MarketContext preserves " + EnumToString(period), tests_run, tests_failed);
   }
   for(int index = 0; index < ArraySize(unsupported); index++)
   {
      CQuantumMarketContext context;
      const ENUM_TIMEFRAMES period = (ENUM_TIMEFRAMES)unsupported[index];
      const string label = "MarketContext rejects timeframe " + IntegerToString(unsupported[index]);
      AssertEqualBool(context.Initialize(identity, period, 1, tick, 10000.0, 10025.0, result), false,
                      label, tests_run, tests_failed);
      AssertEqualBool(!context.IsInitialized() && result.ErrorCode == QUANTUM_ERROR_INVALID_ARGUMENT, true,
                      label + " before publication", tests_run, tests_failed);
   }
}

union UDoubleBits
{
   ulong Bits;
   double Value;
};

void AssertRejectedNumericInput(const CQuantumRuntimeIdentity &identity, const MqlTick &tick,
                                const double balance, const double equity, const string label,
                                int &tests_run, int &tests_failed)
{
   CQuantumMarketContext context;
   SQuantumResult result;
   AssertEqualBool(context.Initialize(identity, PERIOD_M15, 9, tick, balance, equity, result), false,
                   label + " rejected", tests_run, tests_failed);
   AssertEqualBool(result.HasFailure() && result.ErrorCode == QUANTUM_ERROR_VALIDATION_FAILED, true,
                   label + " diagnostic", tests_run, tests_failed);
   const MqlTick unpublished = context.Tick();
   AssertEqualBool(!context.IsInitialized() && context.Symbol() == "" && context.CycleId() == 0 &&
                   context.Timeframe() == PERIOD_CURRENT && context.AccountBalance() == 0.0 &&
                   context.AccountEquity() == 0.0 && unpublished.time == 0 && unpublished.bid == 0.0 &&
                   unpublished.ask == 0.0 && unpublished.last == 0.0 && unpublished.volume == 0 &&
                   unpublished.time_msc == 0 && unpublished.flags == 0 && unpublished.volume_real == 0.0, true,
                   label + " leaves every field unpublished", tests_run, tests_failed);
   const MqlTick valid = MakeTick(1.10000, 1.10020, D'2026.01.02 12:00');
   AssertEqualBool(context.Initialize(identity, PERIOD_M15, 9, valid, 10000.0, 10025.0, result) &&
                   result.IsOk() && context.IsInitialized(), true,
                   label + " allows a valid retry", tests_run, tests_failed);
}

void TestNumericInputs(int &tests_run, int &tests_failed)
{
   CQuantumRuntimeIdentity identity;
   SQuantumResult result;
   AssertEqualBool(InitializeIdentity(identity, "EURUSD"), true, "numeric fixture identity initializes", tests_run, tests_failed);
   const MqlTick valid = MakeTick(1.10000, 1.10020, D'2026.01.02 12:00');
   MqlTick tick;
   const double invalid_quotes[] = {0.0, -1.0};

   for(int index = 0; index < ArraySize(invalid_quotes); index++)
   {
      tick = valid;
      tick.bid = invalid_quotes[index];
      AssertRejectedNumericInput(identity, tick, 10000.0, 10025.0,
                                 "bid " + DoubleToString(tick.bid, 0), tests_run, tests_failed);
      tick = valid;
      tick.ask = invalid_quotes[index];
      AssertRejectedNumericInput(identity, tick, 10000.0, 10025.0,
                                 "ask " + DoubleToString(tick.ask, 0), tests_run, tests_failed);
   }

   // IEEE-754 bit patterns avoid relying on a floating-point exception.
   const ulong bits[] = {9221120237041090560, 9218868437227405312, 18442240474082181120};
   const string names[] = {"NaN", "positive infinity", "negative infinity"};
   for(int index = 0; index < ArraySize(bits); index++)
   {
      UDoubleBits fixture;
      fixture.Bits = bits[index];
      const double value = fixture.Value;
      const string name = names[index];
      AssertEqualBool(MathIsValidNumber(value), false, name + " fixture is non-finite", tests_run, tests_failed);
      tick = valid;
      tick.bid = value;
      AssertRejectedNumericInput(identity, tick, 10000.0, 10025.0, name + " bid", tests_run, tests_failed);
      tick = valid;
      tick.ask = value;
      AssertRejectedNumericInput(identity, tick, 10000.0, 10025.0, name + " ask", tests_run, tests_failed);
      AssertRejectedNumericInput(identity, valid, value, 10025.0, name + " balance", tests_run, tests_failed);
      AssertRejectedNumericInput(identity, valid, 10000.0, value, name + " equity", tests_run, tests_failed);
   }

   tick = valid;
   tick.ask = tick.bid;
   CQuantumMarketContext zero;
   AssertEqualBool(zero.Initialize(identity, PERIOD_M15, 1, tick, 0.0, 0.0, result) && result.IsOk(), true,
                   "zero spread and zero account values accepted", tests_run, tests_failed);
   AssertEqualDouble(zero.AccountBalance(), 0.0, "zero balance preserved", tests_run, tests_failed);
   AssertEqualDouble(zero.AccountEquity(), 0.0, "zero equity preserved", tests_run, tests_failed);
   CQuantumMarketContext negative;
   AssertEqualBool(negative.Initialize(identity, PERIOD_M15, 2, tick, -10.0, -20.0, result) && result.IsOk(), true,
                   "finite negative account values accepted", tests_run, tests_failed);
   AssertEqualDouble(negative.AccountBalance(), -10.0, "negative balance preserved", tests_run, tests_failed);
   AssertEqualDouble(negative.AccountEquity(), -20.0, "negative equity preserved", tests_run, tests_failed);
}

void OnStart()
{
   int tests_run = 0;
   int tests_failed = 0;

   TestInitialState(tests_run, tests_failed);
   TestInvalidRuntimeIdentityRejected(tests_run, tests_failed);
   TestInvalidTimeframeRejected(tests_run, tests_failed);
   TestExplicitTimeframes(tests_run, tests_failed);
   TestNumericInputs(tests_run, tests_failed);
   TestInvalidCycleIdRejected(tests_run, tests_failed);
   TestInvalidTickRejected(tests_run, tests_failed);
   TestValidConstruction(tests_run, tests_failed);
   TestImmutabilityAfterPublish(tests_run, tests_failed);
   TestSnapshotIsolation(tests_run, tests_failed);
   TestRuntimeIdentityUsage(tests_run, tests_failed);
   TestDeterminism(tests_run, tests_failed);

   if(tests_failed > 0)
   {
      Print("Project Quantum Phase 1.4 market context tests failed: ", tests_failed, "/", tests_run);
      return;
   }

   Print("Project Quantum Phase 1.4 market context tests passed: ", tests_run, "/", tests_run);
}