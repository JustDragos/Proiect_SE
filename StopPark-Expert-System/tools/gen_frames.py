#!/usr/bin/env python3
"""Generate percepts/sceneN/t1..t20.clp and scenes/scenariul N.

The scenario design follows ../spec.md section 7. The expected answer of each
frame is written by hand below (EXPECTED), not computed from the facts, so
tools/check.py tests the rules against an independent answer key.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 20


def seg(*parts):
    """seg((1, 6, 'YY'), (7, 12, 'YN'), ...) -> {frame: (S, P)}"""
    out = {}
    for a, b, sp in parts:
        for f in range(a, b + 1):
            out[f] = (sp[0], sp[1])
    assert sorted(out) == list(range(1, N + 1)), out
    return out


# ---------------------------------------------------------------- elements
# Every element returns {frame: (props dict, Romanian description)}.

def approach(typ, thr, bs, le, vis0, vis1, pos='front', ro=''):
    """road_elem that the car approaches: far (>= thr) before bs, inside the
    threshold from bs to le, passed (rel_pos back) after le. The law bans stopping
    before AND after these elements, so a passed element still bans while it is
    closer than the threshold. Behind the car the distance grows at the same pace
    as it shrank inside the threshold; pass vis1 = the first frame where the
    element is behind and past the threshold, so it never vanishes inside the zone."""
    out = {}
    d_bs = thr - 100
    step = 300 if le == bs else (d_bs - 100) / (le - bs)
    for f in range(vis0, vis1 + 1):
        if f < bs:
            d, p, txt = d_bs + (bs - f) * 300, pos, 'departe'
        elif f <= le:
            d = d_bs if le == bs else round(d_bs - step * (f - bs))
            p, txt = pos, 'aproape'
        else:
            d, p = round(step * (f - le)) - 100, 'back'
            txt = 'depasit(a), in spate' + ('' if d < thr else ', dincolo de zona interzisa')
        out[f] = ({'isa': 'road_elem', 'has_type': typ, 'rel_pos': p, 'rel_dist': d},
                  f'{ro} la {d / 100:.1f} m ({p}, {txt})')
    return out


def static(frames, props, ro):
    return {f: (dict(props), ro) for f in frames}


def rng(a, b):
    return range(a, b + 1)


FREE = {'isa': 'road_attribute', 'has_type': 'free_space', 'rel_pos': 'right'}
FREE_RO = 'loc liber la bordura din dreapta'


# A sign percept means "the car is inside the sign's zone": from the sign to the next intersection
# or to a sign announcing the end of that prohibition (HG 1391/2006 art. 66 (6)). The zone ends here
# with that end sign (the same sign with an "end of zone" panel). The general "end of all restrictions"
# sign would NOT do: it only ends restrictions on moving vehicles.
def end_zone(kind):
    ro = {'stopping': 'oprirea interzisa', 'parking': 'stationarea interzisa'}[kind]
    return ({'isa': 'road_attribute', 'has_type': f'end_of_no_{kind}_zone'},
            f'semn "{ro}" cu panou "sfarsitul zonei": zona interdictiei se incheie (art. 66 (6))')


def car(pos, dist, typ='car'):
    return {'isa': 'vehicle', 'has_type': typ, 'rel_pos': pos, 'rel_dist': dist}


def nature(typ, vis):
    return {'isa': 'road_nature', 'has_type': typ, 'has_visibility': vis}


def attr(typ, dist=None):
    d = {'isa': 'road_attribute', 'has_type': typ}
    if dist is not None:
        d['rel_dist'] = dist
    return d


# ---------------------------------------------------------------- scenarios
SCEN = {}

# 1 - Residential street: free kerb, "no parking" sign, free again
SCEN[1] = dict(
    title='Strada rezidentiala: bordura libera, semn "stationarea interzisa", apoi liber',
    speed=[40, 40, 38, 36, 35, 34, 33, 32, 32, 32, 33, 34, 35, 36, 38, 40, 42, 44, 45, 45],
    elems=[
        static(rng(1, 20), FREE, FREE_RO),
        static(rng(1, 6), car('right_front', 1200), 'masina parcata in dreapta-fata, la 12 m'),
        static(rng(7, 7), attr('no_parking_sign'), 'trece de semnul "stationarea interzisa": intra in zona lui'),
        static(rng(8, 12), attr('no_parking_sign'), 'in zona semnului "stationarea interzisa" (nicio intersectie de la semn)'),
        static(rng(13, 13), *end_zone('parking')),
        # decoy: crosswalk seen far ahead (> 25 m), so R2 must not fire; the scenario ends before
        # the car gets within 25 m of it
        {f: ({'isa': 'road_elem', 'has_type': 'crosswalk', 'rel_pos': 'front',
              'rel_dist': 4200 - 300 * (f - 17)},
             f'trecere de pietoni departe, la {(4200 - 300 * (f - 17)) / 100:.0f} m (> 25 m, nu conteaza)')
         for f in rng(17, 20)},
    ],
    expected=seg((1, 6, 'YY'), (7, 12, 'YN'), (13, 20, 'YY')),
)

# 2 - Junction and crossing
SCEN[2] = dict(
    title='Intersectie, apoi trecere de pietoni',
    speed=[45, 45, 44, 42, 40, 38, 36, 34, 34, 36, 40, 42, 42, 40, 38, 36, 36, 38, 42, 45],
    elems=[
        static(rng(1, 20), FREE, FREE_RO),
        approach('intersection', 2500, 5, 9, 1, 14, ro='intersectie'),
        approach('crosswalk', 2500, 15, 18, 13, 20, ro='trecere de pietoni'),
        static(rng(1, 3), car('front', 3000), 'masina in fata, la 30 m'),
    ],
    # 10-13 and 19-20: element passed but < 25 m behind still bans (art. 142 e, f); 14: 29 m behind, free
    expected=seg((1, 4, 'YY'), (5, 13, 'NN'), (14, 14, 'YY'), (15, 20, 'NN')),
)

# 3 - Public transport
SCEN[3] = dict(
    title='Transport public: statie de tramvai, linii de tramvai, statie de autobuz',
    speed=[40, 40, 40, 38, 36, 34, 32, 30, 30, 30, 32, 34, 34, 36, 38, 40, 40, 38, 36, 34],
    elems=[
        static(rng(1, 20), FREE, FREE_RO),
        approach('tram_station', 2500, 6, 11, 1, 17, pos='right_front', ro='statie de tramvai'),
        static(rng(1, 5), car('left_front', 4000, 'tram'), 'tramvai pe banda din stanga, la 40 m'),
        static(rng(12, 14), attr('tram_tracks', 0), 'linii de tramvai pe carosabil'),
        approach('bus_station', 2500, 18, 20, 15, 20, ro='statie de autobuz'),
    ],
    # 12-16: tram station passed but < 25 m behind (art. 142 g); 17: 26.6 m behind, free
    expected=seg((1, 5, 'YY'), (6, 16, 'NN'), (17, 17, 'YY'), (18, 20, 'NN')),
)

# 4 - Level crossing and bridge
SCEN[4] = dict(
    title='Trecere la nivel cu calea ferata, apoi pod',
    speed=[50, 48, 45, 40, 35, 30, 30, 30, 32, 36, 40, 44, 46, 48, 50, 50, 50, 48, 46, 45],
    elems=[
        static(rng(1, 20), FREE, FREE_RO),
        approach('railway_level_crossing', 5000, 4, 9, 1, 15, ro='trecere la nivel cu calea ferata'),
        static(rng(1, 3), nature('slope', 8000), 'panta usoara, vizibilitate 80 m (buna, dar stationarea in panta e interzisa)'),
        static(rng(16, 19), nature('bridge', 9000), 'pe pod'),
        static(rng(10, 12), car('back', 2000, 'bus'), 'autobuz in spate, la 20 m'),
    ],
    # 1-3: slope bans parking (art. 143 e); 10-14: crossing < 50 m behind still bans (art. 142 b);
    # 15: 56.6 m behind, free
    expected=seg((1, 3, 'YN'), (4, 14, 'NN'), (15, 15, 'YY'), (16, 19, 'NN'), (20, 20, 'YY')),
)

# 5 - Mountain road
SCEN[5] = dict(
    title='Drum de munte: curba, ceata, panta, viaduct, tunel',
    speed=[45, 42, 40, 36, 32, 30, 30, 30, 32, 30, 30, 30, 35, 40, 38, 34, 32, 35, 40, 40],
    elems=[
        static(rng(1, 20), FREE, FREE_RO),
        {f: (nature('curve', v), f'curba, vizibilitate {v // 100} m (buna)')
         for f, v in zip(rng(1, 4), [9000, 8000, 7000, 6000])},
        {f: (nature('curve', v), f'curba, vizibilitate {v // 100} m (redusa)')
         for f, v in zip(rng(5, 9), [4500, 3500, 3000, 3000, 3200])},
        static(rng(10, 11), nature('fog', 7000), 'ceata usoara, vizibilitate 70 m (peste 50 m, nu interzice)'),
        static(rng(12, 12), nature('fog', 3000), 'ceata deasa, vizibilitate 30 m (sub 50 m)'),
        static(rng(13, 15), nature('slope', 7000), 'panta, vizibilitate 70 m (buna, dar stationarea in panta e interzisa)'),
        static(rng(16, 17), nature('slope', 2000), 'panta, vizibilitate 20 m (redusa)'),
        static(rng(18, 19), nature('viaduct', 6000), 'pe viaduct'),
        static(rng(20, 20), nature('tunnel', 6000), 'in tunel (art. 141 (7))'),
    ],
    expected=seg((1, 4, 'YY'), (5, 9, 'NN'), (10, 11, 'YY'), (12, 12, 'NN'), (13, 15, 'YN'), (16, 17, 'NN'),
                 (18, 20, 'NN')),
)

# 6 - Busy kerb
SCEN[6] = dict(
    title='Bordura aglomerata: masini parcate, semn "oprirea interzisa", apoi "stationarea interzisa"',
    speed=[35, 33, 30, 30, 30, 30, 30, 30, 30, 32, 34, 34, 36, 38, 40, 40, 38, 36, 35, 35],
    elems=[
        static(list(rng(1, 4)) + list(rng(10, 20)), FREE, FREE_RO),
        static(rng(5, 9), car('right', 200), 'masini parcate pe toata bordura din dreapta (fara loc liber)'),
        static(rng(5, 9), car('right_front', 700), 'alta masina parcata in dreapta-fata'),
        static(rng(10, 10), attr('no_stopping_sign'), 'trece de semnul "oprirea interzisa": intra in zona lui'),
        static(rng(11, 13), attr('no_stopping_sign'), 'in zona semnului "oprirea interzisa" (nicio intersectie de la semn)'),
        static(rng(14, 14), *end_zone('stopping')),
        static(rng(17, 17), attr('no_parking_sign'), 'trece de semnul "stationarea interzisa": intra in zona lui'),
        static(rng(18, 20), attr('no_parking_sign'), 'in zona semnului "stationarea interzisa" (pana la capatul scenariului)'),
    ],
    expected=seg((1, 4, 'YY'), (5, 9, 'NN'), (10, 13, 'NN'), (14, 16, 'YY'), (17, 20, 'YN')),
)


# ---------------------------------------------------------------- writers
# Readable names written to the frame files. The scenario tables above keep their short internal
# keys (isa, has_type, ...); they are translated here, when the fact is written.
PROPERTY = {'isa': 'is_a', 'partof': 'part_of', 'has_type': 'type', 'rel_pos': 'position',
            'rel_dist': 'distance_cm', 'has_visibility': 'visibility_cm', 'speed': 'speed_kmh'}
WORD = {'ev': 'frame', 'eveniment': 'frame', 'ego': 'own_car'}


def fact(obj, name, val):
    obj, name = WORD.get(obj, obj), PROPERTY[name]
    val = WORD.get(val, val) if isinstance(val, str) else val
    return (f'(sensor_fact\n\t(object {obj})\n\t(property {name})\n'
            f'\t(value {val})\n)\n')


DA = {'Y': 'permisa', 'N': 'interzisa'}


def main():
    for n, sc in SCEN.items():
        assert len(sc['speed']) == N
        pdir = os.path.join(ROOT, 'percepts', f'scene{n}')
        os.makedirs(pdir, exist_ok=True)
        os.makedirs(os.path.join(ROOT, 'scenes'), exist_ok=True)
        lines = [f'scenariul {n}: {sc["title"]}',
                 'Fiecare cadru are doua parti:',
                 '  senzori   = ce detecteaza senzorii. Sunt INTRAREA agentului (faptele din percepts/sceneN/tK.clp).',
                 '  rezultat  = raspunsul corect ASTEPTAT: permisa / interzisa. Agentul NU citeste acest fisier;',
                 '              doar tools/check.py il compara cu ce a decis agentul.',
                 '']
        for f in range(1, N + 1):
            txt = [fact('ev', 'isa', 'eveniment'),
                   fact('ego', 'isa', 'ego'),
                   fact('ego', 'speed', sc['speed'][f - 1])]
            desc = [f'viteza {sc["speed"][f - 1]} km/h']
            k = 0
            for el in sc['elems']:
                if f not in el:
                    continue
                k += 1
                props, ro = el[f]
                obj = f'thing{k}'
                txt.append(fact(obj, 'partof', 'ev'))
                for pn, pv in props.items():
                    txt.append(fact(obj, pn, pv))
                desc.append(ro)
            if not any(f in el and el[f][0].get('has_type') == 'free_space' for el in sc['elems']):
                desc.append('NU exista loc liber in dreapta')
            with open(os.path.join(pdir, f't{f}.clp'), 'w') as fh:
                fh.write('\n'.join(txt))
            s, p = sc['expected'][f]
            lines.append(f'cadrul {f}:')
            lines.append('    senzori:')
            lines += [f'        {d}' for d in desc]
            lines.append(f'    rezultat: oprire={DA[s]}, stationare={DA[p]}   (rezultat asteptat)')
        with open(os.path.join(ROOT, 'scenes', f'scenariul {n}'), 'w') as fh:
            fh.write('\n'.join(lines) + '\n')
    print('generated', len(SCEN), 'scenarios x', N, 'frames')


if __name__ == '__main__':
    main()
