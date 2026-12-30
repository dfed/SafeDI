---
paths:
  - "Tests/**/GraphFuzzerReleaseRule.swift"
  - "Tests/**/SafeDIToolReleaseRuleTests.swift"
---

# Graph fuzzer: release acceptance's rules for differences only generated code sees

A listed difference names one graph and its details. A rule names none: it says what kind of difference no code a person writes can see, and judges each graph anew on every run (`GraphFuzzerReleaseRule`). A graph whose every difference rules explain is class B, with one annotation for each rule.

- **None is in force.** `GraphFuzzerReleaseRule.inForce` is empty until the maintainer confirms a rule, and a graph that only a rule not in force would explain stays class F. Confirming one adds it there and changes `inForce_holdsNoRule_untilTheMaintainerHasConfirmedThem`.
- **The rule.** `builderIsHandedAnotherValueToo`: generated code hands a place's builder a value more; a value less, or another one, is no such difference. It doesn't judge whether the added value is the right one. A builder of another round of a loop is another builder, however equal what it builds, so no rule explains generated code that reaches one.
- **What every rule asks besides.** Each difference is one of a probe that only generated code's calls stand for, `Type.__safeDI_mock(…)` or `Type(__safeDI_…)`. The same type has a probe that calls it as a person does, and every such probe agrees. The older release offers no parameter that this tree lacks. The objects are created in one order, but for instances of lazily instantiated wrappers that this tree creates later, which are accepted in any graph (`differsOnlyInLaterLazyInstances`) and so need no rule here. All of it holds for the graph with each type's properties reversed too, which is generated, compiled and compared each time.
- **What the comparison leaves out.** Two samples of different places are no pair while the creation order is compared, and an argument that only one release hands a builder has no line to differ from. `DifferentialValueComparison.differencesBeyondLaterLazyInstances`, which is what the rules read, holds both beside `differences`, without the creation orders in which lazy instances only come later. They make no graph a break on their own, so a builder that is handed one structure by the older release and nothing by this tree is seen only in a graph that another difference brings before the rules.
- **What it can't see.** A builder of a level between the entry and the place takes its arguments unread (`takingUnused`), so a value handed there is compared only through what the place's builder is handed. The arguments' own share of traversals can be spent (`spentHandedArgumentTraversals`), and what lies beyond is not compared.
- **Tests.** `SafeDIToolReleaseRuleTests` plants each case as the file that a release writes for a listed graph's root, by two scripts that stand for the tools: a value less, no value, another value, the builder of another property that builds an equal value, the same in the second round alone, a changed answer or a lost parameter of what a person calls, a lazy value created earlier, and a fault in the reversed property order alone.
