"""Decode EXT_meshopt_compression in a GLB and write a plain GLB Godot can import.

usage: python -I unmeshopt.py in.glb out.glb [--dequant]
Pure Python, no dependencies. Implements meshoptimizer vertex codec v0,
index codec (triangles v0/v1), index sequence codec and the three filters.
With --dequant, KHR_mesh_quantization accessors (POSITION/NORMAL/TANGENT/TEXCOORD)
are converted to float32 so no extension is required at all.
"""
import sys, struct, json, math

# ---------------------------------------------------------------- vertex codec
def _decode_bytes_group(data, pos, out, bitslog2):
    if bitslog2 == 0:
        out.extend(b"\0" * 16)
        return pos
    if bitslog2 == 3:
        out.extend(data[pos:pos + 16])
        return pos + 16
    if bitslog2 == 1:
        var = pos + 4
        for k in range(4):
            byte = data[pos + k]
            for sh in (6, 4, 2, 0):
                enc = (byte >> sh) & 3
                if enc == 3:
                    out.append(data[var]); var += 1
                else:
                    out.append(enc)
        return var
    # bitslog2 == 2
    var = pos + 8
    for k in range(8):
        byte = data[pos + k]
        for sh in (4, 0):
            enc = (byte >> sh) & 15
            if enc == 15:
                out.append(data[var]); var += 1
            else:
                out.append(enc)
    return var


def _decode_bytes(data, pos, size):
    out = bytearray()
    ngroups = size // 16
    header_size = (ngroups + 3) // 4
    header = pos
    pos += header_size
    for g in range(ngroups):
        bitslog2 = (data[header + g // 4] >> ((g % 4) * 2)) & 3
        pos = _decode_bytes_group(data, pos, out, bitslog2)
    return out, pos


def decode_vertex_buffer(data, count, vsize):
    if (data[0] & 0xF0) != 0xA0:
        raise ValueError("bad vertex header %#x" % data[0])
    if (data[0] & 0x0F) != 0:
        raise ValueError("unsupported vertex codec version %d" % (data[0] & 15))
    end = len(data)
    last = bytearray(data[end - vsize:end])
    block_max = (8192 // vsize) & ~15
    if block_max > 256:
        block_max = 256
    out = bytearray(count * vsize)
    pos = 1
    off = 0
    while off < count:
        n = min(block_max, count - off)
        aligned = (n + 15) & ~15
        for k in range(vsize):
            buf, pos = _decode_bytes(data, pos, aligned)
            p = last[k]
            base = off * vsize + k
            for i in range(n):
                b = buf[i]
                v = ((b >> 1) ^ (-(b & 1) & 0xFF)) & 0xFF
                p = (v + p) & 0xFF
                out[base + i * vsize] = p
            last[k] = p
        off += n
    tail = max(vsize, 32)
    if end - pos != tail:
        raise ValueError("vertex stream size mismatch: %d left, expected %d" % (end - pos, tail))
    return out


# ----------------------------------------------------------------- index codec
def _vbyte(data, pos):
    lead = data[pos]; pos += 1
    if lead < 128:
        return lead, pos
    result = lead & 127
    shift = 7
    for _ in range(4):
        group = data[pos]; pos += 1
        result |= (group & 127) << shift
        shift += 7
        if group < 128:
            break
    return result, pos


def _decode_index(data, pos, last):
    v, pos = _vbyte(data, pos)
    d = (v >> 1) ^ -(v & 1)
    return (last + d) & 0xFFFFFFFF, pos


def decode_index_buffer(data, count, isize):
    if (data[0] & 0xF0) != 0xE0:
        raise ValueError("bad index header %#x" % data[0])
    version = data[0] & 0x0F
    if version > 1:
        raise ValueError("unsupported index codec version")
    M = 0xFFFFFFFF
    edge = [[M, M] for _ in range(16)]
    vert = [M] * 16
    eo = 0
    vo = 0
    nxt = 0
    last = 0
    fecmax = 13 if version >= 1 else 15
    code = 1
    pos = 1 + count // 3
    safe_end = len(data) - 16
    aux = safe_end
    res = []
    for _ in range(0, count, 3):
        if pos > safe_end:
            raise ValueError("index stream overrun")
        codetri = data[code]; code += 1
        if codetri < 0xF0:
            fe = codetri >> 4
            a, b = edge[(eo - 1 - fe) & 15]
            fec = codetri & 15
            if fec < fecmax:
                if fec == 0:
                    c = nxt; nxt += 1
                    vert[vo] = c; vo = (vo + 1) & 15
                else:
                    c = vert[(vo - 1 - fec) & 15]
            else:
                if fec != 15:
                    last = c = (last + (fec - (fec ^ 3))) & M
                else:
                    last, pos = _decode_index(data, pos, last)
                    c = last
                vert[vo] = c; vo = (vo + 1) & 15
            res.append(a); res.append(b); res.append(c)
            edge[eo] = [c, b]; eo = (eo + 1) & 15
            edge[eo] = [a, c]; eo = (eo + 1) & 15
        else:
            if codetri < 0xFE:
                codeaux = data[aux + (codetri & 15)]
                feb = codeaux >> 4
                fec = codeaux & 15
                a = nxt; nxt += 1
                if feb == 0:
                    b = nxt; nxt += 1
                else:
                    b = vert[(vo - feb) & 15]
                if fec == 0:
                    c = nxt; nxt += 1
                else:
                    c = vert[(vo - fec) & 15]
                vert[vo] = a; vo = (vo + 1) & 15
                vert[vo] = b; vo = (vo + (1 if feb == 0 else 0)) & 15
                vert[vo] = c; vo = (vo + (1 if fec == 0 else 0)) & 15
            else:
                codeaux = data[pos]; pos += 1
                fea = 0 if codetri == 0xFE else 15
                feb = codeaux >> 4
                fec = codeaux & 15
                if codeaux == 0:
                    nxt = 0
                if fea == 0:
                    a = nxt; nxt += 1
                else:
                    a = 0
                if feb == 0:
                    b = nxt; nxt += 1
                else:
                    b = vert[(vo - feb) & 15]
                if fec == 0:
                    c = nxt; nxt += 1
                else:
                    c = vert[(vo - fec) & 15]
                if fea == 15:
                    last, pos = _decode_index(data, pos, last); a = last
                if feb == 15:
                    last, pos = _decode_index(data, pos, last); b = last
                if fec == 15:
                    last, pos = _decode_index(data, pos, last); c = last
                vert[vo] = a; vo = (vo + 1) & 15
                vert[vo] = b; vo = (vo + (1 if feb in (0, 15) else 0)) & 15
                vert[vo] = c; vo = (vo + (1 if fec in (0, 15) else 0)) & 15
            res.append(a); res.append(b); res.append(c)
            edge[eo] = [b, a]; eo = (eo + 1) & 15
            edge[eo] = [c, b]; eo = (eo + 1) & 15
            edge[eo] = [a, c]; eo = (eo + 1) & 15
    if pos != safe_end:
        raise ValueError("index stream size mismatch (%d vs %d)" % (pos, safe_end))
    return struct.pack("<%d%s" % (count, "H" if isize == 2 else "I"), *res)


def decode_index_sequence(data, count, isize):
    if (data[0] & 0xF0) != 0xD0:
        raise ValueError("bad index sequence header")
    pos = 1
    last = [0, 0]
    res = []
    for _ in range(count):
        v, pos = _vbyte(data, pos)
        cur = v & 1
        v >>= 1
        d = (v >> 1) ^ -(v & 1)
        idx = (last[cur] + d) & 0xFFFFFFFF
        last[cur] = idx
        res.append(idx)
    if pos != len(data) - 4:
        raise ValueError("index sequence size mismatch")
    return struct.pack("<%d%s" % (count, "H" if isize == 2 else "I"), *res)


# --------------------------------------------------------------------- filters
def _rnd(x):
    return int(x + (0.5 if x >= 0 else -0.5))


def filter_oct(buf, count, stride):
    if stride == 4:
        fmt, mx = "<%db" % (count * 4), 127.0
    else:
        fmt, mx = "<%dh" % (count * 4), 32767.0
    d = list(struct.unpack(fmt, bytes(buf)))
    for i in range(count):
        x = float(d[i * 4]); y = float(d[i * 4 + 1])
        z = float(d[i * 4 + 2]) - abs(x) - abs(y)
        t = 0.0 if z >= 0 else z
        x += t if x >= 0 else -t
        y += t if y >= 0 else -t
        l = math.sqrt(x * x + y * y + z * z)
        s = mx / l if l > 0 else 0.0
        d[i * 4] = _rnd(x * s); d[i * 4 + 1] = _rnd(y * s); d[i * 4 + 2] = _rnd(z * s)
    return bytearray(struct.pack(fmt, *d))


def filter_quat(buf, count, stride):
    fmt = "<%dh" % (count * 4)
    d = list(struct.unpack(fmt, bytes(buf)))
    scale = 1.0 / math.sqrt(2.0)
    for i in range(count):
        raw = d[i * 4 + 3]
        sf = raw | 3
        ss = scale / float(sf)
        x = d[i * 4] * ss; y = d[i * 4 + 1] * ss; z = d[i * 4 + 2] * ss
        ww = 1.0 - x * x - y * y - z * z
        w = math.sqrt(ww) if ww >= 0 else 0.0
        qc = raw & 3
        d[i * 4 + ((qc + 1) & 3)] = _rnd(x * 32767.0)
        d[i * 4 + ((qc + 2) & 3)] = _rnd(y * 32767.0)
        d[i * 4 + ((qc + 3) & 3)] = _rnd(z * 32767.0)
        d[i * 4 + ((qc + 0) & 3)] = _rnd(w * 32767.0)
    return bytearray(struct.pack(fmt, *d))


def filter_exp(buf, count, stride):
    n = count * stride // 4
    d = struct.unpack("<%dI" % n, bytes(buf))
    out = []
    for v in d:
        e = v >> 24
        if e >= 128:
            e -= 256
        m = v & 0xFFFFFF
        if m >= 0x800000:
            m -= 0x1000000
        out.append(math.ldexp(float(m), e))
    return bytearray(struct.pack("<%df" % n, *out))


# ------------------------------------------------------------------------ glb
def read_glb(path):
    d = open(path, "rb").read()
    magic, ver, length = struct.unpack("<4sII", d[:12])
    assert magic == b"glTF", "not a GLB"
    pos = 12
    js = None
    bin_chunk = b""
    while pos < length:
        clen, ctype = struct.unpack("<I4s", d[pos:pos + 8])
        chunk = d[pos + 8:pos + 8 + clen]
        if ctype == b"JSON":
            js = json.loads(chunk.decode("utf-8"))
        elif ctype == b"BIN\0":
            bin_chunk = chunk
        pos += 8 + clen
    return js, bin_chunk


def write_glb(path, js, binary):
    jb = json.dumps(js, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    jb += b" " * ((4 - len(jb) % 4) % 4)
    binary = bytes(binary) + b"\0" * ((4 - len(binary) % 4) % 4)
    total = 12 + 8 + len(jb) + 8 + len(binary)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(jb), b"JSON")); f.write(jb)
        f.write(struct.pack("<I4s", len(binary), b"BIN\0")); f.write(binary)


CT = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
NORM = {5120: 127.0, 5121: 255.0, 5122: 32767.0, 5123: 65535.0}


def main():
    src, dst = sys.argv[1], sys.argv[2]
    dequant = "--dequant" in sys.argv
    js, binc = read_glb(src)
    views = js.get("bufferViews", [])
    datas = []
    for bv in views:
        ext = (bv.get("extensions") or {}).get("EXT_meshopt_compression")
        if ext:
            assert ext.get("buffer", 0) == 0, "only GLB-embedded compressed data supported"
            o = ext.get("byteOffset", 0)
            raw = binc[o:o + ext["byteLength"]]
            stride, count = ext["byteStride"], ext["count"]
            mode = ext.get("mode", "ATTRIBUTES")
            if mode == "ATTRIBUTES":
                dec = decode_vertex_buffer(raw, count, stride)
            elif mode == "TRIANGLES":
                dec = bytearray(decode_index_buffer(raw, count, stride))
            elif mode == "INDICES":
                dec = bytearray(decode_index_sequence(raw, count, stride))
            else:
                raise ValueError("mode " + mode)
            flt = ext.get("filter", "NONE")
            if flt == "OCTAHEDRAL":
                dec = filter_oct(dec, count, stride)
            elif flt == "QUATERNION":
                dec = filter_quat(dec, count, stride)
            elif flt == "EXPONENTIAL":
                dec = filter_exp(dec, count, stride)
            elif flt != "NONE":
                raise ValueError("filter " + flt)
            assert len(dec) == count * stride
            del bv["extensions"]["EXT_meshopt_compression"]
            if not bv["extensions"]:
                del bv["extensions"]
            datas.append(bytes(dec))
        else:
            assert bv.get("buffer", 0) == 0
            o = bv.get("byteOffset", 0)
            datas.append(binc[o:o + bv["byteLength"]])

    if dequant:
        targets = {}
        for m in js.get("meshes", []):
            for p in m["primitives"]:
                for sem, ai in p["attributes"].items():
                    if sem in ("POSITION", "NORMAL", "TANGENT") or sem.startswith("TEXCOORD"):
                        targets[ai] = sem
                for tg in p.get("targets", []):
                    for sem, ai in tg.items():
                        targets[ai] = sem
        for ai, sem in targets.items():
            acc = js["accessors"][ai]
            ct = acc["componentType"]
            if ct == 5126:
                continue
            bv = views[acc["bufferView"]]
            ch, sz = CT[ct]
            n = NC[acc["type"]]
            stride = bv.get("byteStride", n * sz)
            base = acc.get("byteOffset", 0)
            src_data = datas[acc["bufferView"]]
            vals = []
            for i in range(acc["count"]):
                vals.extend(struct.unpack_from("<%d%s" % (n, ch), src_data, base + i * stride))
            if acc.get("normalized"):
                k = NORM[ct]
                vals = [max(v / k, -1.0) for v in vals]
            else:
                vals = [float(v) for v in vals]
            if sem == "NORMAL":
                for i in range(0, len(vals), 3):
                    l = math.sqrt(vals[i] ** 2 + vals[i + 1] ** 2 + vals[i + 2] ** 2) or 1.0
                    vals[i] /= l; vals[i + 1] /= l; vals[i + 2] /= l
            views.append({"buffer": 0, "byteLength": len(vals) * 4, "target": 34962})
            datas.append(struct.pack("<%df" % len(vals), *vals))
            acc["bufferView"] = len(views) - 1
            acc["byteOffset"] = 0
            acc["componentType"] = 5126
            acc.pop("normalized", None)
            if "min" in acc or sem == "POSITION":
                cols = [vals[c::n] for c in range(n)]
                acc["min"] = [min(c) for c in cols]
                acc["max"] = [max(c) for c in cols]

    out = bytearray()
    for bv, dat in zip(views, datas):
        out += b"\0" * ((4 - len(out) % 4) % 4)
        bv["buffer"] = 0
        bv["byteOffset"] = len(out)
        bv["byteLength"] = len(dat)
        out += dat
    js["buffers"] = [{"byteLength": len(out)}]
    drop = {"EXT_meshopt_compression"}
    if dequant:
        drop.add("KHR_mesh_quantization")
    for key in ("extensionsUsed", "extensionsRequired"):
        if key in js:
            js[key] = [e for e in js[key] if e not in drop]
            if not js[key]:
                del js[key]
    write_glb(dst, js, out)
    print("ok", dst, "views", len(views), "bin", len(out), "ext", js.get("extensionsRequired"))


if __name__ == "__main__":
    main()
