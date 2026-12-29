#!/usr/bin/env python3
"""Plant / defuse + view-angle check from games_mp.log files recorded with pml_telemetry 1.

usage: analyze_site.py <log> [<log> ...]

Per log it reports:
  plant starts / failures / game P_P events, defuse starts / failures / game P_D events
  near-site view samples (PMLN lines, 4 Hz, bots within 350 units of a bombsite):
    SKY  = samples with pitch < -45 (looking well above the horizon)
    SPIN = windows of 9 consecutive samples (<= 2.5 s) with > 700 degrees of total yaw change and speed < 150
"""
import re
import sys
from collections import defaultdict


def yd(a, b):
    return abs((b - a + 180) % 360 - 180)


def analyse(path):
    txt = open(path, errors='ignore').read().splitlines()
    c = defaultdict(int)
    rows = defaultdict(list)
    for l in txt:
        if 'PLANT start' in l:
            c['plant_start'] += 1
        elif 'PLANT failed' in l:
            c['plant_fail'] += 1
        elif 'PLANT done' in l:
            c['plant_done'] += 1
        elif 'DEFUSE start' in l:
            c['def_start'] += 1
        elif 'DEFUSE failed' in l:
            c['def_fail'] += 1
        elif 'DEFUSE done' in l:
            c['def_done'] += 1
        elif re.search(r'\bP_P;', l):
            c['P_P'] += 1
        elif re.search(r'\bP_D;', l):
            c['P_D'] += 1
        elif 'PMLN;' in l:
            s = l[l.index('PMLN;') + 5:].strip().split(';')
            try:
                rows[s[1]].append((int(s[0]), int(s[4]), int(s[5]), int(s[6]), s[9]))
            except (ValueError, IndexError):
                pass
    sky = spin = n = 0
    first_spin = None
    for name, rs in rows.items():
        rs.sort()
        n += len(rs)
        sky += sum(1 for r in rs if r[1] < -45)
        k = 0
        while k + 8 < len(rs):
            w = rs[k:k + 9]
            if w[-1][0] - w[0][0] <= 2600 and max(x[3] for x in w) < 150:
                turn = sum(yd(w[q][2], w[q + 1][2]) for q in range(8))
                if turn > 700:
                    spin += 1
                    first_spin = first_spin or (name, w[0][0])
                    k += 9
                    continue
            k += 1
    return c, n, sky, spin, first_spin


def main():
    tot = defaultdict(int)
    print('%-34s %5s %5s %5s | %5s %5s %5s | %6s %5s %5s' % ('log', 'pl_st', 'pl_fl', 'P_P', 'df_st', 'df_fl', 'P_D', 'samples', 'SKY', 'SPIN'))
    for p in sys.argv[1:]:
        c, n, sky, spin, fs = analyse(p)
        name = p.replace('\\', '/').split('/')[-1]
        print('%-34s %5d %5d %5d | %5d %5d %5d | %6d %5d %5d%s' % (name, c['plant_start'], c['plant_fail'], c['P_P'], c['def_start'], c['def_fail'], c['P_D'], n, sky, spin, ('  first spin ' + str(fs)) if fs else ''))
        for k, v in (('pl_st', c['plant_start']), ('pl_fl', c['plant_fail']), ('P_P', c['P_P']), ('df_st', c['def_start']), ('df_fl', c['def_fail']), ('P_D', c['P_D']), ('n', n), ('sky', sky), ('spin', spin)):
            tot[k] += v
    print('%-34s %5d %5d %5d | %5d %5d %5d | %6d %5d %5d' % ('TOTAL', tot['pl_st'], tot['pl_fl'], tot['P_P'], tot['df_st'], tot['df_fl'], tot['P_D'], tot['n'], tot['sky'], tot['spin']))


main()
