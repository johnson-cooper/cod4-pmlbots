"""Per-map play statistics from a games_mp.log produced with pml_telemetry 1.
Usage: python scripts/analyze_plays.py <games_mp.log> [<games_mp.log> ...]

Reports, per attack play and defence play: rounds run, rounds where the bomb was planted, plants by
round-clock remaining, mean attacker spread at t=35 s (how far apart the alive attackers are) and the
number of watchdog interventions. Server-side numbers only."""
import re, sys, math, collections


def rounds_of(path):
    rounds = []
    cur = None
    for line in open(path, encoding='utf8', errors='replace'):
        if 'InitGame' in line:
            cur = dict(lines=[], samples=[])
            rounds.append(cur)
            continue
        if cur is None:
            continue
        cur['lines'].append(line.rstrip())
        i = line.find('PMLT;')
        if i >= 0:
            f = line[i + 5:].strip().split(';')
            if len(f) >= 17:
                try:
                    cur['samples'].append(dict(name=f[1], team=f[2], x=int(f[4]), y=int(f[5]), t=int(f[16])))
                except ValueError:
                    pass
    return rounds


def main():
    paths = sys.argv[1:]
    for path in paths:
        stats = collections.defaultdict(lambda: dict(n=0, planted=0, plant_rem=[], spread=[], wd=0, kills=0))
        dstats = collections.defaultdict(lambda: dict(n=0, defused=0, kills=0))
        mapname = '?'
        for r in rounds_of(path):
            att = dfn = None
            planted = defused = False
            rems = []
            wd = 0
            kills = 0
            for ln in r['lines']:
                m = re.search(r'pml: play ATT (\S+) (\S+) lurk=(\w+) \| DEF (\S+) (\S+) map (\S+)', ln)
                if m:
                    att, attid, dfn, dfnid, mapname = m.group(1) + ' ' + m.group(2), m.group(2), m.group(4) + ' ' + m.group(5), m.group(5), m.group(6)
                if 'PLANT start' in ln:
                    mm = re.search(r'remaining (\d+)s', ln)
                    if mm:
                        rems.append(int(mm.group(1)))
                if 'bomb planted' in ln or 'PLANT done' in ln:
                    planted = True
                if re.search(r';P_D;|P_D;', ln):
                    defused = True
                if 'pml: watchdog' in ln:
                    wd += 1
                if re.search(r'\bK;', ln):
                    kills += 1
            if att is None:
                continue
            s = stats[att]
            s['n'] += 1
            s['planted'] += 1 if planted else 0
            s['plant_rem'] += rems
            s['wd'] += wd
            s['kills'] += kills
            # attacker spread at t=35 (alive attackers only; uses telemetry team names seen in the play line's round)
            pts = [(p['x'], p['y']) for p in r['samples'] if p['t'] == 35]
            by_team = collections.defaultdict(list)
            for p in r['samples']:
                if p['t'] == 35:
                    by_team[p['team']].append((p['x'], p['y']))
            # the attacking team is the one with the bomb: unknown here, use the larger spread-of-two heuristic
            for team, pp in by_team.items():
                if len(pp) >= 3:
                    d = [math.dist(a, b) for i, a in enumerate(pp) for b in pp[i + 1:]]
                    s['spread'].append(sum(d) / len(d))
            ds = dstats[dfn]
            ds['n'] += 1
            ds['defused'] += 1 if defused else 0
            ds['kills'] += kills
        print('=== %s (%s)' % (path, mapname))
        for k in sorted(stats):
            s = stats[k]
            pr = (sum(s['plant_rem']) / len(s['plant_rem'])) if s['plant_rem'] else 0
            sp = (sum(s['spread']) / len(s['spread'])) if s['spread'] else 0
            print('  ATT %-18s rounds=%2d planted=%2d avg_plant_rem=%4.1fs spread@35s=%5.0f watchdog=%d' % (k, s['n'], s['planted'], pr, sp, s['wd']))
        for k in sorted(dstats):
            s = dstats[k]
            print('  DEF %-18s rounds=%2d defused=%d' % (k, s['n'], s['defused']))


if __name__ == '__main__':
    main()
