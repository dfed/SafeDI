# Counted-defaults override differential driver (value harness)

Entry: diff-row48.sh (ON_TOOL = head, OFF_TOOL = 2.4.5 ae642c3f5).
- batch-stamp.sh SRC FIRST LAST FLAG OUT: seeds FIRST..LAST, both orders (f, r), 8 at a time, through RUNNER.
- run-any-stamp2.sh SRC SEED ORDER: draws (switch-attack/gen3.py or gen2.py), stamps every init with a counted default (stamp.py),
  generates with both tools (switch-attack/two-module-generate.sh), then compiles and probes every override with drawer2/drawer-every-field.sh.
  One line per graph: "probes N, dropped N, differing N" or "rejected by both" or "GENERATE DIFFERS".
- counts.py DIR: per probe, evaluations on each side and kept order; run over RUN_DIR/v/<graph> after the sweep.
- Needs: DRAWER_RUNTIME (a built SafeDI runtime module: libSafeDI.a + swiftmodule), DRAWER_MACRO_PLUGIN (SafeDIMacros-tool built from the head), swift on PATH.
- switch-attack/ is a copy of the drawer branch's .github/scripts/switch-attack. drawer2/drawer-override-probes.py spells each mock parameter by its type (a closure for a closure, the expression for an @autoclosure, a value for a value) and ends every probe line with its kinds (`// kind: ...`); drawer2/dropped-kinds.py RUN/v counts each kind probed and dropped and fails when a kind was dropped in every graph that drew it. Run it after every sweep.
Paths inside the scripts point at my container's scratchpad; replace them with the copies here.
Graphs: gen3 seeds 0-249 flag wec, gen3 250-499 flag mwec, gen2 0-499 flag mv; each seed in both orders (2,000 graphs).
