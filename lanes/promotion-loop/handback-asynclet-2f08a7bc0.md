# Head 2f08a7bc018cc6805ff4333c1392a23ece782d83 (claude/promotion-loop-async-let-rule, on 7225f1b565183628978a7d88ad7391d2f692b49e = line 611daa03e + the cut-A crash fix)
Source rule asyncLet: SourceRuleTests fails every `async let` under Sources and Plugins unless waived with why no task-local scope opens while the child runs (Swift 6.2 aborts "freed pointer was not the last allocation"; the census crash on 611daa03e). DependencyTreeGenerator's roots-beside-mocks `async let` is waived by its existing comment (lead). QueryCommand's `query needs` ran its production view in an `async let` beside the mock view (since 2.4.3): now the two views run in turn. Generated code untouched.
tests: 2f08a7bc018cc6805ff4333c1392a23ece782d83: SourceRuleTests pass (incl. 4 new cases); SafeDIToolQueryTests, SafeDIToolQueryGraphTests pass (285 tests).
lint: 2f08a7bc018cc6805ff4333c1392a23ece782d83: clean (./CLI/lint.sh --check).
coverage: 2f08a7bc018cc6805ff4333c1392a23ece782d83: changed Sources lines are a comment, a waiver and the two awaits of query needs, which every query test runs.
values: 2f08a7bc018cc6805ff4333c1392a23ece782d83: no generated text changes (generate's path changes by a comment only; query output order unchanged).
speed: 2f08a7bc018cc6805ff4333c1392a23ece782d83: no hot path touched for generate; query needs runs its two views in turn (one-off command).
removes: 2f08a7bc018cc6805ff4333c1392a23ece782d83: none: no tree declaration.
mt200f16: 2f08a7bc018cc6805ff4333c1392a23ece782d83: pending (generate unchanged)
H1200: 2f08a7bc018cc6805ff4333c1392a23ece782d83: pending (generate unchanged)
work: 2f08a7bc018cc6805ff4333c1392a23ece782d83: nothing new per seam or per mock.
next: 2.4.8 shared frozen scope map overlay; then the mocks' overlap back through a task group with repeat runs.
