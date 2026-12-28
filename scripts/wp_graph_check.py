"""Static waypoint-graph sanity check (no game needed): components, one-way edges, dead ends, long edges.
Usage: python scripts/wp_graph_check.py [map ...]   (default: the six Promod maps)"""
import sys, math, collections
D = 'src/bw/scriptdata/waypoints/%s_wp.csv'
def load(m):
    wps = []
    for ln in open(D % m):
        ln = ln.strip()
        if not ln: continue
        f = ln.split(',')
        if len(f) < 3: continue
        try:
            o = tuple(float(v) for v in f[0].split())
        except ValueError:
            continue
        ch = [int(v) for v in f[1].split()] if f[1].strip() else []
        wps.append((o, ch, f[2]))
    return wps
def main():
    maps = sys.argv[1:] or ['mp_backlot','mp_crash','mp_crossfire','mp_citystreets','mp_strike','mp_vacant']
    for m in maps:
        w = load(m); n = len(w)
        adj = [set(c for c in w[i][1] if 0 <= c < n) for i in range(n)]
        und = [set(adj[i]) for i in range(n)]
        for i in range(n):
            for c in adj[i]: und[c].add(i)
        oneway = sum(1 for i in range(n) for c in adj[i] if i not in adj[c])
        seen = [-1]*n; comps = []
        for s in range(n):
            if seen[s] >= 0: continue
            q = [s]; seen[s] = len(comps); mem = [s]
            while q:
                u = q.pop()
                for v in und[u]:
                    if seen[v] < 0: seen[v] = len(comps); q.append(v); mem.append(v)
            comps.append(mem)
        comps.sort(key=len, reverse=True)
        # strongly connected check on directed graph via reachability from the biggest component's node
        main_nodes = set(comps[0])
        start = comps[0][0]
        def reach(g, s):
            r = {s}; q = [s]
            while q:
                u = q.pop()
                for v in g[u]:
                    if v not in r: r.add(v); q.append(v)
            return r
        fwd = reach(adj, start)
        radj = [set() for _ in range(n)]
        for i in range(n):
            for c in adj[i]: radj[c].add(i)
        bwd = reach(radj, start)
        scc = fwd & bwd
        dead = [i for i in range(n) if len(und[i]) <= 1]
        longe = sorted(((math.dist(w[i][0], w[c][0]), i, c) for i in range(n) for c in adj[i]), reverse=True)[:3]
        print('%-15s wps=%3d comps=%s oneway=%d dead_ends=%d  strong-core=%d/%d  longest edges=%s' % (
            m, n, [len(c) for c in comps][:5], oneway, len(dead), len(scc), n, [int(x[0]) for x in longe]))
        outside = [i for i in range(n) if i not in scc]
        if outside: print('   not strongly connected to main core: %s' % outside[:30])
if __name__ == '__main__': main()
