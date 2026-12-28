"""Builds a server-only IWD with addiwdheaders/<localized iwd name> entries (LE int32 CRC of each non-empty file),
which CoD4x servers use (FS_InitLocalizedIwdPureChecksums) to accept clients' localized IWDs under sv_pure 1.
(entries need the .sum extension so the pack is not listed as referenced) usage: make_addiwdheaders.py <main_dir_with_localized_iwds> <out.iwd>"""
import zipfile,struct,glob,os,sys
src,out=sys.argv[1],sys.argv[2]
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as o:
    for p in sorted(glob.glob(os.path.join(src,'localized_*.iwd'))):
        z=zipfile.ZipFile(p)
        data=b''.join(struct.pack('<I',i.CRC) for i in z.infolist() if i.file_size>0)
        assert len(data)<0x4000,(p,len(data))
        o.writestr('addiwdheaders/'+os.path.splitext(os.path.basename(p))[0]+'.sum',data); print(os.path.basename(p),len(data)//4,'crcs')
