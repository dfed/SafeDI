# Head f3de8e9324556e8bf13415041d9d80cdc73b13e7 (claude/promotion-loop-r142-treenames, on line 2a3b8ff87d0ca01226647fe518664cd7e474e874): CI failure 3 on 01a35995d (R142 MockRootTreeSkip)
Test-only. mock_keepsTree_whenWorldRefusesTreeNames, renamed mock_leavesTreeUnbuilt_whenPathDecidesWhetherLazyTwinClosesOrOpens, now expects "left unbuilt" (the world's names close a twin on the twin above it, as rings' failure 4, 9ab83df5e). Its second assertion, unchanged, checks that the mock written without the tree equals the one the tree writes, so the text, values and creation order are the tree's. Unused helper expectTreeKept removed.
tests: f3de8e9324556e8bf13415041d9d80cdc73b13e7: SourceRuleTests pass (no Sources change); the updated test passes with compile verification on (Linux, Swift 6.2).
lint: f3de8e9324556e8bf13415041d9d80cdc73b13e7: clean (./CLI/lint.sh).
coverage: f3de8e9324556e8bf13415041d9d80cdc73b13e7: no change under Sources or Plugins.
values: f3de8e9324556e8bf13415041d9d80cdc73b13e7: no generated text changes; the mock equals the tree's (asserted).
speed: f3de8e9324556e8bf13415041d9d80cdc73b13e7: no change under Sources or Plugins.
removes: f3de8e9324556e8bf13415041d9d80cdc73b13e7: none.
mt200f16: f3de8e9324556e8bf13415041d9d80cdc73b13e7: pending (test-only)
H1200: f3de8e9324556e8bf13415041d9d80cdc73b13e7: pending (test-only)
work: f3de8e9324556e8bf13415041d9d80cdc73b13e7: nothing new per seam or per mock.
next: Linux crash proof runs for 25e668c47.
