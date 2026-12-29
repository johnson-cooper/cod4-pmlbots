"""Per-map bomb summary for a matrix tag. python scripts/bomb_report.py build/motion m1"""
import sys, re, glob, os
d, tag = sys.argv[1], sys.argv[2]
rows = []
for f in sorted(glob.glob(os.path.join(d, tag + '_*_mp_*.log'))):
    m = re.match(re.escape(tag) + r'_(\w+?)_(mp_\w+)\.log', os.path.basename(f))
    pre, mp = m.group(1), m.group(2)
    t = open(f, errors='replace').read()
    L = t.split('\n')
    rounds = t.count('InitGame')  # one per round (map restart each round)
    plan = sum(1 for l in L if 'pml: plan site' in l)
    commits = start = died = 0; slow = []
    for i, l in enumerate(L):
        mm = re.search(r'pml: (\w+) commit rem=(\d+)', l)
        if not mm: continue
        b = mm.group(1); commits += 1
        for l2 in L[i + 1:i + 4000]:
            if 'InitGame' in l2 or 'plan site' in l2: break
            if 'pml: %s PLANT start' % b in l2:
                start += 1; r = re.search(r'remaining (\d+)s, travel (\d+)s', l2); slow.append((int(r.group(1)), int(r.group(2)))); break
            if re.search(r' K;\d+;\d+;\w+;%s;' % b, l2): died += 1; break
    pick = t.count('PMLBOMB;pickup')
    pp, pd = t.count(' P_P;'), t.count(' P_D;')
    cuts = t.count('learned blocked link')
    late = sum(1 for r, tr in slow if r < 10)
    rows.append((mp, pre, plan, pick, commits, start, died, pp, pd, cuts, late, max([tr for r, tr in slow], default=0)))
print('%-15s %-8s %6s %6s %7s %7s %5s %7s %7s %5s %5s %6s' % ('map', 'preset', 'rounds', 'pickup', 'commit', 'started', 'died', 'planted', 'defused', 'cuts', 'late', 'maxTrv'))
for r in sorted(rows):
    print('%-15s %-8s %6d %6d %7d %7d %5d %7d %7d %5d %5d %6d' % r)
