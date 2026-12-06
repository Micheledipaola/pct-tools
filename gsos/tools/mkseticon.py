# mkseticon.py OUT : the GS Transporter icon at twice the size, for the
# Settings window (src/setico.s, Merlin hex lines; DrawIcon's record)
import sys
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import icons, mkicons
big = [''.join(ch * 2 for ch in r) for r in icons.APP for _ in (0, 1)]
data = mkicons.icon(big)
with open(sys.argv[1], 'w') as f:
    f.write('* made by mkseticon.py: the app icon, twice the size\n')
    for i in range(0, len(data), 32):
        f.write('%-9shex %s\n' % ('seticon' if i == 0 else '', data[i:i+32].hex().upper()))
