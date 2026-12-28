"""Summarise a CoD4 games_mp.log from a bot run: headshot rate, kill timing, plants, utility.
Usage: python scripts/analyze_log.py <games_mp.log>
Server-side log analysis only (no claims about visual behaviour)."""
import re, sys, collections

def ts(s):
    m, sec = s.split(':'); return int(m) * 60 + int(sec)

rounds = []; cur = None
for line in open(sys.argv[1], encoding='utf8', errors='replace'):
    m = re.match(r'\s*(\d+:\d+) (.*)', line.rstrip())
    if not m: continue
    t, body = ts(m.group(1)), m.group(2)
    if body.startswith('InitGame'):
        cur = dict(start=t, kills=[], plants=[], planted=[], defuse=[], defused=0, nades=collections.Counter(), styles=[], end=t)
        rounds.append(cur); continue
    if cur is None: continue
    cur['end'] = t
    f = body.split(';')
    if f[0] == 'K' and len(f) >= 13:
        cur['kills'].append((t - cur['start'], f[11], f[12], f[9], f[3]))
    elif 'PLANT start' in body:
        cur['plants'].append(int(re.search(r'remaining (\d+)s', body).group(1)))
        mt=re.search(r'travel (\d+)s', body)
        if mt: cur.setdefault('travel',[]).append(int(mt.group(1)))
    elif 'bomb planted' in body:
        cur['planted'].append(float(re.search(r'pause ([\d.]+)s', body).group(1)))
    elif 'DEFUSE start' in body:
        cur['defuse'].append(int(re.search(r'remaining (\d+)s', body).group(1)))
    elif f[0] == 'P_D':
        cur['defused'] += 1
    elif re.search(r'pml: \S+ (flash|smoke|frag) thrown', body):
        mm = re.search(r'(flash|smoke|frag) thrown=(\d)', body); cur['nades'][mm.group(1) + ('' if mm.group(2) == '1' else '_fail')] += 1
    elif 'style' in body and 'plan site' in body:
        cur['styles'].append(body.split('style ')[1].split()[0])

n = len(rounds)
kills = [k for r in rounds for k in r['kills']]
bullet = [k for k in kills if k[1] in ('MOD_RIFLE_BULLET', 'MOD_HEAD_SHOT', 'MOD_PISTOL_BULLET')]
hs = sum(1 for k in bullet if k[1] == 'MOD_HEAD_SHOT')
print(f'rounds={n}  kills={len(kills)}  kills/round={len(kills)/max(n,1):.2f}')
if bullet: print(f'bullet kills={len(bullet)} headshot%={100*hs/len(bullet):.0f}')
first = [min(k[0] for k in r['kills']) for r in rounds if r['kills']]
if first: print(f'first kill after round start: median={sorted(first)[len(first)//2]}s min={min(first)}s max={max(first)}s')
dur = [r['end'] - r['start'] for r in rounds[:-1]]
if dur: print(f'round wall durations (s): {dur}')
print('plants started at round-clock remaining:', [p for r in rounds for p in r['plants']])
print('bomb planted at clock remaining:', [p for r in rounds for p in r['planted']])
print('defuse starts at bomb remaining:', [p for r in rounds for p in r['defuse']], ' defused:', sum(r['defused'] for r in rounds))
print('carrier travel time (s):', [t for r in rounds for t in r.get('travel',[])])
print('stop-nades at learned spots:', sum(1 for _ in open(sys.argv[1],errors='replace') if 'stop-nade' in _))
print('rounds with plant:', sum(1 for r in rounds if r['planted']), '/', n)
tot = collections.Counter()
for r in rounds: tot.update(r['nades'])
print('utility:', dict(tot))
print('styles:', collections.Counter(s for r in rounds for s in r['styles']))
w = collections.Counter(k[2] for k in bullet)
print('hit locations:', dict(w.most_common(6)))
