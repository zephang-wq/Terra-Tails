import json, sys
d = json.load(open(sys.argv[1] if len(sys.argv) > 1 else "data/species.json", encoding="utf-8"))
for s in d["species"]:
    print(f"{s['id']}\t{s['name']}\t{'+'.join(s['types'])}\t{s['color']}\t{s['description']}")
print(f"TOTAL {len(d['species'])}", file=sys.stderr)
