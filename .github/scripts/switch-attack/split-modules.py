import os, sys
# split-modules.py GRAPH DIRECTORY: writes each module of a gen3.py graph to DIRECTORY/<Module>.swift and prints one line
# per module, in dependency order: `NAME PACKAGE`.
text = open(sys.argv[1]).read().split("\n")
directory = sys.argv[2]
current = None; files = {}; order = []
for line in text:
    if line.startswith("// module: "):
        parts = line.split()
        current = parts[2]; order.append((current, parts[4])); files[current] = [line]
    elif current is not None:
        files[current].append(line)
for name, package in order:
    with open(os.path.join(directory, name + ".swift"), "w") as file: file.write("\n".join(files[name]).rstrip("\n") + "\n")
    print(name, package)
