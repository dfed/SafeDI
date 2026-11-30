---
paths:
  - "Sources/SafeDICore/Generators/{CLAUDE.md,ConfigurationStorage.swift,Construction*.swift,ContextStack.swift,DependencyTreeGenerator.swift,PublicMock*.swift,Scope*.swift,ValidationWalkObservation.swift}"
  - "Sources/SafeDICore/Generators/DependencyTreeGenerator+{Constructions,CycleValidation,DeclarationValidation,Errors,FulfillmentValidation,MockOrchestration,MockRootPromotion,ScopeMapping,SeamDriver}.swift"
  - "Sources/SafeDICore/Generators/Seam{BuilderFamilies,BuilderParameters,DeclarationGraph,ScopeEnumsByType}.swift"
  - "Sources/SafeDICore/Generators/Emission/{ArgumentSource,BindingDeclaration,BuilderBody,BuilderFunctionGraph,ConstructionTarget,Expression,FillInlining,GeneratedCode,LoopMemberNames}.swift"
  - "Sources/SafeDICore/Models/{Scope,Property,Dependency,CycleParameter}.swift"
  - "Sources/SafeDICore/Utilities/DeferredRelease.swift"
  - "Tests/**/*{Cycle,DeepTree,SendableBuilder,DiagnosticOrder,OnlyIfAvailable}*.swift"
---

# Cycle mechanisms: cycle edges, memoized walks, erasure

These parts of the cycle mechanisms load wherever `cycle-generation.md` does and also for the mock orchestration and the public mock generators, which read them without generation’s other rows. The rest of generation's table is in `cycle-generation.md`; validation's is in `cycle-validation.md`.

| Name | Scope | Set by / when | Role |
|------|-------|---------------|------|
| `isPropertyCycle` on a scope/node | Per-root, syntactic | `Scope.createScopeGenerator` when a property, as cycle validation sees it, repeats an entry of the ancestor stack built for the same concrete type | Terminates infinite descent during a single root's walk; differs between roots for the same underlying cycle. |
| `cycleEdges` (set of `CycleEdge`) | Global | `DependencyTreeGenerator.computeCycleEdges`, a DFS feedback arc set: successors in declaration order, starting from the types nothing instantiates in source order, then the rest in source order | Chooses a single back-edge per cycle consistently across all roots — required because shared `SafeDIMockConfiguration` structs must have one shape. The edge never follows type names: a cycle is entered where the declarations first lead into it (`SafeDIToolMockCycleEntryOrderTests` names a ring's types in every order); only a cycle two files lead into follows the order of those files. Consumed by struct generation AND override-path navigation in mock bodies. Each root returns the nodes of the types its tree configures (`MockLowering.configurationCode(of:…)`); `generateMockCode` keeps the first root's node for each type, in alphabetical root order, and only then generates that struct (`ScopeGenerator.generateConfigurationStruct`), so no root generates a struct that is thrown away. |

## Memoized walks

- A memoized walk with a cycle sentinel must not cache a result that took nothing from a scope still being walked: that result is wrong from any other entry point, and which entry point walks first can follow set order. `collectReceivedProperties` keeps such results only until the scope they lack finishes its walk. Such a walk enters a scope of a dense cycle once per path, so `collectReceivedProperties` first completes each strongly connected component of the scopes in passes (`completeReceivedPropertiesByComponent`): what a scope receives is judged property by property, so the least sets that satisfy the rule are what a walk from any entry finds. What a tree requires through `onlyIfAvailable` aliases is judged so until a pass ends with an alias of the cycle's own required: the cycle is then left to the walk, with every scope above it (`SafeDIToolReceivedPropertiesByComponentTests`). **A new part of `ReceivedProperties` either is judged property by property, growing only as its children's grow, or leaves its cycles to the walk.**

## Property kinds and erasure

- **`erasedToConcreteExistential: true` is orthogonal to the property's `PropertyType`.** The flag controls whether SafeDI wraps the concrete in the property's existential type at the call site; it does not determine whether the property itself is constant or lazy. The four combinations:

  | Decorator + property | `Property.PropertyType` | `isConstant` | Can be the deferred hop? |
  |----------------------|-------------------------|--------------|------------------------------|
  | `@Instantiated let x: Concrete` | `.constant` | `true` | No. |
  | `@Instantiated let x: Instantiator<T>` | `.instantiator` | `false` | Yes. |
  | `@Instantiated(erasedToConcreteExistential: true) let x: AnyProto` | `.constant` | `true` | No. |
  | `@Instantiated(erasedToConcreteExistential: true) let x: ErasedInstantiator<A, AnyP>` | `.erasedInstantiator` | `false` | Yes. |

  Any kind can close an accepted cycle and sit on a pruned back-edge; the hop that defers it is what the column says, and the erasure flag says nothing about either.
