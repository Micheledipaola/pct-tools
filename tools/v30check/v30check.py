#!/usr/bin/env python3
"""v30check.py decode.c : make EmuBuddy log what the card's V30 does not have.
The file is emubuddy/src/x86emu/decode.c of EmuBuddy; it is changed in place.
See README.md. MIT License. (C) 2026 Michele Di Paola"""
import sys
if len(sys.argv) != 2: sys.exit(__doc__)
p = sys.argv[1]; s = open(p).read()
a = "    if(MODE_HALTED) {\n      rs |= X86EMU_RUN_NO_EXEC;"
if 'DIAG' in s: sys.exit(p + ': already changed')
if s.count(a) != 1: sys.exit(p + ': not the decode.c this was written for')
s = s.replace(a, r'''    { /* DIAG: what a V30 does not have (v30check.py) */
      static unsigned seen[4096]; static int nseen;
      unsigned b = emu->x86.saved_cs * 16 + emu->x86.saved_eip, k, i, m = 0;
      unsigned char c[12];
      if(op1 == 0x0f || op1 == 0x63 || op1 == 0xd6 || op1 == 0xf1) m = 2;
      if(op1 == 0xd4 || op1 == 0xd5) m = 3;
      if((op1 == 0xd2 || op1 == 0xd3) && emu->x86.R_CL > 31) m = 4;
      if(op1 == 0xc0 || op1 == 0xc1) m = 5;
      if(op1 == 0x54) m = 6;
      if(emu->x86.default_seg == emu->x86.seg + R_FS_INDEX || emu->x86.default_seg == emu->x86.seg + R_GS_INDEX || (emu->x86.mode & (_MODE_DATA32|_MODE_ADDR32))) m = 1;
      if(m) {
        for(k = 0; k < 12; k++) c[k] = x86emu_read_byte_noperm(emu, b + k);
        if(m == 3 && x86emu_read_byte_noperm(emu, emu->x86.R_CS_BASE + emu->x86.R_EIP) == 10) m = 0;
        if(m == 5 && !(c[1] >= 0xc0 && c[2] > 31)) m = 0;
      }
      if(m && nseen < 4096) {
        for(i = 0; i < nseen; i++) if(seen[i] == (b ^ (c[1] << 24))) break;
        if(i == nseen) {
          seen[nseen++] = b ^ (c[1] << 24);
          printf("DIAG %u %04x:%04x", m, emu->x86.saved_cs, emu->x86.saved_eip);
          for(k = 0; k < 12; k++) printf(" %02x", c[k]);
          printf(" tsc %llu\n", (unsigned long long)emu->x86.R_TSC); fflush(stdout);
        }
      }
    }

''' + a)
open(p, 'w').write(s)
