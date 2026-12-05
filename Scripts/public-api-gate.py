#!/usr/bin/env python3
"""public-api-gate.py BASE_TOOL HEAD_TOOL FIXTURE_DIR WORK_DIR [LIMIT]

Generates every graph of FIXTURE_DIR (the graph fuzzer's JSON fixtures) with both tools, one `generate` per module as
Bazel and Tuist run it, and compares the public surface of the generated code: every `public`, `package` or `open`
declaration (a `mock()` signature, `SafeDIOverrides`, each configuration's fields and initializers, a seam's
initializers and guards), keyed by the types that enclose it. Bodies are not compared; each declaration's text is, so a
signature whose labels come in another order differs, and is listed as `labels reordered`.

Each graph runs twice: as drawn, and stamped, as the value harness runs it (`public-api-gate/stamp.py` with
STAMP_MODE=all and DRAWER_CREATION_STEPS=1, then `public-api-gate/stamp-imports.py`), which gives every type an
override field, so no configuration is a bare builder and the overrides' order shows. A graph BASE_TOOL cannot generate
is not compared, and is counted. Prints one line per graph whose surface differs, with the first differing declaration,
and a total per corpus; exits 1 when any graph differs.

This is the API gate of the tree deletion: BASE_TOOL is 2.4.5's `SafeDITool`, and FIXTURE_DIR the public mock corpus's
854 graphs. A head lands only with no graph listed."""
import glob, json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

base_tool, head_tool, fixtures, work_root = sys.argv[1:5]
limit = int(sys.argv[5]) if len(sys.argv) > 5 else None
ACCESS = re.compile(r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public|package|open)\b")
CONTAINER = re.compile(r"^(\s*)(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|open|internal|fileprivate|private|final|nonisolated)\s+)*(extension|struct|enum|class|actor|protocol)\s+([^\s:{<]+)")


def surface(text):
    """The public declarations of `text`, each with the path of types that encloses it."""
    lines = text.split("\n")
    stack = []  # (indent, name)
    declarations = []
    index = 0
    while index < len(lines):
        line = lines[index]
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("#"):
            index += 1
            continue
        indent = len(line) - len(line.lstrip())
        while stack and indent <= stack[-1][0] and stripped.startswith("}"):
            stack.pop()
            break
        container = CONTAINER.match(line)
        if ACCESS.match(line) or container:
            declaration = stripped
            # A signature that spans lines runs to its opening brace or its end.
            while not re.search(r"\{\s*$|\}\s*$", declaration) and "(" in declaration and declaration.count("(") > declaration.count(")") and index + 1 < len(lines):
                index += 1
                declaration += " " + lines[index].strip()
            declaration = re.sub(r"\s*\{.*$", "", declaration)
            declaration = re.sub(r"\s+", " ", declaration)
            path = "/".join(name for _, name in stack)
            if ACCESS.match(line):
                declarations.append(f"{path} :: {declaration}")
            if container and lines[index].rstrip().endswith("{"):
                stack.append((indent, container.group(3)))
        index += 1
    return declarations


SCRIPTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "public-api-gate")


def stamped(graph, work):
    """`graph` with its modules' files stamped as the value harness stamps them: every module's files in one file, each
    after a `// module:` line, stamped, and split back."""
    parts = []
    for module in graph["modules"]:
        for _, text in sorted(module["files"].items()):
            if not text.startswith("// module:"):
                text = f"// module: {module['name']}\n" + text
            parts.append(text.rstrip("\n"))
    os.makedirs(work, exist_ok=True)
    path = os.path.join(work, "graph.swift")
    open(path, "w").write("\n".join(parts) + "\n")
    environment = dict(os.environ, STAMP_MODE="all", DRAWER_CREATION_STEPS="1")
    subprocess.run([sys.executable, "-I", os.path.join(SCRIPTS, "stamp.py"), path], env=environment, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run([sys.executable, "-I", os.path.join(SCRIPTS, "stamp-imports.py"), path], check=True)
    chunks = {}
    for chunk in re.split(r"(?m)^(?=// module: )", open(path).read()):
        match = re.match(r"// module: (\w+)", chunk)
        if match:
            chunks.setdefault(match.group(1), []).append(chunk)
    modules = [dict(module, files={module["name"] + ".swift": "".join(chunks.get(module["name"], []))}) for module in graph["modules"]]
    return dict(graph, modules=modules)


def generate(tool, graph, work):
    outputs = {}
    for module in graph["modules"]:
        name = module["name"]
        source = os.path.join(work, "Sources", name)
        paths = []
        for relative, content in sorted(module["files"].items()):
            path = os.path.join(source, relative)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            open(path, "w").write(content.replace("$FIXTURE_ROOT", work))
            paths.append(path)
        csv = os.path.join(work, name + ".csv")
        open(csv, "w").write(",".join(paths))
        conditions = module["activeCompilationConditions"]
        if "NDEBUG" not in conditions and "DEBUG" not in conditions:
            conditions = ["DEBUG"] + conditions
        output = os.path.join(work, name + ".swift")
        arguments = [tool, "generate", csv, "--combined-output", output, "--active-compilation-conditions", ",".join(conditions)]
        if module["passesModuleName"]:
            arguments += ["--module-name", name, "--module-info-output", os.path.join(work, name + ".safedi")]
        if module["packageName"]:
            arguments += ["--package-name", module["packageName"]]
        if module["dependencies"]:
            dependencies = os.path.join(work, name + "-dependencies.csv")
            open(dependencies, "w").write(",".join(os.path.join(work, x + ".safedi") for x in module["dependencies"]))
            arguments += ["--dependent-module-info-file-path", dependencies]
        result = subprocess.run(arguments, capture_output=True, text=True, timeout=600, env=dict(os.environ, TMPDIR=work))
        outputs[name] = open(output).read() if result.returncode == 0 and os.path.exists(output) else "FAILED " + " ".join(result.stderr.replace(work, "").split())[:200]
    return outputs


def labels(declaration):
    """The argument labels of `declaration`'s parameter list, in order."""
    parameters = declaration[declaration.find("(") + 1:]
    return re.findall(r"(?:^|,)\s*(\w+)(?:\s+\w+)?\s*:", parameters)


def compare(path, isStamped):
    graph = json.load(open(path))
    ident = os.path.basename(path)[:-5]
    corpus = "stamped" if isStamped else "drawn"
    work = os.path.join(work_root, corpus)
    if isStamped:
        graph = stamped(graph, os.path.join(work, "stamp", ident))
    surfaces = []
    for label, tool in (("base", base_tool), ("head", head_tool)):
        outputs = generate(tool, graph, os.path.join(work, label, ident))
        surfaces.append({name: (text if text.startswith("FAILED") else surface(text)) for name, text in outputs.items()})
    base, head = surfaces
    # A graph the base cannot generate is no API of the base's.
    if any(isinstance(declarations, str) for declarations in base.values()):
        return "skipped"
    for name in base:
        if base[name] == head.get(name):
            continue
        if isinstance(head.get(name), str):
            return f"{corpus}\t{ident}\t{name}\tgenerate: base ok; head {str(head.get(name))[:80]}"
        removed = [d for d in base[name] if d not in head[name]]
        added = [d for d in head[name] if d not in base[name]]
        if not removed and not added:
            return f"{corpus}\t{ident}\t{name}\torder of public declarations differs"
        # A declaration whose labels are the same but in another order breaks every call that names them.
        for old in removed:
            for new in added:
                if old.split(" :: ")[0] == new.split(" :: ")[0] and labels(old) != labels(new) and sorted(labels(old)) == sorted(labels(new)):
                    return f"{corpus}\t{ident}\t{name}\tlabels reordered\t- {old}\t+ {new}"
        return f"{corpus}\t{ident}\t{name}\t-{len(removed)} +{len(added)}\t- {removed[0] if removed else ''}\t+ {added[0] if added else ''}"
    return None


files = sorted(glob.glob(os.path.join(fixtures, "*.json")))[:limit]
failed = False
for isStamped in (False, True):
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        rows = list(pool.map(lambda path: compare(path, isStamped), files))
    differing = [row for row in rows if row and row != "skipped"]
    for row in differing:
        print(row)
    corpus = "stamped" if isStamped else "drawn"
    print(f"{corpus}: {len(files)} graphs, {rows.count('skipped')} the base cannot generate, {len(differing)} with a public surface that differs")
    failed = failed or bool(differing)
sys.exit(1 if failed else 0)
