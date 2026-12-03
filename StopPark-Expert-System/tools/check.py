#!/usr/bin/env python3
"""Run every scenario in CLIPS and compare each frame with scenes/scenariul N.

usage: tools/check.py            check all scenarios
       tools/check.py --timing 10   also run each scenario 10 times and write
                                     docs/timing.csv + docs/timing.md
"""
import os
import re
import statistics as st
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YN = {'allowed': 'permisa', 'prohibited': 'interzisa'}


def run(n):
    out = subprocess.run([os.path.join(ROOT, 'run.sh'), str(n)], capture_output=True, text=True).stdout
    frames, times, cur = {}, {}, None
    for line in out.splitlines():
        m = re.search(r'timp = (\d+)', line)
        if m:
            cur = int(m.group(1))
        m = re.search(r'AGENT (stopping|parking)-maneuver (\w+)', line)
        if m:
            frames.setdefault(cur, {})[m.group(1)] = YN[m.group(2)]
        m = re.search(r'Decision time: ([0-9.eE+-]+) sec', line)
        if m:
            times[cur] = float(m.group(1))
    return frames, times, out


def expected(n):
    exp = {}
    with open(os.path.join(ROOT, 'scenes', f'scenariul {n}')) as fh:
        frame = None
        for line in fh:
            m = re.match(r'cadrul (\d+):', line)
            if m:
                frame = int(m.group(1))
            m = re.match(r'\s+rezultat: oprire=(\w+), stationare=(\w+)\s+\(rezultat asteptat\)', line)
            if m and frame is not None:
                exp[frame] = {'stopping': m.group(1), 'parking': m.group(2)}
    return exp


def scenarios():
    return sorted(int(d[5:]) for d in os.listdir(os.path.join(ROOT, 'percepts')) if d.startswith('scene'))


def main():
    bad = 0
    for n in scenarios():
        got, _, raw = run(n)
        exp = expected(n)
        miss = [f for f in exp if got.get(f) != exp[f]]
        extra = sorted(set(got) - set(exp))
        ok = not miss and not extra
        print(f'scenariul {n}: {len(exp) - len(miss)}/{len(exp)} frames match' + ('' if ok else '  <-- FAIL'))
        for f in miss:
            print(f'   frame {f}: expected {exp[f]}, got {got.get(f)}')
        if extra:
            print(f'   unexpected output for frames {extra}')
        if 'ERROR' in raw:
            print(raw)
        bad += not ok
    if '--timing' in sys.argv:
        timing(int(sys.argv[sys.argv.index('--timing') + 1]))
    sys.exit(1 if bad else 0)


def timing(runs):
    rows, summary = [], []
    for n in scenarios():
        per = {}
        for _ in range(runs):
            for f, t in run(n)[1].items():
                per.setdefault(f, []).append(t)
        allt = [t for ts in per.values() for t in ts]
        for f in sorted(per):
            rows.append((n, f, st.mean(per[f]), st.pstdev(per[f])))
        summary.append((n, st.mean(allt), st.pstdev(allt), max(allt)))
    with open(os.path.join(ROOT, 'docs', 'timing.csv'), 'w') as fh:
        fh.write('scenario,frame,mean_s,stdev_s\n')
        for r in rows:
            fh.write(f'{r[0]},{r[1]},{r[2]:.3e},{r[3]:.3e}\n')
    with open(os.path.join(ROOT, 'docs', 'timing.md'), 'w') as fh:
        fh.write(f'# Decision time ({runs} runs per scenario, 20 frames each)\n\n')
        fh.write('| Scenario | Mean (µs) | Std dev (µs) | Max (µs) | Distance at 50 km/h during mean |\n|---|---|---|---|---|\n')
        for n, m, s, mx in summary:
            fh.write(f'| {n} | {m * 1e6:.1f} | {s * 1e6:.1f} | {mx * 1e6:.1f} | {13.89 * m * 1000:.3f} mm |\n')
        fh.write('\nPer-frame values: `timing.csv`.\n')
    print(open(os.path.join(ROOT, 'docs', 'timing.md')).read())


if __name__ == '__main__':
    main()
