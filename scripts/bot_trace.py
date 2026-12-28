"""Print one bot's PMLT samples. python scripts/bot_trace.py <log> <name> <round_index> [t0 t1] [step]"""
import sys
sys.path.insert(0, 'scripts')
import analyze_motion as am
log, name, rnd = sys.argv[1], sys.argv[2], int(sys.argv[3])
t0 = int(sys.argv[4]) if len(sys.argv) > 4 else 0
t1 = int(sys.argv[5]) if len(sys.argv) > 5 else 9999
step = int(sys.argv[6]) if len(sys.argv) > 6 else 1
rounds = am.parse(log)
for i, s in enumerate(rounds[rnd].get(name, [])):
    if t0 <= s['t'] <= t1 and i % step == 0:
        print('t=%3d %s %-3s pos=(%5d,%5d,%4d) spd=%3d yaw=%4d goal=%4d tgt=%d hold=%d arr=%d busy=%d key=%s %s nw=%d lw=%d nr=%d' % (
            s['t'], s['team'], s['role'], s['x'], s['y'], s['z'], s['spd'], s['yaw'], s['goal'], s['tgt'], s['hold'], s['arr'], s['busy'], s['key'], s['stance'], s['nw'], s['lw'], s['nr']))
