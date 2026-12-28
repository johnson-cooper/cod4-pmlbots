"""Static GSC cross-reference check: every `a\\b\\c::func(` reference in scanned files must resolve to a
definition in the Promod source or the staged mod. Usage: xref_check.py <scan_dir> [<definition_dir> ...]"""
import re,sys,os,collections
def gsc_files(d):
    for r,_,fs in os.walk(d):
        for f in fs:
            if f.endswith(('.gsc','.gsx')): yield os.path.join(r,f)
def defs(d):
    out=collections.defaultdict(set)
    for p in gsc_files(d):
        rel=os.path.relpath(p,d).replace('/','\\')
        key=re.sub(r'\.(gsc|gsx)$','',rel).lower()
        txt=open(p,errors='replace').read()
        txt=re.sub(r'/\*.*?\*/','',txt,flags=re.S); txt=re.sub(r'//[^\n]*','',txt)
        for m in re.finditer(r'^\s*([A-Za-z_][\w]*)\s*\([^;{}]*\)\s*\{',txt,re.M): out[key].add(m.group(1).lower())
    return out
scan=sys.argv[1]; D=collections.defaultdict(set)
for d in sys.argv[1:]:
    for k,v in defs(d).items(): D[k]|=v
bad=collections.Counter()
for p in gsc_files(scan):
    txt=open(p,errors='replace').read(); txt=re.sub(r'/\*.*?\*/','',txt,flags=re.S)
    for i,l in enumerate(txt.split('\n'),1):
        l=re.sub(r'//.*','',l)
        for m in re.finditer(r'((?:[A-Za-z_]\w*\\)+[A-Za-z_]\w*)::(\w+)',l):
            k,f=m.group(1).lower(),m.group(2).lower()
            if k not in D: bad[(k,f,'FILE MISSING')]+=1; print(f'{os.path.relpath(p,scan)}:{i}: file not found {k}::{f}')
            elif f not in D[k]: bad[(k,f,'FUNC MISSING')]+=1; print(f'{os.path.relpath(p,scan)}:{i}: undefined {k}::{f}')
print(len(bad),'distinct unresolved')
