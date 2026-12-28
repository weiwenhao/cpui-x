# Small good images of every kind for image_fuzz.x, into the folder it is started in: baseline, progressive and restart
# interval JPEG, grey, CMYK, 4:4:4, 4:2:2 and 4:2:0; WebP lossy, lossless, with alpha, a palette, and animated; all colour
# types and depths of PNG, interlaced or not; the bitmaps of the Windows clipboard. Needs Pillow and numpy.
import numpy as np, struct, zlib, io, random
from PIL import Image
rng=np.random.default_rng(5)
def pic(w,h,noise=30,alpha=False):
    y,x=np.mgrid[0:h,0:w]
    a=np.stack([(x*7+y*3)%256,(x*x//3+y*5)%256,(255-x*4+y)%256],-1).astype(int)
    a=np.clip(a+rng.integers(-noise,noise+1,a.shape),0,255).astype('u1')
    if alpha:
        al=((x*9+y*13)%256).astype('u1'); al[:h//3]=255; al[h//2:h//2+3]=0
        a=np.concatenate([a,al[...,None]],-1)
    return a
n=0
def put(name,b):
    open(name,'wb').write(b)
def sav(name,im,fmt,**k):
    f=io.BytesIO(); im.save(f,fmt,**k); put(name,f.getvalue())
# jpeg
for (w,h) in ((33,31),(17,50),(64,48)):
    im=Image.fromarray(pic(w,h)); 
    for ss in (0,1,2):
        for prog in (False,True):
            sav(f'j_{w}_{ss}_{int(prog)}.jpg',im,'JPEG',quality=80,subsampling=ss,progressive=prog)
    sav(f'j_{w}_grey.jpg',im.convert('L'),'JPEG',quality=70)
    sav(f'j_{w}_greyp.jpg',im.convert('L'),'JPEG',quality=70,progressive=True)
    sav(f'j_{w}_cmyk.jpg',im.convert('CMYK'),'JPEG',quality=70)
    sav(f'j_{w}_cmykp.jpg',im.convert('CMYK'),'JPEG',quality=70,progressive=True)
    sav(f'j_{w}_rst.jpg',im,'JPEG',quality=60,subsampling=2,restart_marker_blocks=2)
    sav(f'j_{w}_rstp.jpg',im,'JPEG',quality=60,subsampling=2,restart_marker_blocks=2,progressive=True)
    sav(f'j_{w}_opt.jpg',im,'JPEG',quality=95,optimize=True)
# webp
for (w,h) in ((33,31),(16,16),(70,40)):
    for al in (0,1):
        im=Image.fromarray(pic(w,h,20,bool(al)))
        sav(f'w_{w}_{al}_lossy.webp',im,'WEBP',quality=50)
        sav(f'w_{w}_{al}_lossy9.webp',im,'WEBP',quality=92,method=6)
        sav(f'w_{w}_{al}_ll.webp',im,'WEBP',lossless=True)
        im2=Image.fromarray(pic(w,h,0,bool(al)))
        sav(f'w_{w}_{al}_ll0.webp',im2,'WEBP',lossless=True,method=6)
pal=Image.fromarray(pic(40,30)).quantize(7).convert('RGB'); sav('w_pal.webp',pal,'WEBP',lossless=True)
pal=Image.fromarray(pic(40,30)).quantize(60).convert('RGB'); sav('w_pal60.webp',pal,'WEBP',lossless=True,method=6)
ims=[Image.fromarray(pic(30,20,5,True)) for _ in range(3)]
f=io.BytesIO(); ims[0].save(f,'WEBP',save_all=True,append_images=ims[1:],duration=50); put('w_anim.webp',f.getvalue())
# png, all types/depths/interlace/filters
def chunk(k,d): return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
A7=[(0,0,8,8),(4,0,8,8),(0,4,4,8),(2,0,4,4),(0,2,2,4),(1,0,2,2),(0,1,1,2)]
def png(w,h,ct,d,il,split=False,lvl=6,trns=False):
    ch={0:1,2:3,3:1,4:2,6:4}[ct]; raw=b''
    for (x0,y0,dx,dy) in (A7 if il else [(0,0,1,1)]):
        cw=max(0,(w-x0+dx-1)//dx) if w>x0 else 0; r=max(0,(h-y0+dy-1)//dy) if h>y0 else 0
        if not cw: continue
        st=(cw*ch*d+7)//8
        for i in range(r):
            raw+=bytes([i%5])+bytes(((np.arange(st)*3+i*5+rng.integers(0,4,st))%256).astype('u1'))
    z=zlib.compress(raw,lvl)
    o=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,d,ct,0,0,il))
    if ct==3: o+=chunk(b'PLTE',bytes(rng.integers(0,256,3*(1<<d)).astype('u1')))
    if trns: o+=chunk(b'tRNS',bytes({0:2,2:6,3:min(1<<d,5)}[ct]))
    if split: 
        for i in range(0,len(z),50): o+=chunk(b'IDAT',z[i:i+50])
    else: o+=chunk(b'IDAT',z)
    return o+chunk(b'IEND',b'')
for ct,ds in ((0,(1,2,4,8,16)),(2,(8,16)),(3,(1,2,4,8)),(4,(8,16)),(6,(8,16))):
    for d in ds:
        for il in (0,1):
            put(f'p_{ct}_{d}_{il}.png',png(19,13,ct,d,il,split=(d==8),lvl=(0 if ct==4 else 6),trns=(ct in(0,2,3) and il==1)))
# dib
def dib(w,h,bpp,comp=0,neg=False,clr=0,hs=40):
    st=(w*bpp+31)//32*4
    body=bytes(rng.integers(0,256,st*h).astype('u1'))
    hd=struct.pack('<IiiHHIIiiII',hs,w,-h if neg else h,1,bpp,comp,len(body),0,0,clr,0)
    if hs>40: hd+=struct.pack('<IIII',0xff0000,0xff00,0xff,0xff000000)+bytes(hs-56)
    pal=bytes(rng.integers(0,256,4*((clr or 1<<bpp) if bpp<=8 else 0)).astype('u1'))
    if comp==3 and hs==40: pal=struct.pack('<III',0xf800,0x7e0,0x1f) if bpp==16 else struct.pack('<III',0xff0000,0xff00,0xff)
    return hd+pal+body
for bpp in (1,4,8,16,24,32): put(f'd_{bpp}.dib',dib(13,9,bpp)); put(f'd_{bpp}n.dib',dib(13,9,bpp,neg=True))
put('d_16b.dib',dib(13,9,16,3)); put('d_32b.dib',dib(13,9,32,3)); put('d_32v5.dib',dib(13,9,32,3,hs=124)); put('d_8c.dib',dib(13,9,8,clr=17))
