"""Find bots that stand still, walk in loops or spin, from PMLT telemetry lines in a games_mp.log.

Usage: python scripts/analyze_motion.py <games_mp.log> [--examples N] [--json out.json]

Needs the server run with `+set pml_telemetry 1` (see _pml_sd.gsc pml_telemetry). One sample / bot / second:
  PMLT;ms;name;team;role;x;y;z;speed;yaw;goaldist;target;hold;arrived;busy;key;stance;roundtime

A bot is only blamed when it has somewhere to be (a script goal far away), is not fighting (no target) and
is not planting/defusing. Holding a position it has arrived at is intended behaviour and is not flagged, but
holds are reported separately when they last suspiciously long.
Server-side numbers only; this says nothing about how the bots look on screen.
"""
import re, sys, math, json, collections

STILL_WIN = 8          # s: no progress while it should be travelling
STILL_MOVE = 45        # units of displacement counted as "no progress"
LOOP_WIN = 20          # s
LOOP_PATH = 500        # units walked ...
LOOP_RADIUS = 160      # ... without ever leaving this radius, while still far from the goal
SPIN_WIN = 5           # s
SPIN_DEG = 540         # total absolute yaw change
LONGHOLD = 50          # s standing at an arrived hold


def parse(path):
    rounds = []          # list of dict name -> list of samples
    cur = None
    for line in open(path, encoding='utf8', errors='replace'):
        if 'InitGame' in line:
            cur = collections.defaultdict(list)
            rounds.append(cur)
            continue
        i = line.find('PMLT;')
        if i < 0 or cur is None:
            continue
        f = line[i + 5:].strip().split(';')
        if len(f) < 17:
            continue
        try:
            s = dict(ms=int(f[0]), name=f[1], team=f[2], role=f[3], x=int(f[4]), y=int(f[5]), z=int(f[6]),
                     spd=int(f[7]), yaw=int(f[8]), goal=int(f[9]), tgt=int(f[10]), hold=int(f[11]),
                     arr=int(f[12]), busy=int(f[13]), key=f[14], stance=f[15], t=int(f[16]),
                     nw=int(f[17]) if len(f) > 17 else -9, lw=int(f[18]) if len(f) > 18 else -9, nr=int(f[19]) if len(f) > 19 else -9)
        except ValueError:
            continue
        cur[s['name']].append(s)
    return rounds


def d2(a, b):
    return math.hypot(a['x'] - b['x'], a['y'] - b['y'])


def yawd(a, b):
    d = (b - a + 180) % 360 - 180
    return abs(d)


def contiguous(samples):
    """split into runs with ~1 s spacing (a gap means the bot died / respawned)"""
    run = []
    for s in samples:
        if run and not (500 <= s['ms'] - run[-1]['ms'] <= 2500):
            yield run
            run = []
        run.append(s)
    if run:
        yield run


def scan(run, ev, rnd, name):
    n = len(run)
    # --- still while travelling
    i = 0
    while i < n:
        s = run[i]
        if not (s['goal'] > 150 and not s['tgt'] and not s['busy'] and s['t'] > 0):
            i += 1
            continue
        j = i
        while j + 1 < n:
            t = run[j + 1]
            if not (t['goal'] > 150 and not t['tgt'] and not t['busy']) or d2(t, s) > STILL_MOVE:
                break
            j += 1
        if j - i + 1 >= STILL_WIN:
            ev.append(dict(kind='STILL', rnd=rnd, name=name, role=s['role'], team=s['team'], t=s['t'],
                           dur=j - i + 1, x=s['x'], y=s['y'], z=s['z'], goal=s['goal'], key=s['key']))
            i = j + 1
        else:
            i += 1
    # --- loop: lots of path, tiny footprint, still far from goal
    k = 0
    while k + LOOP_WIN < n:
        w = run[k:k + LOOP_WIN + 1]
        if any(x['tgt'] or x['busy'] or x['goal'] < 200 for x in w):
            k += 5
            continue
        path = sum(d2(w[q], w[q + 1]) for q in range(len(w) - 1))
        rad = max(d2(x, w[0]) for x in w)
        if path >= LOOP_PATH and rad <= LOOP_RADIUS:
            ev.append(dict(kind='LOOP', rnd=rnd, name=name, role=w[0]['role'], team=w[0]['team'], t=w[0]['t'],
                           dur=LOOP_WIN, x=w[0]['x'], y=w[0]['y'], z=w[0]['z'], goal=w[0]['goal'],
                           key=w[0]['key'], path=int(path)))
            k += LOOP_WIN
        else:
            k += 4
    # --- spin in place
    k = 0
    while k + SPIN_WIN < n:
        w = run[k:k + SPIN_WIN + 1]
        if any(x['tgt'] or x['busy'] for x in w):
            k += 2
            continue
        turn = sum(yawd(w[q]['yaw'], w[q + 1]['yaw']) for q in range(len(w) - 1))
        spd = sum(x['spd'] for x in w) / len(w)
        if turn >= SPIN_DEG and spd < 80:
            ev.append(dict(kind='SPIN', rnd=rnd, name=name, role=w[0]['role'], team=w[0]['team'], t=w[0]['t'],
                           dur=SPIN_WIN, x=w[0]['x'], y=w[0]['y'], z=w[0]['z'], goal=w[0]['goal'],
                           key=w[0]['key'], turn=int(turn)))
            k += SPIN_WIN * 2
        else:
            k += 1
    # --- very long hold (informational)
    i = 0
    while i < n:
        s = run[i]
        if not (s['arr'] and not s['tgt'] and not s['busy']):
            i += 1
            continue
        j = i
        while j + 1 < n and run[j + 1]['arr'] and not run[j + 1]['tgt'] and d2(run[j + 1], s) < 60:
            j += 1
        if j - i + 1 >= LONGHOLD:
            ev.append(dict(kind='LONGHOLD', rnd=rnd, name=name, role=s['role'], team=s['team'], t=s['t'],
                           dur=j - i + 1, x=s['x'], y=s['y'], z=s['z'], goal=s['goal'], key=s['key']))
        i = j + 1


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return 1
    path = args[0]
    nex = 6
    out = None
    if '--examples' in args:
        nex = int(args[args.index('--examples') + 1])
    if '--json' in args:
        out = args[args.index('--json') + 1]
    rounds = parse(path)
    ev = []
    secs = 0
    moving = 0
    bots = set()
    for ri, rd in enumerate(rounds):
        for name, samples in rd.items():
            bots.add(name)
            for run in contiguous(samples):
                live = [s for s in run if s['t'] > 0]
                secs += len(live)
                moving += sum(1 for s in live if s['spd'] > 60)
                scan(run, ev, ri, name)
    nr = sum(1 for r in rounds if r)
    print('rounds with telemetry: %d, bots: %d, bot-seconds: %d, moving %.0f%%' % (nr, len(bots), secs, 100.0 * moving / max(1, secs)))
    by = collections.Counter(e['kind'] for e in ev)
    for k in ('STILL', 'LOOP', 'SPIN', 'LONGHOLD'):
        print('  %-9s %d' % (k, by.get(k, 0)))
    # location clusters of the bad kinds
    cl = collections.Counter()
    for e in ev:
        if e['kind'] in ('STILL', 'LOOP', 'SPIN'):
            cl[(e['kind'], e['x'] // 150 * 150, e['y'] // 150 * 150, e['z'] // 80 * 80)] += 1
    if cl:
        print('hot cells (kind, x, y, z) -> count')
        for k, v in cl.most_common(8):
            print('  ', k, v)
    for kind in ('STILL', 'LOOP', 'SPIN', 'LONGHOLD'):
        xs = [e for e in ev if e['kind'] == kind][:nex]
        for e in xs:
            extra = ' path=%d' % e['path'] if 'path' in e else (' turn=%d' % e['turn'] if 'turn' in e else '')
            print('  %s r%d %s(%s,%s) t=%ds dur=%ds at (%d,%d,%d) goal=%d key=%s%s' % (
                kind, e['rnd'], e['name'], e['team'], e['role'], e['t'], e['dur'], e['x'], e['y'], e['z'], e['goal'], e['key'], extra))
    if out:
        json.dump(ev, open(out, 'w'))
    bad = by.get('STILL', 0) + by.get('LOOP', 0) + by.get('SPIN', 0)
    print('RESULT: %s (%d stuck/loop/spin events)' % ('PASS' if bad == 0 else 'FAIL', bad))
    return 0 if bad == 0 else 2


if __name__ == '__main__':
    sys.exit(main())
