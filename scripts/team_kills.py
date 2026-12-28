"""Kills/headshots per team from games_mp.log (killer team inferred as the victim's opponent).
Usage: python scripts/team_kills.py <games_mp.log>   (server-side log only)"""
import re, sys, collections
k = collections.Counter(); hs = collections.Counter(); rounds = 0
for l in open(sys.argv[1], errors='replace'):
    if 'InitGame' in l: rounds += 1
    m = re.match(r'\s*\d+:\d+ K;(.*)', l)
    if m:
        f = m.group(1).split(';'); v = f[2]
        killer = 'axis' if v == 'allies' else 'allies'
        k[killer] += 1
        if f[10] == 'MOD_HEAD_SHOT': hs[killer] += 1
print('rounds', rounds, 'kills', dict(k), 'headshots', dict(hs))
