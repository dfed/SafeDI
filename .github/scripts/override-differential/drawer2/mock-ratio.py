import os, re, sys
# mock-ratio.py RUN_DIR...: mocks run against mocks generated. A mock is generated where a module's generated code
# (k/<graph>/on/*.out.swift) declares `func mock(` in an extension of a type; it is run where the graph's probes
# (v/<graph>/probes.txt) call that type's mock(). Prints the ratio, and with --list each mock generated and not run.
listing = "--list" in sys.argv
generated_total, run_total, missing = 0, 0, []
for run in [argument for argument in sys.argv[1:] if not argument.startswith("--")]:
	for graph in sorted(os.listdir(os.path.join(run, "k"))):
		on = os.path.join(run, "k", graph, "on")
		probes = os.path.join(run, "v", graph, "probes.txt")
		if not os.path.isdir(on) or not os.path.isfile(probes):
			continue
		generated = set()
		for name in os.listdir(on):
			if not name.endswith(".out.swift"):
				continue
			current = None
			for line in open(os.path.join(on, name), errors="replace"):
				extension = re.match(r"^extension (\w+) \{", line)
				if extension:
					current = extension.group(1)
				elif current and re.search(r"\bstatic func mock\(", line):
					generated.add(current)
		probed = set(re.findall(r'__probe\("(\w+)\.mock\(', open(probes, errors="replace").read()))
		generated_total += len(generated)
		run_total += len(generated & probed)
		missing += [f"{graph}: {name}" for name in sorted(generated - probed)]
print(f"mocks run {run_total} of {generated_total} generated ({100 * run_total / max(generated_total, 1):.1f}%)")
if listing:
	print("\n".join(missing))
