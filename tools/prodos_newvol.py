# prodos_newvol.py OUT.po NAME [blocks] : an empty ProDOS volume (default 65535 blocks)
import sys, struct
out, name = sys.argv[1], sys.argv[2].upper()
n = int(sys.argv[3]) if len(sys.argv) > 3 else 65535
img = bytearray(n * 512)
for b in range(2, 6):                       # the volume directory: blocks 2-5
    struct.pack_into('<HH', img, b*512, b-1 if b > 2 else 0, b+1 if b < 5 else 0)
nbm = (n + 4095) // 4096                    # the free-block bitmap from block 6
h = 2*512 + 4
img[h] = 0xF0 | len(name); img[h+1:h+1+len(name)] = name.encode()
img[h+0x1E] = 0xC3                          # access
img[h+0x1F] = 0x27; img[h+0x20] = 0x0D      # entry length, entries a block
struct.pack_into('<HHH', img, h+0x21, 0, 6, n)
for b in range(n):
    if b >= 6 + nbm: img[6*512 + b//8] |= 0x80 >> (b % 8)
open(out, 'wb').write(img)
print(out, name, n, 'blocks')
