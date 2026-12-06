# usage: prodos_del.py image.po /DIR/NAME   (seedling, sapling or tree files)
import sys
img=bytearray(open(sys.argv[1],'rb').read())
parts=sys.argv[2].strip('/').upper().split('/'); name=parts[-1]; dirs=parts[:-1]
bmp=img[2*512+0x27]|img[2*512+0x28]<<8
def free(b):
    if b: img[bmp*512+b//8]|=0x80>>(b%8)
def entries(key):
    b=key; first=True
    while b:
        for e in range(13):
            if first and e==0: continue
            yield b, b*512+4+e*39
        first=False; b=img[b*512+2]|img[b*512+3]<<8
def w(b,i): return img[b*512+i]|img[b*512+256+i]<<8
key=2
for dname in dirs:
    for b,off in entries(key):
        st=img[off]>>4; nl=img[off]&15
        if st==0xD and img[off+1:off+1+nl].decode()==dname: key=img[off+17]|img[off+18]<<8; break
    else: raise Exception('no dir '+dname)
for b,off in entries(key):
    st=img[off]>>4; nl=img[off]&15
    if st in (1,2,3,5) and img[off+1:off+1+nl].decode()==name:
        k=img[off+17]|img[off+18]<<8
        def freefork(st,k):
            if st==1: free(k)
            elif st==2:
                for i in range(256): free(w(k,i))
                free(k)
            else:
                for j in range(128):
                    ib=w(k,j)
                    if ib:
                        for i in range(256): free(w(ib,i))
                        free(ib)
                free(k)
        if st==5:                       # extended: both forks, then the key block
            for half in (0,256):
                o=k*512+half
                freefork(img[o],img[o+1]|img[o+2]<<8)
            free(k)
        else: freefork(st,k)
        img[off]=0
        hk=key*512+4; fc=img[hk+0x21]|img[hk+0x22]<<8; fc-=1
        img[hk+0x21]=fc&255; img[hk+0x22]=fc>>8
        open(sys.argv[1],'wb').write(img); print('deleted',sys.argv[2]); break
else: raise Exception('not found')
