#!/usr/bin/env python3
"""public-api-gate.py BASE_TOOL HEAD_TOOL FIXTURE_DIR WORK_DIR [LIMIT]

Generates every graph of FIXTURE_DIR (the graph fuzzer's JSON fixtures) with both tools, one `generate` per module as
Bazel and Tuist run it, and compares the public surface of the generated code: every `public`, `package` or `open`
declaration (a `mock()` signature, `SafeDIOverrides`, each configuration's fields and initializers, a seam's
initializers and guards), keyed by the types that enclose it. Bodies are not compared. Prints one line per graph whose
surface differs, with the first differing declaration, and a total; exits 1 when any graph differs.

This is the API gate of the tree deletion: BASE_TOOL is 2.4.5's `SafeDITool`, built here with
`base-tool.sh 2.4.5`, and FIXTURE_DIR the public mock corpus's 854 graphs. A head lands only with no graph listed."""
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
        outputs[name] = open(output).read() if result.returncode == 0 and os.path.exists(output) else "FAILED " + " ".join(result.stderr.split())[:200]
    return outputs


def compare(path):
    graph = json.load(open(path))
    ident = os.path.basename(path)[:-5]
    surfaces = []
    for label, tool in (("base", base_tool), ("head", head_tool)):
        outputs = generate(tool, graph, os.path.join(work_root, label, ident))
        surfaces.append({name: (text if text.startswith("FAILED") else surface(text)) for name, text in outputs.items()})
    base, head = surfaces
    for name in base:
        if base[name] == head.get(name):
            continue
        if isinstance(base[name], str) or isinstance(head.get(name), str):
            return f"{ident}\t{name}\tgenerate: base {str(base[name])[:80] if isinstance(base[name], str) else 'ok'}; head {str(head.get(name))[:80] if isinstance(head.get(name), str) else 'ok'}"
        removed = [d for d in base[name] if d not in head[name]]
        added = [d for d in head[name] if d not in base[name]]
        if not removed and not added:
            return f"{ident}\t{name}\torder of public declarations differs"
        return f"{ident}\t{name}\t-{len(removed)} +{len(added)}\t- {removed[0] if removed else ''}\t+ {added[0] if added else ''}"
    return None


files = sorted(glob.glob(os.path.join(fixtures, "*.json")))[:limit]
with ThreadPoolExecutor(os.cpu_count()) as pool:
    differing = [row for row in pool.map(compare, files) if row]
for row in differing:
    print(row)
print(f"{len(files)} graphs, {len(differing)} with a public surface that differs")
sys.exit(1 if differing else 0)
