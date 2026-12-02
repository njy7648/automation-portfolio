import json, sys

path = sys.argv[1]
with open(path, encoding="utf-8") as fh:
    text = fh.read()
try:
    data = json.loads(text)
except json.JSONDecodeError as exc:
    print("JSON ERROR:", exc)
    lines = text.splitlines()
    lo = max(0, exc.lineno - 2)
    for i in range(lo, min(len(lines), exc.lineno + 1)):
        print(f"{i+1}: {lines[i][:200]}")
    sys.exit(1)
print("findings:", len(data.get("findings", [])))
print("summary:", data.get("summary"))
