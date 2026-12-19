#property strict

#include "../Core/AccountCompatibility.mqh"
#include "../Core/Config.mqh"
#include "../Core/EngineLifecycle.mqh"
#include "../Core/MarketContext.mqh"

bool Expect(const bool passed, const string label, int &tests_run, int &tests_failed)
{
   tests_run++;
   if(!passed)
   {
      tests_failed++;
      Print("FAIL: ", label);
   }
   return passed;
}

bool ExpectResult(const bool returned, const SQuantumResult &result,
                  const ENUM_QUANTUM_STATUS status, const ENUM_QUANTUM_ERROR_CODE code,
                  const ENUM_QUANTUM_COMPONENT_ID component, const string operation,
                  int &tests_run, int &tests_failed)
{
   const bool expected_return = status == QUANTUM_STATUS_OK;
   const bool correct_return = Expect(returned == expected_return, operation + " return", tests_run, tests_failed);
   const bool correct_result = Expect(result.Status == status && result.ErrorCode == code &&
                                      result.Component == component && result.Operation == operation &&
                                      result.Message != "" && (expected_return ? result.Recovery == "" : result.Recovery != ""),
                                      operation + " result fields", tests_run, tests_failed);
   return correct_return && correct_result;
}

MqlTick FixtureTick()
{
   MqlTick tick;
   tick.time = D'2026.01.02 12:00';
   tick.bid = 1.10000;
   tick.ask = 1.10020;
   tick.last = 1.10010;
   tick.volume = 17;
   tick.time_msc = (long)tick.time * 1000 + 250;
   tick.flags = TICK_FLAG_BID | TICK_FLAG_ASK | TICK_FLAG_LAST | TICK_FLAG_VOLUME;
   tick.volume_real = 17.25;
   return tick;
}

bool HasTick(const CQuantumMarketContext &context, const MqlTick &expected)
{
   const MqlTick tick = context.Tick();
   return tick.time == expected.time && tick.bid == expected.bid && tick.ask == expected.ask &&
          tick.last == expected.last && tick.volume == expected.volume && tick.time_msc == expected.time_msc &&
          tick.flags == expected.flags && tick.volume_real == expected.volume_real;
}

long RunSuccessfulStartup(int &tests_run, int &tests_failed)
{
   SQuantumResult result;
   CQuantumConfig config;
   CQuantumRuntimeIdentity identity;
   CQuantumEngineLifecycle lifecycle;
   CQuantumMarketContext first;
   CQuantumMarketContext second;
   const string snapshot_operation = "CQuantumMarketContext.Initialize";

   bool accepted = config.Initialize("EURUSD", "Q01", "Primary", PERIOD_M15, result);
   if(!ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                    QUANTUM_COMPONENT_CONFIGURATION, "CQuantumConfig.Initialize", tests_run, tests_failed))
      return 0;

   accepted = identity.Initialize(config.StrategyID(), config.InstanceID(), config.Symbol(), result);
   if(!ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                    QUANTUM_COMPONENT_PLATFORM, "CQuantumRuntimeIdentity.Initialize", tests_run, tests_failed))
      return 0;

   accepted = QuantumValidateAccountCompatibility(ACCOUNT_MARGIN_MODE_RETAIL_NETTING, QUANTUM_RUNTIME_INDEPENDENT,
                                                   QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED, result);
   if(!ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                    QUANTUM_COMPONENT_PLATFORM, "QuantumValidateAccountCompatibility", tests_run, tests_failed))
      return 0;

   accepted = lifecycle.Initialize(identity, result);
   if(!ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                    QUANTUM_COMPONENT_ENGINE, "CQuantumEngineLifecycle.Initialize", tests_run, tests_failed))
      return 0;

   accepted = lifecycle.Start(result);
   if(!ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                    QUANTUM_COMPONENT_ENGINE, "CQuantumEngineLifecycle.Start", tests_run, tests_failed))
      return 0;
   Expect(lifecycle.IsRunning(), "startup lifecycle is running", tests_run, tests_failed);

   const MqlTick expected_tick = FixtureTick();
   MqlTick caller_tick = expected_tick;
   double balance = 10000.0;
   double equity = 10025.0;
   accepted = first.Initialize(identity, config.WorkingTimeframe(), 1, caller_tick, balance, equity, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                QUANTUM_COMPONENT_PLATFORM, snapshot_operation, tests_run, tests_failed);
   Expect(identity.Symbol() == config.Symbol() && identity.StrategyID() == config.StrategyID() &&
          identity.InstanceID() == config.InstanceID() && identity.MagicNumber() == 7242784260273127067,
          "named config getters feed the exact runtime identity", tests_run, tests_failed);
   Expect(first.IsInitialized() && first.Symbol() == identity.Symbol() && first.Timeframe() == config.WorkingTimeframe() &&
          first.CycleId() == 1 && HasTick(first, expected_tick) && first.AccountBalance() == 10000.0 &&
          first.AccountEquity() == 10025.0, "cycle 1 publishes identity, timeframe, all tick fields and account values",
          tests_run, tests_failed);

   caller_tick.bid = 1.10100;
   caller_tick.ask = 1.10120;
   caller_tick.time += 1;
   caller_tick.time_msc += 1000;
   balance = 10025.0;
   equity = 10075.0;
   accepted = second.Initialize(identity, config.WorkingTimeframe(), 2, caller_tick, balance, equity, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                QUANTUM_COMPONENT_PLATFORM, snapshot_operation, tests_run, tests_failed);
   Expect(second.IsInitialized() && second.Symbol() == identity.Symbol() && second.Timeframe() == PERIOD_M15 &&
          second.CycleId() == 2 && HasTick(second, caller_tick) && second.AccountBalance() == 10025.0 &&
          second.AccountEquity() == 10075.0, "cycle 2 publishes independent values", tests_run, tests_failed);
   Expect(first.CycleId() == 1 && HasTick(first, expected_tick) && first.AccountBalance() == 10000.0 &&
          first.AccountEquity() == 10025.0, "cycle 1 survives caller mutation and cycle 2", tests_run, tests_failed);

   MqlTick returned_tick = first.Tick();
   returned_tick.bid = 2.0;
   Expect(returned_tick.bid == 2.0 && HasTick(first, expected_tick),
          "mutating the returned tick leaves its snapshot unchanged", tests_run, tests_failed);

   CQuantumMarketContext rejected;
   caller_tick.ask = caller_tick.bid - 0.00020;
   accepted = rejected.Initialize(identity, config.WorkingTimeframe(), 3, caller_tick, balance, equity, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_ERROR, QUANTUM_ERROR_VALIDATION_FAILED,
                QUANTUM_COMPONENT_PLATFORM, snapshot_operation, tests_run, tests_failed);
   Expect(!rejected.IsInitialized() && rejected.CycleId() == 0 && rejected.Symbol() == "",
          "invalid cycle leaves the new snapshot unpublished", tests_run, tests_failed);

   accepted = first.Initialize(identity, PERIOD_H1, 7, expected_tick, 1.0, 2.0, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_INVALID_STATE,
                QUANTUM_COMPONENT_PLATFORM, snapshot_operation, tests_run, tests_failed);
   Expect(first.CycleId() == 1 && first.Symbol() == "EURUSD" && first.Timeframe() == PERIOD_M15 &&
          first.AccountBalance() == 10000.0 && first.AccountEquity() == 10025.0 && HasTick(first, expected_tick) &&
          second.CycleId() == 2 && second.Symbol() == "EURUSD" && second.Timeframe() == PERIOD_M15 &&
          second.AccountBalance() == 10025.0 && second.AccountEquity() == 10075.0 && second.Tick().ask == 1.10120,
          "rejected snapshot operations preserve both published snapshots", tests_run, tests_failed);
   Expect(config.IsInitialized() && config.Symbol() == "EURUSD" && config.WorkingTimeframe() == PERIOD_M15 &&
          config.StrategyID() == "Q01" && config.InstanceID() == "Primary",
          "consumers preserve published configuration", tests_run, tests_failed);

   accepted = lifecycle.Stop(result);
   ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                QUANTUM_COMPONENT_ENGINE, "CQuantumEngineLifecycle.Stop", tests_run, tests_failed);
   accepted = lifecycle.Start(result);
   ExpectResult(accepted, result, QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_INVALID_STATE,
                QUANTUM_COMPONENT_ENGINE, "CQuantumEngineLifecycle.Start", tests_run, tests_failed);
   Expect(lifecycle.State() == QUANTUM_ENGINE_STATE_STOPPED && !lifecycle.IsRunning(),
          "stopped lifecycle remains terminal", tests_run, tests_failed);
   return identity.MagicNumber();
}

void TestStartupRejections(int &tests_run, int &tests_failed)
{
   SQuantumResult result;
   CQuantumConfig config;
   CQuantumRuntimeIdentity identity;
   CQuantumEngineLifecycle lifecycle;
   CQuantumMarketContext context;
   const MqlTick tick = FixtureTick();

   bool accepted = config.Initialize("EURUSD", "Q01", "Primary", PERIOD_CURRENT, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_ERROR, QUANTUM_ERROR_INVALID_ARGUMENT,
                QUANTUM_COMPONENT_CONFIGURATION, "CQuantumConfig.Initialize", tests_run, tests_failed);
   if(accepted)
   {
      accepted = identity.Initialize(config.StrategyID(), config.InstanceID(), config.Symbol(), result);
      Expect(!accepted, "invalid configuration must never yield a runtime", tests_run, tests_failed);
   }
   Expect(!config.IsInitialized() && !identity.IsInitialized() && lifecycle.State() == QUANTUM_ENGINE_STATE_CREATED,
          "invalid config gates startup before identity and lifecycle", tests_run, tests_failed);

   accepted = identity.Initialize("Q01", "", "EURUSD", result);
   ExpectResult(accepted, result, QUANTUM_STATUS_ERROR, QUANTUM_ERROR_INVALID_ARGUMENT,
                QUANTUM_COMPONENT_PLATFORM, "CQuantumRuntimeIdentity.Initialize", tests_run, tests_failed);
   accepted = lifecycle.Initialize(identity, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_ERROR, QUANTUM_ERROR_NOT_INITIALIZED,
                QUANTUM_COMPONENT_ENGINE, "CQuantumEngineLifecycle.Initialize", tests_run, tests_failed);
   accepted = context.Initialize(identity, PERIOD_M15, 1, tick, 10000.0, 10025.0, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_ERROR, QUANTUM_ERROR_NOT_INITIALIZED,
                QUANTUM_COMPONENT_PLATFORM, "CQuantumMarketContext.Initialize", tests_run, tests_failed);
   Expect(lifecycle.State() == QUANTUM_ENGINE_STATE_CREATED && !context.IsInitialized(),
          "failed identity leaves lifecycle and snapshot unpublished", tests_run, tests_failed);

   accepted = identity.Initialize("Q01", "Primary", "EURUSD", result);
   ExpectResult(accepted, result, QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE,
                QUANTUM_COMPONENT_PLATFORM, "CQuantumRuntimeIdentity.Initialize", tests_run, tests_failed);
   accepted = QuantumValidateAccountCompatibility(ACCOUNT_MARGIN_MODE_EXCHANGE, QUANTUM_RUNTIME_INDEPENDENT,
                                                   QUANTUM_SYMBOL_EXCLUSIVITY_UNKNOWN, result);
   ExpectResult(accepted, result, QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_DEPENDENCY_UNAVAILABLE,
                QUANTUM_COMPONENT_PLATFORM, "QuantumValidateAccountCompatibility", tests_run, tests_failed);
   if(accepted)
   {
      const bool began = lifecycle.Initialize(identity, result);
      Expect(!began, "incompatible account must never initialize a lifecycle", tests_run, tests_failed);
   }
   Expect(identity.IsInitialized() && identity.MagicNumber() == 7242784260273127067 &&
          lifecycle.State() == QUANTUM_ENGINE_STATE_CREATED && !context.IsInitialized(),
          "account policy blocks simulated startup without mutating valid identity", tests_run, tests_failed);
}

void TestRuntimeIsolation(int &tests_run, int &tests_failed)
{
   SQuantumResult result;
   CQuantumRuntimeIdentity primary;
   CQuantumRuntimeIdentity other_symbol;
   CQuantumRuntimeIdentity other_instance;
   CQuantumRuntimeIdentity duplicate;
   CQuantumMarketContext eurusd;
   CQuantumMarketContext gbpusd;
   const MqlTick tick = FixtureTick();
   Expect(primary.Initialize("Q01", "Primary", "EURUSD", result) && result.IsOk(),
          "primary identity initializes", tests_run, tests_failed);
   Expect(other_symbol.Initialize("Q01", "Primary", "GBPUSD", result) && result.IsOk(),
          "other-symbol identity initializes", tests_run, tests_failed);
   Expect(other_instance.Initialize("Q01", "Secondary", "EURUSD", result) && result.IsOk(),
          "same-symbol peer identity initializes", tests_run, tests_failed);
   Expect(duplicate.Initialize("Q01", "Primary", "EURUSD", result) && result.IsOk(),
          "duplicate fixture identity initializes", tests_run, tests_failed);

   Expect(eurusd.Initialize(primary, PERIOD_M15, 1, tick, 10000.0, 10025.0, result) && result.IsOk(),
          "EURUSD snapshot initializes", tests_run, tests_failed);
   Expect(gbpusd.Initialize(other_symbol, PERIOD_H1, 1, tick, 20000.0, 20025.0, result) && result.IsOk(),
          "GBPUSD snapshot initializes", tests_run, tests_failed);
   Expect(eurusd.Symbol() == "EURUSD" && gbpusd.Symbol() == "GBPUSD" && eurusd.Timeframe() == PERIOD_M15 &&
          gbpusd.Timeframe() == PERIOD_H1 && eurusd.AccountBalance() == 10000.0 && gbpusd.AccountBalance() == 20000.0 &&
          !primary.MatchesOwnership(gbpusd.Symbol(), primary.MagicNumber()),
          "different runtime symbols and snapshots stay isolated", tests_run, tests_failed);
   Expect(primary.CompareOwnership(other_symbol, result) == QUANTUM_RUNTIME_INDEPENDENT && result.IsOk(),
          "different symbols have independent ownership keys", tests_run, tests_failed);
   Expect(primary.CompareOwnership(other_instance, result) == QUANTUM_RUNTIME_INDEPENDENT && result.IsOk() &&
          primary.MagicNumber() != other_instance.MagicNumber(),
          "independent instances on the same symbol have distinct keys", tests_run, tests_failed);
   Expect(primary.CompareOwnership(duplicate, result) == QUANTUM_RUNTIME_DUPLICATE &&
          result.HasFailure() && result.ErrorCode == QUANTUM_ERROR_INVALID_STATE,
          "exact duplicates are detected before startup", tests_run, tests_failed);
}

void OnStart()
{
   int tests_run = 0;
   int tests_failed = 0;
   const long first = RunSuccessfulStartup(tests_run, tests_failed);
   const long second = RunSuccessfulStartup(tests_run, tests_failed);
   Expect(first > 0 && first == second, "independent runs produce the same valid identity and checked snapshots",
          tests_run, tests_failed);
   TestStartupRejections(tests_run, tests_failed);
   TestRuntimeIsolation(tests_run, tests_failed);

   Print("========================================");
   Print("PROJECT QUANTUM FOUNDATION INTEGRATION");
   Print("Tests Run    = ", tests_run);
   Print("Tests Passed = ", tests_run - tests_failed);
   Print("Tests Failed = ", tests_failed);
   Print("Final Result = ", tests_failed == 0 ? "PASS" : "FAIL");
   Print("========================================");
}
