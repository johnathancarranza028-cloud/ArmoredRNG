"""Export every script in a Roblox place file (.rbxl, binary) into a folder tree.

Usage:  py -3.14 -I tools/export_scripts.py <place.rbxl> <out_dir>

Needs Python 3.14+ (stdlib zstd). Nothing is installed. Scripts become
<Service>/<Folder>/.../<Name>.server.lua | .client.lua | .lua. A script that
has script children keeps its file, and its children go in a folder of the
same name. Backups (ServerStorage.ScriptBackup, ServerStorage.RemodelBackup)
are left out. The output folder is replaced.
"""
import os, shutil, struct, sys
from compression import zstd

SKIP = {("ServerStorage", "ScriptBackup"), ("ServerStorage", "RemodelBackup")}
SCRIPT_CLASSES = {"Script", "LocalScript", "ModuleScript"}


def lz4_block(src, size):
    out = bytearray(); i = 0
    while i < len(src):
        tok = src[i]; i += 1
        lit = tok >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1; lit += b
                if b != 255: break
        out += src[i:i + lit]; i += lit
        if i >= len(src): break
        off = src[i] | (src[i + 1] << 8); i += 2
        ml = tok & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1; ml += b
                if b != 255: break
        ml += 4
        start = len(out) - off
        for k in range(ml): out.append(out[start + k])
    return bytes(out)


def chunks(d):
    assert d[:8] == b"<roblox!", "not a binary place file"
    pos = 32
    while pos < len(d):
        name = d[pos:pos + 4]; cl, ul = struct.unpack("<II", d[pos + 4:pos + 12]); pos += 16
        if cl == 0:
            data = d[pos:pos + ul]; pos += ul
        else:
            raw = d[pos:pos + cl]; pos += cl
            data = zstd.decompress(raw) if raw[:4] == b"\x28\xb5\x2f\xfd" else lz4_block(raw, ul)
        yield name, data
        if name == b"END\x00": break


def deinterleave(b, n):
    return [int.from_bytes(bytes(b[j * n + i] for j in range(4)), "big") for i in range(n)]


def zz(x): return (x >> 1) ^ -(x & 1)


def refs(b, n):
    out, acc = [], 0
    for v in deinterleave(b, n):
        acc += zz(v); out.append(acc)
    return out


def rd_str(d, p):
    n = struct.unpack("<I", d[p:p + 4])[0]; return d[p + 4:p + 4 + n], p + 4 + n


def parse(path):
    d = open(path, "rb").read()
    cls_of, ids_of = {}, {}
    name, source, runctx, parent, klass = {}, {}, {}, {}, {}
    for cname, data in chunks(d):
        if cname == b"INST":
            cid = struct.unpack("<i", data[:4])[0]
            cn, p = rd_str(data, 4); p += 1
            n = struct.unpack("<I", data[p:p + 4])[0]; p += 4
            ids = refs(data[p:p + 4 * n], n)
            cls_of[cid] = cn.decode(); ids_of[cid] = ids
            for r in ids: klass[r] = cn.decode()
        elif cname == b"PROP":
            cid = struct.unpack("<i", data[:4])[0]
            pn, p = rd_str(data, 4); pn = pn.decode(); t = data[p]; p += 1
            ids = ids_of.get(cid, [])
            if pn in ("Name", "Source") and t in (0x01, 0x1D):
                tgt = name if pn == "Name" else source
                for r in ids:
                    s, p = rd_str(data, p); tgt[r] = s.decode("utf-8", "replace")
            elif pn == "RunContext" and t == 0x12:
                for r, v in zip(ids, deinterleave(data[p:p + 4 * len(ids)], len(ids))): runctx[r] = v
        elif cname == b"PRNT":
            n = struct.unpack("<I", data[1:5])[0]
            kids = refs(data[5:5 + 4 * n], n); pars = refs(data[5 + 4 * n:5 + 8 * n], n)
            for c, pa in zip(kids, pars): parent[c] = pa
    return name, source, runctx, parent, klass


def main(place, out):
    name, source, runctx, parent, klass = parse(place)
    def chain(r):
        c = []
        while r is not None and r != -1 and r in klass:
            c.append(r); r = parent.get(r, -1)
        return list(reversed(c))
    if os.path.isdir(out): shutil.rmtree(out)
    used, count, nbytes = set(), 0, 0
    for r, k in klass.items():
        if k not in SCRIPT_CLASSES: continue
        ch = chain(r)
        names = [name.get(x, "?") for x in ch]
        if len(names) >= 2 and (names[0], names[1]) in SKIP: continue
        parts = []
        for x in ch[:-1]:
            parts.append(name.get(x, "?"))
        ext = ".lua" if k == "ModuleScript" else (".client.lua" if k == "LocalScript" or runctx.get(r) == 2 else ".server.lua")
        safe = [s.replace("/", "_").replace("\\", "_").replace(":", "_") or "_" for s in parts + [name.get(r, "?")]]
        rel = "/".join(safe) + ext
        base, i = rel, 2
        while rel.lower() in used:
            rel = base[:-len(ext)] + f"~{i}" + ext; i += 1
        used.add(rel.lower())
        fp = os.path.join(out, *rel.split("/"))
        os.makedirs(os.path.dirname(fp), exist_ok=True)
        src = source.get(r, "")
        with open(fp, "w", encoding="utf-8", newline="\n") as f: f.write(src)
        count += 1; nbytes += len(src)
    print(f"exported {count} scripts, {nbytes / 1e6:.1f} MB of source, to {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
