"""Ramps and base jump ledges from the game's decoded jump files, each with the stat the game ticks.
A start point lists its landing zones; the landing zone holds the stunt and its stat.
usage: jump_points.py <folder with the decoded *jumps*.json> <out.json>"""
import glob, json, os, struct, sys
src, outp = sys.argv[1:3]
def fields(r):
    return {((f.get("nameCandidates") or {}).get("name") or f.get("name")): f.get("value") for f in r["fields"] if not f["descriptor"]}
def links(x, out):
    if isinstance(x, dict):
        t = x.get("target") if "target" in x else (x if "block" in x and "record" in x else None)
        if isinstance(t, dict) and "block" in t and "record" in t: out.append((t["block"], t["record"]))
        for v in x.values(): links(v, out)
    elif isinstance(x, list):
        for v in x: links(v, out)
    return out
def centre(s, B):
    if "Children" in s:
        c = [centre(fields(B[b][r]), B) for b, r in dict.fromkeys(links(s["Children"], []))]
        c = [x for x in c if x]
        return [sum(x[i] for x in c) / len(c) for i in range(3)] if c else None
    if "Start" in s:
        a, b = s["Start"]["value"], s["End"]["value"]; return [(a[i] + b[i]) / 2 for i in range(3)]
    if "Center" in s: return s["Center"]["value"][:3]
    v = s.get("Verts", {}).get("elements", {}).get("bytes")
    if v:
        b = bytes.fromhex(v); p = [struct.unpack_from("<2f", b, i) for i in range(0, len(b), 16)]
        return [sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p), s.get("ZPos", {}).get("value", 0)]
KIND = {"0x80A7D95A": "jump", "0xDFF7D03C": "base"}
starts, stunts = [], {}
for p in sorted(glob.glob(os.path.join(src, "*jumps*.json"))):
    d = json.load(open(p, encoding="utf8"))["document"]
    B = {b["index"]: b["records"] for b in d["blocks"] if b.get("records")}
    for rs in B.values():
        for r in rs:
            f = fields(r)
            if not ("Components" in f and "Shape" in f): continue
            nid, seen, todo = f["Id"]["value"], set(), links(f["Components"], [])
            while todo:
                k = todo.pop()
                if k in seen or k[0] not in B or k[1] >= len(B[k[0]]): continue
                seen.add(k); g = fields(B[k[0]][k[1]]); todo += links(g, [])
                if "StuntName" in g and g["ProgressItemId"]["value"] in KIND:
                    stat = int.from_bytes(bytes.fromhex(g["StatId"]["bytes"]), "little")
                    if stat: stunts.setdefault(nid, set()).add((stat, KIND[g["ProgressItemId"]["value"]]))
                if "Landings" in g and "TestSpawnPos" in g:
                    t = f["Shape"]["target"]
                    starts.append((centre(fields(B[t["block"]][t["record"]]), B), [v["value"] for v in g["Landings"]["elements"].get("values", [])]))
best = {}
for pos, lands in starts:
    for n in lands:
        for stat, kind in stunts.get(n, ()): best.setdefault((stat, kind), set()).add(tuple(pos))
every = {s for v in stunts.values() for s in v}
out = [dict(stat=s, kind=k, at=sorted(best[(s, k)])) for s, k in sorted(every) if (s, k) in best]
json.dump(out, open(outp, "w"))
print(len(out), "stunts with a start;", "without:", [(hex(s), k) for s, k in every if (s, k) not in best], "more than one start:", [(hex(o["stat"]), len(o["at"])) for o in out if len(o["at"]) > 1])
