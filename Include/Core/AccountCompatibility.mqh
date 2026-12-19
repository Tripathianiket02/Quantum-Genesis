#ifndef __QUANTUM_CORE_ACCOUNT_COMPATIBILITY_MQH__
#define __QUANTUM_CORE_ACCOUNT_COMPATIBILITY_MQH__

#include "RuntimeIdentity.mqh"

enum ENUM_QUANTUM_SYMBOL_EXCLUSIVITY
{
   QUANTUM_SYMBOL_EXCLUSIVITY_UNKNOWN = 0,
   QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED = 1,
   QUANTUM_SYMBOL_EXCLUSIVITY_CONFLICT = 2
};

// The Platform Layer supplies account mode and ownership evidence. Independent
// ownership keys are required in every mode; net position modes also require
// confirmed symbol exclusivity. A successful result covers this policy only.
bool QuantumValidateAccountCompatibility(const ENUM_ACCOUNT_MARGIN_MODE account_mode,
                                         const ENUM_QUANTUM_RUNTIME_RELATION ownership,
                                         const ENUM_QUANTUM_SYMBOL_EXCLUSIVITY exclusivity,
                                         SQuantumResult &result)
{
   const string operation = "QuantumValidateAccountCompatibility";
   if(account_mode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING &&
      account_mode != ACCOUNT_MARGIN_MODE_RETAIL_NETTING &&
      account_mode != ACCOUNT_MARGIN_MODE_EXCHANGE)
   {
      result.SetError(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_INVALID_ARGUMENT, operation,
                      "Unsupported account margin mode.",
                      "Supply a supported account margin mode from the Platform Layer.");
      return false;
   }

   if(ownership == QUANTUM_RUNTIME_DUPLICATE || ownership == QUANTUM_RUNTIME_OWNERSHIP_CONFLICT)
   {
      result.SetBlocked(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_VALIDATION_FAILED, operation,
                        "A duplicate runtime or conflicting ownership key was supplied.",
                        "Resolve the ownership conflict before starting the runtime.");
      return false;
   }

   if(ownership != QUANTUM_RUNTIME_INDEPENDENT)
   {
      result.SetError(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_INVALID_ARGUMENT, operation,
                      "Valid ownership-key evidence is required.",
                      "Supply the result of checking the runtime's ownership key.");
      return false;
   }

   if(account_mode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      if(exclusivity == QUANTUM_SYMBOL_EXCLUSIVITY_CONFLICT)
      {
         result.SetBlocked(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_VALIDATION_FAILED, operation,
                           "Another owner manages the same symbol on a net position account.",
                           "Resolve the same-symbol conflict before starting the runtime.");
         return false;
      }

      if(exclusivity != QUANTUM_SYMBOL_EXCLUSIVITY_CONFIRMED)
      {
         result.SetBlocked(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_DEPENDENCY_UNAVAILABLE, operation,
                           "Exclusive symbol ownership has not been established.",
                           "Have the Platform Layer confirm exclusive symbol ownership before startup.");
         return false;
      }
   }

   result.SetOk(QUANTUM_COMPONENT_PLATFORM, operation, "Account ownership policy satisfied by the supplied evidence.");
   return true;
}

#endif // __QUANTUM_CORE_ACCOUNT_COMPATIBILITY_MQH__
