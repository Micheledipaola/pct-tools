# prodos_cat.py image.po /PATH OUT : one file's data fork, sparse blocks as zeros
import sys
d = open(sys.argv[1], 'rb').read()
def blk(n): return d[n*512:(n+1)*512] if n else bytes(512)
def find(path):
    key = 2
    for p in path.strip('/').upper().split('/'):
        b = key; first = True; found = None
        while b and not found:
            bb = blk(b)
            for e in range(13):
                if first and e == 0: continue
                o = 4 + e*39; ent = bb[o:o+39]; nl = ent[0] & 15
                if ent[0] >> 4 and ent[1:1+nl].decode() == p: found = ent; break
            first = False; b = bb[2] | bb[3] << 8
        if not found: raise SystemExit('not found: ' + p)
        key = found[17] | found[18] << 8
    return found
e = find(sys.argv[2]); st = e[0] >> 4; k = e[17] | e[18] << 8
eof = int.from_bytes(e[21:24], 'little')
if st == 5:
    x = blk(k); st = x[0]; k = x[1] | x[2] << 8; eof = int.from_bytes(x[5:8], 'little')
def ib(n): b = blk(n); return [b[i] | b[256+i] << 8 for i in range(256)]
if st == 1: blocks = [k]
elif st == 2: blocks = ib(k)
else: blocks = [x for m in ib(k) for x in (ib(m) if m else [0]*256)]
out = b''.join(blk(b) for b in blocks)[:eof]
out += bytes(eof - len(out))
open(sys.argv[3], 'wb').write(out)
print(sys.argv[2], eof)
