"""Compute CoD4x pure checksums of IWD files for a given checksum feed. usage: iwd_pure.py <feedhex> <target_int|-> files..."""
import zipfile,struct,sys
def cks(data,key):
    q=(~key)&0xFFFFFFFF
    for b in data:
        q^=b
        for _ in range(8): q=(q>>1)^0xEDB88320 if q&1 else q>>1
    return (~q)&0xFFFFFFFF
def s32(x): return x-(1<<32) if x>=1<<31 else x
def pure(p,feed):
    z=zipfile.ZipFile(p); return s32(cks(b''.join(struct.pack('<I',i.CRC) for i in z.infolist() if i.file_size>0),feed))
if __name__=='__main__':
    feed=int(sys.argv[1],16); tgt=None if sys.argv[2]=='-' else int(sys.argv[2])
    for p in sys.argv[3:]:
        c=pure(p,feed); print(f'{c:>12} {p}'+('  <== TARGET' if c==tgt else ''))
