# usage: prodos_mkdir.py image.po /DIR/NEWDIR   (an empty ProDOS directory)
import sys,struct
img=bytearray(open(sys.argv[1],'rb').read())
parts=sys.argv[2].strip('/').upper().split('/'); name=parts[-1]; dirs=parts[:-1]
total=img[2*512+0x29]|img[2*512+0x2a]<<8; bmp=img[2*512+0x27]|img[2*512+0x28]<<8
def alloc():
    for b in range(total):
        o=bmp*512+b//8; bit=0x80>>(b%8)
        if img[o]&bit:
            img[o]&=~bit; img[b*512:b*512+512]=bytes(512); return b
    raise Exception("full")
def entries(key):
    b=key; first=True
    while b:
        for e in range(13):
            if first and e==0: continue
            yield b, b*512+4+e*39, e+1
        first=False; b=img[b*512+2]|img[b*512+3]<<8
key=2
for dname in dirs:
    for b,off,n in entries(key):
        st=img[off]>>4; nl=img[off]&15
        if st==0xD and img[off+1:off+1+nl].decode()==dname: key=img[off+17]|img[off+18]<<8; break
    else: raise Exception('no dir '+dname)
for b,off,n in entries(key):
    st=img[off]>>4; nl=img[off]&15
    if st and img[off+1:off+1+nl].decode()==name: raise Exception('exists')
for b,off,n in entries(key):
    if img[off]>>4==0:
        sk=alloc()
        ent=bytearray(39); ent[0]=0xD0|len(name); ent[1:1+len(name)]=name.encode()
        ent[16]=0x0F; struct.pack_into('<H',ent,17,sk); struct.pack_into('<H',ent,19,1)
        ent[21:24]=(512).to_bytes(3,'little'); ent[30]=0xe3; struct.pack_into('<H',ent,37,key)
        img[off:off+39]=ent
        h=sk*512
        img[h+4]=0xE0|len(name); img[h+5:h+5+len(name)]=name.encode()
        img[h+0x14]=0x75
        img[h+0x22]=0xe3; img[h+0x23]=0x27; img[h+0x24]=0x0D
        struct.pack_into('<H',img,h+0x25,0)
        struct.pack_into('<H',img,h+0x27,b); img[h+0x29]=n; img[h+0x2A]=0x27
        ph=key*512+4; c=struct.unpack_from('<H',img,ph+0x21)[0]; struct.pack_into('<H',img,ph+0x21,c+1)
        open(sys.argv[1],'wb').write(img); print('made dir',sys.argv[2],'key block',sk); sys.exit()
raise Exception('dir full')
