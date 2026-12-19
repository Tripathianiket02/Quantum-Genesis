#property strict

#include "../Core/AccountCompatibility.mqh"
#include "../Core/Config.mqh"

void AssertTrue(const bool passed, const string label, int &tests_run, int &tests_failed)
{
   tests_run++;
   if(!passed)
   {
      tests_failed++;
      Print("FAIL: ", label);
   }
}

void CheckPolicy(const ENUM_ACCOUNT_MARGIN_MODE mode, const ENUM_QUANTUM_RUNTIME_RELATION ownership,
                 const ENUM_QUANTUM_SYMBOL_EXCLUSIVITY exclusivity,
                 const ENUM_QUANTUM_STATUS expected_status, const ENUM_QUANTUM_ERROR_CODE expected_error,
                 const string label, int &tests_run, int &tests_failed)
{
   SQuantumResult result;
   result.SetWarning(QUANTUM_COMPONENT_TEST, QUANTUM_ERROR_INTERNAL, "old operation", "old message", "old recovery");
   const bool accepted = QuantumValidateAccountCompatibility(mode, ownership, exclusivity, result);
   AssertTrue(accepted == (expected_status == QUANTUM_STATUS_OK), label + " return value", tests_run, tests_failed);
   AssertTrue(result.Status == expected_status && result.ErrorCode == expected_error &&
              result.Component == QUANTUM_COMPONENT_PLATFORM &&
              result.Operation == "QuantumValidateAccountCompatibility" && result.Message != "" &&
              result.Message != "old message" &&
              (accepted ? result.Recovery == "" : (result.Recovery != "" && result.Recovery != "old recovery")),
              label + " writes complete diagnostics", tests_run, tests_failed);

   SQuantumResult repeated;
   const bool accepted_again = QuantumValidateAccountCompatibility(mode, ownership, exclusivity, repeated);
   AssertTrue(accepted_again == accepted && repeated.Status == result.Status && repeated.ErrorCode == result.ErrorCode &&
              repeated.Component == result.Component && repeated.Operation == result.Operation &&
              repeated.Message == result.Message && repeated.Recovery == result.Recovery,
              label + " deterministic repeat", tests_run, tests_failed);
}

void TestAccountPolicy(int &tests_run, int &tests_failed)
{
   CQuantumConfig config;
   CQuantumRuntimeIdentity identity;
   CQuantumRuntimeIdentity other;
   SQuantumResult result;
   AssertTrue(config.Initialize("EURUSD", "Q01", "Primary", PERIOD_M15, result) && result.IsOk(),
              "account fixture config initializes", tests_run, tests_failed);
   AssertTrue(identity.Initialize(config.StrategyID(), config.InstanceID(), config.Symbol(), result) && result.IsOk(),
              "account fixture identity initializes", tests_run, tests_failed);
   AssertTrue(other.Initialize("Q01", "Secondary", "EURUSD", result) && result.IsOk(),
              "account fixture peer initializes", tests_run, tests_failed);
   const long magic_number = identity.MagicNumber();
   const long other_magic_number = other.MagicNumber();
   const ENUM_QUANTUM_RUNTIME_RELATION independent = identity.CompareOwnership(other, result);
   AssertTrue(independent == QUANTUM_RUNTIME_INDEPENDENT && result.IsOk(),
              "same-symbol hedge fixtures have independent ownership keys", tests_run, tests_failed);
   const ENUM_QUANTUM_RUNTIME_RELATION collision =
      identity.CompareOwnership("Q01", "Secondary", "EURUSD", magic_number, result);
   AssertTrue(collision == QUANTUM_RUNTIME_OWNERSHIP_CONFLICT && result.HasFailure(),
              "injected same-symbol key conflict", tests_run, tests_failed);

   CheckPolicy(ACCOUNT_MARGIN_MODE_RETAIL_HEDGING, independent, QUANTUM_SYMBOL_EXCLUSIVITY_CONFLICT,
               QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE, "hedging, independent keys on a shared symbol", tests_run, tests_failed);
   CheckPolicy(ACCOUNT_MARGIN_MODE_RETAIL_HEDGING, collision, QUANTUM_SYMBOL_EXCLUSIVITY_UNKNOWN,
               QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_VALIDATION_FAILED, "hedging, same ownership key", tests_run, tests_failed);
   CheckPolicy(ACCOUNT_MARGIN_MODE_RETAIL_HEDGING, QUANTUM_RUNTIME_DUPLICATE, QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED,
               QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_VALIDATION_FAILED, "hedging, exact duplicate", tests_run, tests_failed);
   CheckPolicy(ACCOUNT_MARGIN_MODE_RETAIL_HEDGING, QUANTUM_RUNTIME_INVALID, QUANTUM_SYMBOL_EXCLUSIVITY_UNKNOWN,
               QUANTUM_STATUS_ERROR, QUANTUM_ERROR_INVALID_ARGUMENT, "hedging, invalid ownership evidence", tests_run, tests_failed);

   const ENUM_ACCOUNT_MARGIN_MODE net_modes[] = {ACCOUNT_MARGIN_MODE_RETAIL_NETTING, ACCOUNT_MARGIN_MODE_EXCHANGE};
   for(int index = 0; index < ArraySize(net_modes); index++)
   {
      const ENUM_ACCOUNT_MARGIN_MODE mode = net_modes[index];
      const string label = EnumToString(mode);
      CheckPolicy(mode, independent, QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED,
                  QUANTUM_STATUS_OK, QUANTUM_ERROR_NONE, label + " confirmed exclusivity", tests_run, tests_failed);
      CheckPolicy(mode, independent, QUANTUM_SYMBOL_EXCLUSIVITY_CONFLICT,
                  QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_VALIDATION_FAILED, label + " same-symbol conflict", tests_run, tests_failed);
      CheckPolicy(mode, independent, QUANTUM_SYMBOL_EXCLUSIVITY_UNKNOWN,
                  QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_DEPENDENCY_UNAVAILABLE, label + " unknown exclusivity", tests_run, tests_failed);
      CheckPolicy(mode, collision, QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED,
                  QUANTUM_STATUS_BLOCKED, QUANTUM_ERROR_VALIDATION_FAILED, label + " conflicting key", tests_run, tests_failed);
   }

   CheckPolicy((ENUM_ACCOUNT_MARGIN_MODE)999, independent, QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED,
               QUANTUM_STATUS_ERROR, QUANTUM_ERROR_INVALID_ARGUMENT, "unsupported account mode", tests_run, tests_failed);
   AssertTrue(config.IsInitialized() && config.Symbol() == "EURUSD" && config.StrategyID() == "Q01" &&
              config.InstanceID() == "Primary" && config.WorkingTimeframe() == PERIOD_M15,
              "policy evaluation preserves config", tests_run, tests_failed);
   AssertTrue(identity.IsInitialized() && identity.Symbol() == "EURUSD" && identity.StrategyID() == "Q01" &&
              identity.InstanceID() == "Primary" && identity.MagicNumber() == magic_number &&
              other.IsInitialized() && other.Symbol() == "EURUSD" && other.StrategyID() == "Q01" &&
              other.InstanceID() == "Secondary" && other.MagicNumber() == other_magic_number,
              "policy evaluation preserves both identities", tests_run, tests_failed);
}

void OnStart()
{
   int tests_run = 0;
   int tests_failed = 0;
   TestAccountPolicy(tests_run, tests_failed);

   Print("========================================");
   Print("PROJECT QUANTUM ACCOUNT COMPATIBILITY");
   Print("Tests Run    = ", tests_run);
   Print("Tests Passed = ", tests_run - tests_failed);
   Print("Tests Failed = ", tests_failed);
   Print("Final Result = ", tests_failed == 0 ? "PASS" : "FAIL");
   Print("========================================");
}
