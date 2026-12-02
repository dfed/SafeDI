import re, sys
# Passes `label: { __mark(...) }` bare, so a probe of a mock whose flat parameter is an @autoclosure compiles.
pat = re.compile(r"(\w+): \{ (__mark\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)) \}")
for line in sys.stdin: print(pat.sub(r"\1: \2", line.rstrip("\n")))
