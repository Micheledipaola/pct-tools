# usage: prodos_ren.py image.po /DIR/OLD NEW   (any storage type)
import sys
img=bytearray(open(sys.argv[1],'rb').read())
parts=sys.argv[2].strip('/').upper().split('/'); name=parts[-1]; dirs=parts[:-1]; new=sys.argv[3].upper().encode()
def entries(key):
    b=key; first=True
    while b:
        for e in range(13):
            if first and e==0: continue
            yield b, b*512+4+e*39
        first=False; b=img[b*512+2]|img[b*512+3]<<8
key=2
for dname in dirs:
    for b,off in entries(key):
        st=img[off]>>4; nl=img[off]&15
        if st==0xD and img[off+1:off+1+nl].decode()==dname: key=img[off+17]|img[off+18]<<8; break
    else: raise Exception('no dir '+dname)
for b,off in entries(key):
    st=img[off]>>4; nl=img[off]&15
    if st and img[off+1:off+1+nl].decode()==name:
        img[off]=(st<<4)|len(new); img[off+1:off+16]=new.ljust(15,b'\0')
        open(sys.argv[1],'wb').write(img); print('renamed'); break
else: raise Exception('not found')
