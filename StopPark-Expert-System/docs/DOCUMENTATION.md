# Stopping and Parking Expert System — Documentation

Course: Sisteme Expert. Maneuver: **oprire + staționare**.
Built on an earlier overtaking expert system.

## 1. What the system does

The agent gets one **frame** every 200 ms. A frame is a set of sensor facts. For each frame the agent
answers two questions:

* Is **stopping** (oprire, ≤ 5 min, driver stays at the car) allowed?
* Is **parking** (staționare, > 5 min or driver leaves) allowed?

Both are allowed by default. Eleven veto rules (simplified current Romanian traffic law, HG 1391/2006
art. 142–143) can forbid them.
Each place where stopping is forbidden forbids parking too. A "no parking" sign forbids only parking.

## 2. Architecture

Three CLIPS modules, unchanged from the overtaking system:

| Module | Job |
|---|---|
| `MAIN` | Gives focus to `PERCEPT-MANAGER`, then to `AGENT`, in a loop (`secventa`). |
| `PERCEPT-MANAGER` | Deletes the facts of the previous frame, increments `timp`, loads `t<timp>.clp`. If the file does not exist, it stops the run (`halt`). |
| `AGENT` | Copies percepts into beliefs, applies the rules, prints the decisions and the decision time, deletes the frame beliefs. |

Order of the rules in one frame (salience):

| Salience | Rule | Job |
|---|---|---|
| 96 | `time_start` | start timer |
| 93 | `percepts_into_beliefs` | each `ag_percept` → `ag_bel` of type `moment` |
| 89 | `initCycle-stop-park` | asserts `(decision-pending stopping)` and `(decision-pending parking)` |
| 0 | R1 … R11 | assert `stop-banned` or `park-banned` beliefs |
| −10 | `decide-*` (4 rules) | turn the bans into the two answers; each uses up its `decision-pending` token |
| −50 | `tell` | prints `AGENT stopping-maneuver …` and `AGENT parking-maneuver …` |
| −85 | `hk-eliminate-momentan-current-bel` | deletes the beliefs of the frame |
| −92 | `time_end` | prints the decision time |

The veto rules never delete a shared "allowed" fact (the overtaking design did that). They only add a
ban. So several rules can fire on the same frame without conflict. The `decision-pending` token makes
each decision rule fire exactly one time per frame; without it the decision fires again after the
cleanup deletes the bans.

| Beliefs present | stopping | parking |
|---|---|---|
| a `stop-banned` | prohibited | prohibited |
| only `park-banned` | allowed | prohibited |
| none | allowed | allowed |

## 3. Sensors and response times

Inherited from the overtaking documentation. A frame is extracted every 200 ms.

| Sensor | Gives us | Response time |
|---|---|---|
| Rangefinder laser / LiDAR | distance to crossings, stations, vehicles (`rel_dist`) | < 5 ms |
| Ultrasonic sensors in the mirrors | free space at the right kerb (`free_space`) | < 1 ms |
| Stereo camera (front + rear) | visibility depth (`has_visibility`), kerb, markings | 10–30 ms |
| PPP / RTK positioning | position, cm precision | < 5 ms |
| Map system | static restrictions from position: stations, crossings, bridges, viaducts, tunnels, sign zones | 5 ms + 150 ms |
| Gyroscope | slope | < 1 ms |
| Front camera + deep-learning classifier | signs, stations, tram tracks, crossings | 16 ms + 150 ms |
| Speed sensor (wheel encoder / CAN bus) | ego speed, km/h, one value per frame | ≈ 10–20 ms (assumption) |

The slowest path is camera + classifier: **≈ 166 ms**.

## 4. Fact syntax

Every frame file holds facts of one template:

```clips
(deftemplate ag_percept (slot percept_pobj) (slot percept_pname) (slot percept_pval))
```

Read a fact as **object – property – value**: `(ag_percept (percept_pobj elem2) (percept_pname rel_dist) (percept_pval 1800))`
means "object elem2 is at 18 m". Units: distance and visibility in **cm**, speed in **km/h**.

Every frame starts with:

```clips
(ag_percept (percept_pobj ev)  (percept_pname isa)   (percept_pval eveniment))  ; the frame
(ag_percept (percept_pobj ego) (percept_pname isa)   (percept_pval ego))        ; our car
(ag_percept (percept_pobj ego) (percept_pname speed) (percept_pval 40))         ; km/h
```

Then each object has `partof ev`, an `isa` class and properties:

| `isa` | Properties | Values |
|---|---|---|
| `road_elem` | `has_type` | `intersection`, `crosswalk`, `railway_level_crossing`, `tram_station`, `tram_station_without_shelter`, `bus_station` |
| | `rel_pos` | `front`, `right_front`, `back` (`back` = already passed; still bans while closer than the threshold) |
| | `rel_dist` | number, cm |
| `road_nature` | `has_type` | `curve`, `slope`, `fog`, `bridge`, `under_bridge`, `viaduct`, `tunnel` |
| | `has_visibility` | number, cm |
| `road_attribute` | `has_type` | `free_space`, `tram_tracks`, `no_stopping_sign`, `no_parking_sign` (= inside the sign's zone), `end_of_no_stopping_zone`, `end_of_no_parking_zone` |
| | `rel_pos` | `right` for `free_space` |
| | `rel_dist` | number, cm (optional) |
| `vehicle` | `has_type`, `rel_pos`, `rel_dist` | `car`, `bus`, `tram`, … — for realism only; no rule reads them |

The agent copies each percept into a belief with the same three values:
`(ag_bel (bel_type moment) (bel_pobj …) (bel_pname …) (bel_pval …))`.

## 5. Rules

| # | Rule | Fires when | Stop | Park | Law |
|---|---|---|---|---|---|
| R1 | `R1-intersectie` | `intersection` in `front` or `back`, `rel_dist` < 2500 | ✗ | ✗ | art. 142 f (25 m from the corner) |
| R2 | `R2-trecere_pietoni` | `crosswalk` in `front` or `back`, `rel_dist` < 2500 | ✗ | ✗ | art. 142 e (25 m before and after) |
| R3 | `R3-trecere_cale_ferata` | `railway_level_crossing` in `front` or `back`, `rel_dist` < 5000 | ✗ | ✗ | art. 142 b (50 m before and after) |
| R4 | `R4-statie_transport_public` | tram/bus station in `front`, `right_front` or `back`, `rel_dist` < 2500 | ✗ | ✗ | art. 142 g (25 m before and after) |
| R5 | `R5-linii_tramvai` | `tram_tracks` present | ✗ | ✗ | art. 142 l (would block the tram) |
| R6 | `R6-pod_pasaj_viaduct_tunel` | `bridge`, `under_bridge`, `viaduct` or `tunnel` | ✗ | ✗ | art. 142 c, art. 141 (7) |
| R7 | `R7-vizibilitate_redusa` | any `road_nature` (curve, slope, fog, …) with `has_visibility` < 5000 | ✗ | ✗ | art. 142 d |
| R8 | `R8-semn_oprire_interzisa` | inside a `no_stopping_sign` zone | ✗ | ✗ | art. 142 a, zone art. 66 (6) |
| R9 | `R9-semn_stationare_interzisa` | inside a `no_parking_sign` zone | ✓ | ✗ | art. 143 b, zone art. 66 (6) |
| R10 | `R10-fara_loc_pe_dreapta` | no `free_space` with `rel_pos right` in the frame | ✗ | ✗ | OUG art. 63 (5) (stand at the edge, parallel) |
| R11 | `R11-panta` | `slope`, whatever the visibility | ✓ | ✗ | art. 143 e |

The law bans stopping both **before and after** intersections, crossings and stations, so an element that the
car has just passed (`back`) still bans while it is closer than the threshold. Fog bans stopping only when
visibility drops under 50 m (R7). Tunnels are banned by art. 141 (7) (R6).

A sign percept means the car is **inside the sign's zone**, as reported by the map system: from the sign to the
next intersection or to a sign announcing the end of that prohibition (HG 1391/2006 art. 66 (6)). It is not
the sign seen at a distance. In the scenarios the zone ends with the same sign carrying an "end of zone"
panel (`end_of_no_stopping_zone` / `end_of_no_parking_zone`), which no rule needs to read. The general
"end of all restrictions" sign is not used: it only ends restrictions on moving vehicles.

Legal source: HG 1391/2006 (regulation for OUG 195/2002), art. 142 (stopping banned) and art. 143 (parking banned),
consolidated text of 19.07.2024: https://legislatie.just.ro/Public/DetaliiDocument/285008 ; OUG 195/2002 art. 63
(definitions, 5 minutes, stand at the edge), consolidated text of 06.11.2026:
https://legislatie.just.ro/Public/DetaliiDocument/315458 . Every place where stopping is banned bans parking too (art. 143 a).

Not modelled (left out to keep the rule base small): roundabouts, sections where overtaking is banned, stopping
next to another stopped car, hiding signs, narrow-road and priority signs, cycle tracks and reserved lanes,
pavement, motorways and E-roads (art. 142 h–k, m–p); roads narrower than 6 m, driveways, alternate and time-limited
parking (art. 143 c, d, f).

## 6. Scenarios

6 scenarios × 20 frames. Each `scenes/scenariul N` file lists, per frame, the expected answer
(`rezultat: oprire=permisa|interzisa, stationare=permisa|interzisa   (rezultat asteptat)`) and, above it,
the sensor readings of that frame (`senzori:`, Romanian description of the input facts). `tools/check.py` compares them with the
CLIPS output.

| # | Story | Frames → (stop, park), cause | Rules that fire |
|---|---|---|---|
| 1 | Residential street | 1–6 Y,Y · 7–12 Y,N (R9, no-parking zone) · 13 Y,Y (end-of-zone sign) · 14–20 Y,Y (17–20: crosswalk 42→33 m ahead, > 25 m: no ban) | R9 ×6 |
| 2 | Junction and crossing | 1–4 Y,Y · 5–13 N,N (R1; 10–13 passed, < 25 m behind) · 14 Y,Y (intersection 27.8 m behind, crosswalk 27 m ahead) · 15–20 N,N (R2; 19–20 passed, < 25 m behind) | R1 ×9, R2 ×6 |
| 3 | Public transport | 1–5 Y,Y · 6–16 N,N (R4 tram station ahead, then < 25 m behind; 12–14 also R5) · 17 Y,Y (station 26.6 m behind, bus stop 27 m ahead) · 18–20 N,N (R4 bus) | R4 ×14, R5 ×3 |
| 4 | Level crossing and bridge | 1–3 Y,N (R11 slope) · 4–14 N,N (R3; 10–14 passed, < 50 m behind) · 15 Y,Y (crossing 56.6 m behind) · 16–19 N,N (R6) · 20 Y,Y | R11 ×3, R3 ×11, R6 ×4 |
| 5 | Mountain road | 1–4 Y,Y · 5–9 N,N (R7 curve) · 10–11 Y,Y (fog, 70 m: no ban) · 12 N,N (R7 fog, 30 m) · 13–15 Y,N (R11 slope) · 16–17 N,N (R7 + R11 slope) · 18–19 N,N (R6 viaduct) · 20 N,N (R6 tunnel) | R7 ×8, R11 ×5, R6 ×3 |
| 6 | Busy kerb | 1–4 Y,Y · 5–9 N,N (R10) · 10–13 N,N (R8, no-stopping zone) · 14 Y,Y (end-of-zone sign) · 15–16 Y,Y · 17–20 Y,N (R9, no-parking zone to the end) | R10 ×5, R8 ×4, R9 ×4 |

Result: **120 / 120 frames give the expected answer.** Every rule fires in at least one scenario.

Known simplification: the distances in the frames go down faster than `speed × 200 ms`. At 40 km/h
the car moves about 2.2 m per frame, so 25 m takes about 11 frames. The scenarios show the approach in
5–6 frames to keep 20 frames per scenario. The rules use only `rel_dist`, so the decisions do not change.
After the car passes an element, its distance behind grows at the same pace, and the element stays in the
frames until it is beyond its ban zone (25 m, or 50 m for the railway crossing). So an element never
disappears from the sensors while the law still bans stopping because of it.

## 7. Decision time

Method: 10 runs of each scenario, one value per frame (`<M> AGENT Decision time`), mean and standard
deviation. Raw values: `timing.csv`. Summary: `timing.md`. Measured on a Linux PC with FuzzyCLIPS (before the R11 rule was added; one more rule does not change the order of magnitude):

| Scenario | Mean | Std dev | Max |
|---|---|---|---|
| 1 | 59.7 µs | 13.2 µs | 104 µs |
| 2 | 65.9 µs | 16.5 µs | 140 µs |
| 3 | 67.9 µs | 14.8 µs | 139 µs |
| 4 | 64.3 µs | 16.6 µs | 136 µs |
| 5 | 61.1 µs | 12.6 µs | 122 µs |
| 6 | 59.1 µs | 11.2 µs | 114 µs |

Relation to speed: distance travelled during the decision = `v × t`. At 50 km/h (13.9 m/s) and 140 µs
this is **≈ 2 mm**. The sensors are the slow part: 166 ms (camera + classifier) is **≈ 2.3 m** at 50 km/h.
Total latency ≈ 166 ms + 0.14 ms. The largest ban zone is 50 m (railway crossing) and the smallest
is 25 m, so the car gets the answer well before it reaches the zone.

## 8. Contributions

Fill in with the team names.

| Part | Student |
|---|---|
| Scenarios 1–3, rules R1–R5 | … |
| Scenarios 4–6, rules R6–R11 | … |
| Decision rules, test and timing scripts | … |
| Documentation | … |

