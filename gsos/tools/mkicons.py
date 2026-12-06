# mkicons.py OUT : the Finder icon file (type $CA) for GS Transporter.
# Layout (Finder icon file): a 26-byte header, then records:
#   length (2), application path (Pascal, 64 bytes; '' = none),
#   file name to match (Pascal, 16 bytes; * matches anything),
#   file type (2), aux type (2), big icon, small icon; a length of 0 ends.
# An icon: type (2; $8000 = colour), image size (2), height (2),
#   width (2), the image, then the mask (same size). 4 bits a pixel, two
#   640-mode dots (see icons.COLOURS); mask $F where the icon is.
import struct, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import icons

def icon(rows):
    h = len(rows); w = len(rows[0]); bpr = (w + 1) // 2
    img = bytearray(); msk = bytearray()
    for r in rows:
        r = r.ljust(bpr * 2)
        for x in range(0, bpr * 2, 2):
            pi = pm = 0
            for c in r[x:x+2]:
                pi = pi << 4 | (0xF if c == ' ' else icons.COLOURS[c])
                pm = pm << 4 | (0x0 if c == ' ' else 0xF)
            img.append(pi); msk.append(pm)
    return struct.pack('<4H', 0x8000, len(img), h, w) + bytes(img) + bytes(msk)

def pstr(s, n):
    b = s.encode('ascii')
    return (bytes([len(b)]) + b).ljust(n, b'\0')

def record(app, name, ftype, aux, big, small):
    body = pstr(app, 64) + pstr(name, 16) + struct.pack('<HH', ftype, aux) \
        + icon(big) + icon(small)
    return struct.pack('<H', len(body) + 2) + body

if __name__ == '__main__':
    recs = [
        # the programs, by name
        record('', 'GS.TRANSPORTER', 0xB3, 0, icons.APP, icons.SMALL['APP']),
        record('', 'GST.TOOLS', 0xB3, 0, icons.TOOLS, icons.SMALL['TOOLS']),
        # launchers: text files named *.PC
        record('', '*.PC', 0x04, 0, icons.LAUNCH, icons.SMALL['LAUNCH']),
        # PC hard disk images (AE's type $6F, MSDOSVOL)
        record('', '*', 0x6F, 0, icons.DISK, icons.SMALL['DISK']),
        # floppy images: *.720 a 3.5" disk (B:), *.360 a 5.25" disk (A:),
        # as ProDOS type $06 (binary) or $00 (untyped)
        record('', '*.720', 0x06, 0, icons.F35, icons.SMALL['F35']),
        record('', '*.720', 0x00, 0, icons.F35, icons.SMALL['F35']),
        record('', '*.360', 0x06, 0, icons.F525, icons.SMALL['F525']),
        record('', '*.360', 0x00, 0, icons.F525, icons.SMALL['F525']),
    ]
    head = struct.pack('<IHI', 0, 1, 0) + bytes(16)
    open(sys.argv[1], 'wb').write(head + b''.join(recs) + b'\0\0')
