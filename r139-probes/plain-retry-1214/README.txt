r139 retry 2026-12-14 (throwaway, never to land). Line 364 72031bccc + instrumented-switch-0942.diff + R139_PLAIN env:
the filter at NodeRecords.swift:~3217 drops only mates the closed-on member receives as @Received (onlyIfAvailable: false), no alias.
Modes: line (no env), plain (R139_SWITCH=1 R139_PLAIN=1), all (R139_SWITCH=1 R139_FILTER_ALL=1, the earlier over-broad filter).
Variants are 362 with Panel's childBuilder: renamed (fulfilledByDependencyNamed), oia (onlyIfAvailable), erased (ErasedInstantiator
everywhere), sendable (SendableInstantiator everywhere). Plain = 362 itself. Kit results vs 2.4.5 (kit 4453a828805948db), both modes: kit-*.out.
