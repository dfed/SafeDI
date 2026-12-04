import re, sys
# mutate.py MUTANT OUTPUT SOURCE: rewrites one module's generated code (OUTPUT) the way a generator defect would, for the
# harness's controls (mutant-tool.sh). SOURCE is the module's own Swift file, read for the parameters of each initializer.
#   swap    two arguments of one type passed to one initializer change places
#   nil     an optional argument of an initializer is passed nil
#   fresh   a value the tree builds once and hands to two receivers is built again for the last of them
#   reorder two constructions of one block, neither reading the other, are bound in the other order
#   eager   a LazilyInstantiated is read as soon as it is bound, so its value is created early
#   cached  an Instantiator hands out the instance it built first on every later call
# Prints how many sites it changed to standard error; a control whose graph changes none is not a control of that kind.
mutant, output, source = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(output).read().split("\n")
changed = 0


def top_level_split(arguments):
	parts, depth, current = [], 0, ""
	for character in arguments:
		if character in "([{<":
			depth += 1
		elif character in ")]}>":
			depth -= 1
		if character == "," and depth == 0:
			parts.append(current)
			current = ""
		else:
			current += character
	if current.strip():
		parts.append(current)
	return parts


def initializer_parameters():
	# Each type's init parameters (label -> type), from `init(...)` lines that follow a type declaration of the source.
	parameters, current = {}, None
	for line in open(source).read().split("\n"):
		declaration = re.search(r"\b(?:class|struct|actor) (\w+)", line)
		if declaration:
			current = declaration.group(1)
		initializer = re.match(r"^\s*(?:public |package |)init\((.*)\) \{", line)
		if current and initializer:
			labels = {}
			for part in top_level_split(initializer.group(1)):
				match = re.match(r"^\s*(\w+): ([^=]+?)\s*(=.*)?$", part)
				if match:
					labels[match.group(1)] = match.group(2).strip()
			parameters[current] = labels
	return parameters


call = re.compile(r"\b([A-Z]\w*)\((.*)\)\s*$")
if mutant in ("swap", "nil"):
	parameters = initializer_parameters()
	for index, line in enumerate(text):
		match = call.search(line)
		if not match or match.group(1) not in parameters:
			continue
		labels = parameters[match.group(1)]
		arguments = top_level_split(match.group(2))
		pairs = [re.match(r"^\s*(\w+): (.*)$", argument) for argument in arguments]
		if not all(pairs):
			continue
		pairs = [(pair.group(1), pair.group(2).strip()) for pair in pairs]
		if mutant == "swap":
			for first in range(len(pairs)):
				second = next((other for other in range(first + 1, len(pairs)) if labels.get(pairs[other][0]) == labels.get(pairs[first][0]) and labels.get(pairs[first][0]) and pairs[other][1] != pairs[first][1]), None)
				if second is not None:
					pairs[first], pairs[second] = (pairs[first][0], pairs[second][1]), (pairs[second][0], pairs[first][1])
					break
			else:
				continue
		else:
			optional = next((position for position, (label, value) in enumerate(pairs) if labels.get(label, "").endswith("?") and value != "nil"), None)
			if optional is None:
				continue
			pairs[optional] = (pairs[optional][0], "nil")
		rebuilt = ", ".join(f"{label}: {value}" for label, value in pairs)
		text[index] = line[: match.start(2)] + rebuilt + line[match.end(2):]
		changed += 1
elif mutant == "fresh":
	bound = re.compile(r"^(\s*)let (\w+)(: [^=]+)? = __safeDI_(\w+)\(\)$")
	for index, line in enumerate(text):
		match = bound.match(line)
		if not match or match.group(2) != match.group(4):
			continue
		indent, name = len(match.group(1)), match.group(2)
		uses = []
		for later in range(index + 1, len(text)):
			stripped = text[later].strip()
			if stripped and len(text[later]) - len(text[later].lstrip()) < indent:
				break
			if re.search(rf"\b{name}: {name}\b(?![.\w])", text[later]) and call.search(text[later]):
				uses.append(later)
		if len(uses) >= 2:
			last = uses[-1]
			text[last] = re.sub(rf"\b{name}: {name}\b(?![.\w])", f"{name}: __safeDI_{name}()", text[last], count=1)
			changed += 1
elif mutant == "reorder":
	# Moves `let a = __safeDI_a()` to just after the next `let b = __safeDI_b()` of its block, where nothing between the two
	# (b's builder function included) reads `a`, so `b` is built first.
	bound = re.compile(r"^(\s*)let (\w+)(: [^=]+)? = __safeDI_(\w+)\(\)$")
	index = 0
	while index < len(text):
		first = bound.match(text[index])
		if not first:
			index += 1
			continue
		indent, name = len(first.group(1)), first.group(2)
		later = index + 1
		while later < len(text):
			line = text[later]
			if line.strip() and len(line) - len(line.lstrip()) < indent:
				later = None
				break
			if re.search(rf"\b{re.escape(name)}\b", line):
				later = None
				break
			second = bound.match(line)
			if second and len(second.group(1)) == indent:
				break
			later += 1
		if later is None or later >= len(text):
			index += 1
			continue
		moved = text.pop(index)
		text.insert(later, moved)
		changed += 1
		index = later + 1
elif mutant == "eager":
	lazy = re.compile(r"^(\s*)let (\w+)(: [^=]+)? = .*\bLazilyInstantiated<")
	for index, line in enumerate(text):
		match = lazy.match(line)
		if match and "?" not in line and " if let " not in line and ".map" not in line:  # an optional wrapper (`x: LazilyInstantiated<X>?`, `if let`, `.map`) has no plain instance
			text[index] = line + f"; _ = {match.group(2)}.instance"
			changed += 1
elif mutant == "cached":
	for index, line in enumerate(text):
		new = re.sub(r"\b(Instantiator<[^()]*>)\((__safeDI_\w+)\)", r"\1(__mutationCached(\2))", line)
		if new != line:
			text[index] = new
			changed += 1
	if changed:
		text += [
			"private func __mutationCached<R>(_ build: @escaping () -> R) -> () -> R { var built: R?; return { if let built { return built }; let value = build(); built = value; return value } }",
			"private func __mutationCached<A, R>(_ build: @escaping (A) -> R) -> (A) -> R { var built: R?; return { if let built { return built }; let value = build($0); built = value; return value } }",
		]
else:
	print(f"unknown mutant {mutant}", file=sys.stderr)
	sys.exit(2)
open(output, "w").write("\n".join(text))
print(f"{mutant}: {changed} sites", file=sys.stderr)
