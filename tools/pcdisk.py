#!/usr/bin/env python3
"""pcdisk.py - PC Transporter hard disk images (MSDOSVOL), as GS Transporter
Tools makes them; the reference for its New Disk Image and Enlarge Disk.

  pcdisk.py new OUT CYL            an empty disk: MBR, FAT, no system
  pcdisk.py enlarge OLD OUT CYL    OLD's partition on a bigger disk
  pcdisk.py split OUT              OUT -> OUT.1 (first 32767 blocks) + OUT.2

Geometry: 4 heads, 17 sectors, one partition from sector 17 (as AEPC
makes them); CYL cylinders, at most 963 (65484 sectors: about 32 MB, the
PC's 16-bit sector number). Bigger than 16 MB, a disk is two ProDOS files,
the second one going on after the first one's last sector (GS Transporter:
DISK path + path.2).

Enlarge keeps the cluster size, so every cluster keeps its number: the
directories and the FAT chains stay as they are. The FAT gets longer
(FAT12 becomes FAT16 when there are 4085 clusters or more), the root
directory is copied, and every used cluster is copied to its new place.
The old disk is only read.
"""
import struct, sys

H, S, START = 4, 17, 17
MAXCYL = 963
PART1 = 32767                    # blocks in the first ProDOS file (16 MB - 512)


def chs(lba):
    c = lba // (H * S); h = (lba // S) % H; s = lba % S + 1
    return bytes([h, s | ((c >> 2) & 0xC0), c & 0xFF])


def layout(total, spc, res, nfat, rootsec):
    """sectors per FAT and FAT bits for a partition of total sectors"""
    spf = 1
    while True:
        clusters = (total - res - nfat * spf - rootsec) // spc
        bits = 16 if clusters >= 4085 else 12
        need = ((clusters + 2) * bits + 7) // 8
        nspf = (need + 511) // 512
        if nspf <= spf:
            return spf, bits, clusters
        spf = nspf


def fat_get(fat, n, bits):
    if bits == 16:
        return struct.unpack_from('<H', fat, n * 2)[0]
    v = struct.unpack_from('<H', fat, n * 3 // 2)[0]
    return v >> 4 if n & 1 else v & 0xFFF


def fat_put(fat, n, bits, v):
    if bits == 16:
        struct.pack_into('<H', fat, n * 2, v)
        return
    o = n * 3 // 2
    w = struct.unpack_from('<H', fat, o)[0]
    w = (w & 0x000F) | (v << 4) if n & 1 else (w & 0xF000) | v
    struct.pack_into('<H', fat, o, w & 0xFFFF)


def mbr(old_mbr, total_sectors, ptype):
    m = bytearray(old_mbr or bytes(512))
    n = total_sectors - START
    m[446:462] = bytes([0x80]) + chs(START) + bytes([ptype]) + chs(total_sectors - 1) \
        + struct.pack('<II', START, n)
    m[462:510] = bytes(48)
    m[510:512] = b'\x55\xaa'
    return m


BOOT = (b'\xEB\x3C\x90GST 0.1 '          # jump, OEM name; the BPB follows
        )


def bootsec(spc, res, nfat, rootn, total, spf, media, bits):
    """a boot sector for an empty disk: it only says the disk has no system"""
    b = bytearray(512)
    b[0:11] = BOOT
    struct.pack_into('<HBHBHHBHHHI', b, 11, 512, spc, res, nfat, rootn,
                     total if total < 65536 else 0, media, spf, S, H, START)
    struct.pack_into('<I', b, 32, total if total >= 65536 else 0)
    b[36] = 0x80; b[38] = 0x29                      # drive, extended BPB
    struct.pack_into('<I', b, 39, 0x47535421)        # serial
    b[43:54] = b'NO NAME    '
    b[54:62] = b'FAT16   ' if bits == 16 else b'FAT12   '
    msg = b'This disk has no system: SYS C: from a DOS floppy. Press a key.\r\n\0'
    code = bytes([0xFA, 0x31, 0xC0, 0x8E, 0xD8, 0x8E, 0xD0, 0xBC, 0x00, 0x7C, 0xFB,
                  0xBE, 0x00, 0x00,                # mov si, msg (patched)
                  0xAC, 0x08, 0xC0, 0x74, 0x09,    # lodsb; or al,al; jz done
                  0xB4, 0x0E, 0xBB, 0x07, 0x00,    # mov ah,0E; mov bx,7
                  0xCD, 0x10, 0xEB, 0xF2,          # int 10; jmp lodsb
                  0x31, 0xC0, 0xCD, 0x16,          # xor ax,ax; int 16 (a key)
                  0xCD, 0x19])                     # int 19 (boot again)
    b[62:62 + len(code)] = code
    mo = 62 + len(code)
    struct.pack_into('<H', b, 62 + 12, 0x7C00 + mo)
    b[mo:mo + len(msg)] = msg
    b[510:512] = b'\x55\xaa'
    return b


def new(out, cyl):
    total = cyl * H * S
    n = total - START
    spc = 4 if n > 32768 else 2 if n > 16384 else 1
    res, nfat, rootn, media = 1, 2, 512, 0xF8
    spf, bits, _ = layout(n, spc, res, nfat, rootn * 32 // 512)
    d = bytearray(total * 512)
    d[0:512] = mbr(None, total, 0x04 if bits == 16 else 0x01)
    p = START * 512
    d[p:p + 512] = bootsec(spc, res, nfat, rootn, n, spf, media, bits)
    for f in range(nfat):
        o = p + (res + f * spf) * 512
        fat = bytearray(spf * 512)
        fat_put(fat, 0, bits, media | (0xFF00 if bits == 16 else 0xF00))
        fat_put(fat, 1, bits, 0xFFFF if bits == 16 else 0xFFF)
        d[o:o + len(fat)] = fat
    open(out, 'wb').write(d)


def enlarge(old, out, cyl):
    d = open(old, 'rb').read()
    pe = d[446:462]
    start = struct.unpack_from('<I', pe, 8)[0]
    bs = d[start * 512:start * 512 + 512]
    spc = bs[13]; res = struct.unpack_from('<H', bs, 14)[0]; nfat = bs[16]
    rootn = struct.unpack_from('<H', bs, 17)[0]; media = bs[21]
    spf = struct.unpack_from('<H', bs, 22)[0]
    tot = struct.unpack_from('<H', bs, 19)[0] or struct.unpack_from('<I', bs, 32)[0]
    rootsec = rootn * 32 // 512
    oclus = (tot - res - nfat * spf - rootsec) // spc
    obits = 16 if oclus >= 4085 else 12
    total = cyl * H * S
    n = total - start
    nspf, nbits, nclus = layout(n, spc, res, nfat, rootsec)
    if nclus < oclus:
        raise SystemExit('the new disk is not bigger')
    ofat = d[(start + res) * 512:(start + res + spf) * 512]
    fat = bytearray(nspf * 512)
    fat_put(fat, 0, nbits, media | (0xFF00 if nbits == 16 else 0xF00))
    fat_put(fat, 1, nbits, 0xFFFF if nbits == 16 else 0xFFF)
    used = []
    for c in range(2, oclus + 2):
        v = fat_get(ofat, c, obits)
        if v == 0:
            continue
        if obits == 12 and nbits == 16:
            if v >= 0xFF8: v = 0xFFFF
            elif v == 0xFF7: v = 0xFFF7
        fat_put(fat, c, nbits, v)
        if v != (0xFFF7 if nbits == 16 else 0xFF7):
            used.append(c)
    o = bytearray(total * 512)
    o[0:512] = mbr(d[0:512], total, 0x04 if nbits == 16 else 0x01)
    b = bytearray(bs)
    if n < 65536:
        struct.pack_into('<H', b, 19, n); struct.pack_into('<I', b, 32, 0)
    else:
        struct.pack_into('<H', b, 19, 0); struct.pack_into('<I', b, 32, n)
    struct.pack_into('<H', b, 22, nspf)
    if b[38] == 0x29:
        b[54:62] = b'FAT16   ' if nbits == 16 else b'FAT12   '
    p = start
    o[p * 512:p * 512 + 512] = b
    for f in range(nfat):
        q = (p + res + f * nspf) * 512
        o[q:q + len(fat)] = fat
    oroot = (start + res + nfat * spf) * 512
    nroot = (p + res + nfat * nspf) * 512
    o[nroot:nroot + rootsec * 512] = d[oroot:oroot + rootsec * 512]
    odata = start + res + nfat * spf + rootsec
    ndata = p + res + nfat * nspf + rootsec
    for c in used:
        a = (odata + (c - 2) * spc) * 512
        z = (ndata + (c - 2) * spc) * 512
        o[z:z + spc * 512] = d[a:a + spc * 512]
    open(out, 'wb').write(o)
    print('%d clusters of %d sectors, FAT%d -> FAT%d, %d used, %d -> %d sectors'
          % (oclus, spc, obits, nbits, len(used), tot, n))


def split(out):
    d = open(out, 'rb').read()
    open(out + '.1', 'wb').write(d[:PART1 * 512])
    if len(d) > PART1 * 512:
        open(out + '.2', 'wb').write(d[PART1 * 512:])


if __name__ == '__main__':
    a = sys.argv
    if a[1] == 'new': new(a[2], int(a[3]))
    elif a[1] == 'enlarge': enlarge(a[2], a[3], int(a[4]))
    elif a[1] == 'split': split(a[2])
