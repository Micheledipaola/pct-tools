# sortidx.py FILE : sorts a IIgs resource fork's index by type, then ID
# (the Resource Manager does not find resources in an unsorted index).
import struct, sys
d = bytearray(open(sys.argv[1], 'rb').read())
m = struct.unpack_from('<I', d, 4)[0]
toidx = struct.unpack_from('<H', d, m + 14)[0]
used = struct.unpack_from('<I', d, m + 24)[0]
p = m + toidx
ents = [bytes(d[p + i*20:p + i*20 + 20]) for i in range(used)]
ents.sort(key=lambda e: struct.unpack_from('<HI', e))
d[p:p + used*20] = b''.join(ents)
open(sys.argv[1], 'wb').write(d)
