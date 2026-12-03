# usage: prodos_grow.py in.po out.po blocks VOLNAME
# copies a ProDOS volume into a bigger image: new total, new bitmap after
# the old blocks, new volume name
import sys
src=open(sys.argv[1],'rb').read(); nb=int(sys.argv[3]); vol=sys.argv[4].upper().encode()
img=bytearray(nb*512); img[:len(src)]=src
h=2*512+4
old_total=img[h+0x25]|img[h+0x26]<<8; old_bm=img[h+0x23]|img[h+0x24]<<8
used=set(b for b in range(old_total) if not (src[old_bm*512+b//8]&(0x80>>(b%8))))
bmblocks=(nb+4095)//4096
newbm=old_total
for b in range(newbm,newbm+bmblocks): used.add(b)
used.discard(old_bm)   # the old bitmap block is free now
for b in range(newbm*512,(newbm+bmblocks)*512): img[b]=0
for b in range(nb):
    if b not in used: img[newbm*512+b//8]|=0x80>>(b%8)
img[old_bm*512:old_bm*512+512]=bytes(512)
img[h+0x23]=newbm&255; img[h+0x24]=newbm>>8
img[h+0x25]=nb&255; img[h+0x26]=nb>>8
img[h]=(img[h]&0xF0)|len(vol); img[h+1:h+16]=vol.ljust(15,b'\0')
open(sys.argv[2],'wb').write(img)
print('ok', nb, 'blocks, bitmap at', newbm, 'free', nb-len(used))
