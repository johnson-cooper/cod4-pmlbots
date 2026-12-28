"""Per-round bomb summary from a games_mp.log produced with pml telemetry.
python scripts/analyze_bomb.py <log>...   prints per round: first pickup time, commit, PLANT start/done/failed, defuse, retries."""
import re, sys

def rounds(lines):
    cur = None
    for ln in lines:
        if 'InitGame' in ln:
            cur = {'pickup': None, 'drops': 0, 'planted': None, 'commit': 0, 'pstart': 0, 'pdone': 0, 'pfail': 0,
                   'retry': 0, 'dstart': 0, 'ddone': 0, 'dfail': 0, 'giveup': 0, 'wd': 0, 'site': None}
            yield_prev = None
            if rounds.prev is not None:
                yield rounds.prev
            rounds.prev = cur
            continue
        if cur is None:
            continue
        m = re.search(r'PMLBOMB;pickup;\w+;(\d+)', ln)
        if m and cur['pickup'] is None:
            cur['pickup'] = int(m.group(1))
        if 'PMLBOMB;drop' in ln:
            cur['drops'] += 1
        m = re.search(r'PMLBOMB;planted;(\d+)', ln)
        if m:
            cur['planted'] = int(m.group(1))
        for k, pat in (('commit', 'commit rem'), ('pstart', 'PLANT start'), ('pdone', 'PLANT done'), ('pfail', 'PLANT failed'),
                       ('retry', 'plant retry'), ('dstart', 'DEFUSE start'), ('ddone', 'DEFUSE done'), ('dfail', 'DEFUSE failed'),
                       ('giveup', 'unreachable bomb'), ('wd', 'watchdog 3')):
            if pat in ln:
                cur[k] += 1
    if rounds.prev is not None:
        yield rounds.prev
rounds.prev = None

tot = {}
for f in sys.argv[1:]:
    rounds.prev = None
    rs = list(rounds(open(f, errors='replace').read().split('\n')))
    print('==', f, 'rounds', len(rs))
    for i, r in enumerate(rs):
        print(f"  r{i}: pickup@{r['pickup']} drops={r['drops']} commit={r['commit']} plantStart={r['pstart']} done={r['pdone']} fail={r['pfail']} retry={r['retry']} planted@{r['planted']} defStart={r['dstart']} defDone={r['ddone']} defFail={r['dfail']} fetchGiveUp={r['giveup']}")
        for k in ('pickup',):
            tot['rounds'] = tot.get('rounds', 0) + 1
        if r['pickup'] is not None: tot['pickedup'] = tot.get('pickedup', 0) + 1
        if r['pstart']: tot['plantstarts'] = tot.get('plantstarts', 0) + r['pstart']
        tot['plantdone'] = tot.get('plantdone', 0) + r['pdone']
        tot['plantfail'] = tot.get('plantfail', 0) + r['pfail']
        tot['defstart'] = tot.get('defstart', 0) + r['dstart']
        tot['defdone'] = tot.get('defdone', 0) + r['ddone']
        tot['deffail'] = tot.get('deffail', 0) + r['dfail']
print('TOTAL', tot)
# ground truth from the game's own events (my DEFUSE/PLANT done lines can be cut off when the round ends)
pp = pd = 0
for f in sys.argv[1:]:
    t = open(f, errors='replace').read()
    pp += t.count(' P_P;'); pd += t.count(' P_D;')
print('GAME EVENTS: bombs planted =', pp, ' bombs defused =', pd)
