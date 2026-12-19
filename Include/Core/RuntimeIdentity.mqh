#ifndef __QUANTUM_CORE_RUNTIME_IDENTITY_MQH__
#define __QUANTUM_CORE_RUNTIME_IDENTITY_MQH__

#include "Types.mqh"

//+------------------------------------------------------------------+
//| Project Quantum — Runtime Identity                               |
//| Owner: Platform foundation / Configuration foundation             |
//| Consumers: every instance-scoped component that needs ownership   |
//| Mutability: initialize once, read thereafter                      |
//| Lifetime: one Quantum runtime instance                            |
//+------------------------------------------------------------------+

enum ENUM_QUANTUM_RUNTIME_RELATION
{
   QUANTUM_RUNTIME_INVALID = 0,
   QUANTUM_RUNTIME_DUPLICATE = 1,
   QUANTUM_RUNTIME_OWNERSHIP_CONFLICT = 2,
   QUANTUM_RUNTIME_INDEPENDENT = 3
};

class CQuantumRuntimeIdentity
{
private:
   string m_symbol;
   string m_strategy_id;
   string m_instance_id;
   long   m_magic_number;
   bool   m_initialized;

   bool IsNonEmpty(const string value) const
   {
      return (StringLen(value) > 0);
   }

   bool HasLeadingOrTrailingWhitespace(const string value) const
   {
      string trimmed_value = value;
      StringTrimLeft(trimmed_value);
      StringTrimRight(trimmed_value);
      return (trimmed_value != value);
   }

   ulong HashByte(const ulong hash, const ulong byte_value) const
   {
      const ulong fnv_prime = 1099511628211;
      // Unsigned product gives the low 64 bits required by FNV-1a.
      return (hash ^ byte_value) * fnv_prime;
   }

   ulong HashField(const ulong hash_value, const string value) const
   {
      ulong hash = hash_value;
      const int length = StringLen(value);
      const ulong code_unit_count = (ulong)length;
      const ulong byte_mask = 255;

      // Four little-endian bytes of UTF-16 code-unit count, then each code
      // unit as two little-endian bytes, without a terminator or normalization.
      for(int shift = 0; shift < 32; shift += 8)
         hash = HashByte(hash, (code_unit_count >> shift) & byte_mask);

      for(int index = 0; index < length; index++)
      {
         const ulong code_unit = (ulong)StringGetCharacter(value, index);
         hash = HashByte(hash, code_unit & byte_mask);
         hash = HashByte(hash, code_unit >> 8);
      }

      return hash;
   }

   long CalculateMagicNumber(const string strategy_id,
                             const string symbol,
                             const string instance_id) const
   {
      ulong hash = 14695981039346656037;
      hash = HashField(hash, strategy_id);
      hash = HashField(hash, symbol);
      hash = HashField(hash, instance_id);

      const long magic_number = (long)(hash & (ulong)LONG_MAX);
      return (magic_number == 0 ? (long)1 : magic_number);
   }

   bool MatchesIdentifiers(const string strategy_id, const string instance_id) const
   {
      return (m_strategy_id == strategy_id && m_instance_id == instance_id);
   }

public:
   CQuantumRuntimeIdentity()
   {
      m_symbol = "";
      m_strategy_id = "";
      m_instance_id = "";
      m_magic_number = 0;
      m_initialized = false;
   }

   bool Initialize(const string strategy_id,
                   const string instance_id,
                   const string symbol,
                   SQuantumResult &result)
   {
      if(m_initialized)
      {
         result.SetBlocked(QUANTUM_COMPONENT_PLATFORM,
                           QUANTUM_ERROR_INVALID_STATE,
                           "CQuantumRuntimeIdentity.Initialize",
                           "RuntimeIdentity is already initialized and immutable for this runtime lifetime.",
                           "Create a new runtime identity instance instead of mutating this one.");
         return false;
      }

      if(!IsNonEmpty(strategy_id))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM,
                         QUANTUM_ERROR_INVALID_ARGUMENT,
                         "CQuantumRuntimeIdentity.Initialize",
                         "StrategyID is required.",
                         "Provide the configured Quantum strategy identifier during initialization.");
         return false;
      }

      if(HasLeadingOrTrailingWhitespace(strategy_id))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM,
                         QUANTUM_ERROR_INVALID_ARGUMENT,
                         "CQuantumRuntimeIdentity.Initialize",
                         "StrategyID must not contain leading or trailing whitespace.",
                         "Remove leading or trailing whitespace from StrategyID before initialization.");
         return false;
      }

      if(!IsNonEmpty(instance_id))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM,
                         QUANTUM_ERROR_INVALID_ARGUMENT,
                         "CQuantumRuntimeIdentity.Initialize",
                         "InstanceID is required to distinguish multiple instances of the same strategy.",
                         "Provide a configured instance identifier during initialization.");
         return false;
      }

      if(HasLeadingOrTrailingWhitespace(instance_id))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM,
                         QUANTUM_ERROR_INVALID_ARGUMENT,
                         "CQuantumRuntimeIdentity.Initialize",
                         "InstanceID must not contain leading or trailing whitespace.",
                         "Remove leading or trailing whitespace from InstanceID before initialization.");
         return false;
      }

      if(!IsNonEmpty(symbol))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM,
                         QUANTUM_ERROR_INVALID_ARGUMENT,
                         "CQuantumRuntimeIdentity.Initialize",
                         "Symbol is required for symbol-scoped runtime binding.",
                         "Pass the bound chart/runtime symbol during initialization.");
         return false;
      }

      if(HasLeadingOrTrailingWhitespace(symbol))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM,
                         QUANTUM_ERROR_INVALID_ARGUMENT,
                         "CQuantumRuntimeIdentity.Initialize",
                         "Symbol must not contain leading or trailing whitespace.",
                         "Remove leading or trailing whitespace from Symbol before initialization.");
         return false;
      }

      const long magic_number = CalculateMagicNumber(strategy_id, symbol, instance_id);

      m_strategy_id = strategy_id;
      m_instance_id = instance_id;
      m_symbol = symbol;
      m_magic_number = magic_number;
      m_initialized = true;

      result.SetOk(QUANTUM_COMPONENT_PLATFORM,
                   "CQuantumRuntimeIdentity.Initialize",
                   "RuntimeIdentity initialized.");
      return true;
   }

   bool IsInitialized() const
   {
      return m_initialized;
   }

   string Symbol() const
   {
      return m_symbol;
   }

   string StrategyID() const
   {
      return m_strategy_id;
   }

   string InstanceID() const
   {
      return m_instance_id;
   }

   long MagicNumber() const
   {
      return m_magic_number;
   }

   bool MatchesOwnership(const string symbol, const long magic_number) const
   {
      return (m_initialized && symbol == m_symbol && magic_number == m_magic_number);
   }

   bool SameRuntimeAs(const CQuantumRuntimeIdentity &other) const
   {
      return (other.IsInitialized() && MatchesOwnership(other.Symbol(), other.MagicNumber()) &&
              MatchesIdentifiers(other.StrategyID(), other.InstanceID()));
   }

   // Compare explicit ownership claims. This check requires no active-instance discovery.
   ENUM_QUANTUM_RUNTIME_RELATION CompareOwnership(const string strategy_id,
                                                   const string instance_id,
                                                   const string symbol,
                                                   const long magic_number,
                                                   SQuantumResult &result) const
   {
      const string operation = "CQuantumRuntimeIdentity.CompareOwnership";
      if(!m_initialized)
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_NOT_INITIALIZED, operation,
                         "The local runtime identity is unpublished.",
                         "Initialize the runtime identity before comparing ownership.");
         return QUANTUM_RUNTIME_INVALID;
      }

      if(magic_number <= 0 || !IsNonEmpty(strategy_id) || !IsNonEmpty(instance_id) || !IsNonEmpty(symbol) ||
         HasLeadingOrTrailingWhitespace(strategy_id) || HasLeadingOrTrailingWhitespace(instance_id) ||
         HasLeadingOrTrailingWhitespace(symbol))
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_INVALID_ARGUMENT, operation,
                         "The supplied ownership record has invalid identifiers or magic number.",
                         "Supply the original identifiers and positive full-width magic number.");
         return QUANTUM_RUNTIME_INVALID;
      }

      if(!MatchesOwnership(symbol, magic_number))
      {
         result.SetOk(QUANTUM_COMPONENT_PLATFORM, operation, "The supplied runtimes have independent ownership keys.");
         return QUANTUM_RUNTIME_INDEPENDENT;
      }

      if(MatchesIdentifiers(strategy_id, instance_id))
      {
         result.SetBlocked(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_INVALID_STATE, operation,
                           "The supplied runtime identity is an exact duplicate.",
                           "Resolve the duplicate runtime before startup.");
         return QUANTUM_RUNTIME_DUPLICATE;
      }

      result.SetBlocked(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_VALIDATION_FAILED, operation,
                        "Different runtimes share the same symbol and magic number.",
                        "Resolve the conflicting ownership key before startup.");
      return QUANTUM_RUNTIME_OWNERSHIP_CONFLICT;
   }

   ENUM_QUANTUM_RUNTIME_RELATION CompareOwnership(const CQuantumRuntimeIdentity &other,
                                                   SQuantumResult &result) const
   {
      if(!other.IsInitialized())
      {
         result.SetError(QUANTUM_COMPONENT_PLATFORM, QUANTUM_ERROR_NOT_INITIALIZED,
                         "CQuantumRuntimeIdentity.CompareOwnership", "The supplied runtime identity is unpublished.",
                         "Initialize the supplied runtime identity before comparing ownership.");
         return QUANTUM_RUNTIME_INVALID;
      }

      return CompareOwnership(other.StrategyID(), other.InstanceID(), other.Symbol(), other.MagicNumber(), result);
   }
};

#endif // __QUANTUM_CORE_RUNTIME_IDENTITY_MQH__
