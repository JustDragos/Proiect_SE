# Stopping and Parking Expert System — Documentation

Course: Sisteme Expert. Maneuver: **oprire + staționare**.
Built on an earlier overtaking expert system.

## 1. What the system does

The agent gets one **frame** every 200 ms. A frame is a set of sensor facts. For each frame the agent
answers two questions:

* Is **stopping** (oprire, ≤ 5 min, driver stays at the car) allowed?
* Is **parking** (staționare, > 5 min or driver leaves) allowed?

Both are allowed by default. Ten veto rules (simplified Romanian traffic code) can forbid them.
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
| 0 | R1 … R10 | assert `stop-banned` or `park-banned` beliefs |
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
| Map system | static restrictions from position: stations, crossings, bridges, tunnels | 5 ms + 150 ms |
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
| | `rel_pos` | `front`, `right_front`, `back` (`back` = already passed, never bans) |
| | `rel_dist` | number, cm |
| `road_nature` | `has_type` | `curve`, `slope`, `fog`, `bridge`, `under_bridge`, `tunnel` |
| | `has_visibility` | number, cm |
| `road_attribute` | `has_type` | `free_space`, `tram_tracks`, `no_stopping_sign`, `no_parking_sign` |
| | `rel_pos` | `right` for `free_space` |
| | `rel_dist` | number, cm (optional) |
| `vehicle` | `has_type`, `rel_pos`, `rel_dist` | `car`, `bus`, `tram`, … — for realism only; no rule reads them |

The agent copies each percept into a belief with the same three values:
`(ag_bel (bel_type moment) (bel_pobj …) (bel_pname …) (bel_pval …))`.

## 5. Rules

| # | Rule | Fires when | Stop | Park |
|---|---|---|---|---|
| R1 | `R1-intersectie` | `intersection` in `front`, `rel_dist` < 2500 | ✗ | ✗ |
| R2 | `R2-trecere_pietoni` | `crosswalk` in `front`, `rel_dist` < 2500 | ✗ | ✗ |
| R3 | `R3-trecere_cale_ferata` | `railway_level_crossing` in `front`, `rel_dist` < 5000 | ✗ | ✗ |
| R4 | `R4-statie_transport_public` | tram/bus station in `front` or `right_front`, `rel_dist` < 2500 | ✗ | ✗ |
| R5 | `R5-linii_tramvai` | `tram_tracks` present | ✗ | ✗ |
| R6 | `R6-pasaj_pod_tunel` | `bridge`, `under_bridge` or `tunnel` | ✗ | ✗ |
| R7 | `R7-vizibilitate_redusa` | `curve` or `slope` with `has_visibility` < 5000 | ✗ | ✗ |
| R8 | `R8-semn_oprire_interzisa` | `no_stopping_sign` | ✗ | ✗ |
| R9 | `R9-semn_stationare_interzisa` | `no_parking_sign` | ✓ | ✗ |
| R10 | `R10-fara_loc_pe_dreapta` | no `free_space` with `rel_pos right` in the frame | ✗ | ✗ |

Fog alone does not ban stopping in this model (scenario 5 tests this). The distance thresholds are
modelling assumptions. Check them against the current traffic code before submission.

## 6. Scenarios

6 scenarios × 20 frames. Each `scenes/scenariul N` file lists, per frame, the expected answer
(`rezultat: oprire=permisa|interzisa, stationare=permisa|interzisa   (rezultat asteptat)`) and, above it,
the sensor readings of that frame (`senzori:`, Romanian description of the input facts). `tools/check.py` compares them with the
CLIPS output.

| # | Story | Frames → (stop, park), cause | Rules that fire |
|---|---|---|---|
| 1 | Residential street | 1–6 Y,Y · 7–12 Y,N (R9) · 13–20 Y,Y (crosswalk > 25 m: no ban) | R9 ×6 |
| 2 | Junction and crossing | 1–4 Y,Y · 5–9 N,N (R1) · 10–12 Y,Y · 13–17 N,N (R2) · 18–20 Y,Y | R1 ×5, R2 ×5 |
| 3 | Public transport | 1–5 Y,Y · 6–11 N,N (R4 tram) · 12–14 N,N (R5) · 15–17 Y,Y · 18–20 N,N (R4 bus) | R4 ×9, R5 ×3 |
| 4 | Level crossing and bridge | 1–3 Y,Y · 4–9 N,N (R3) · 10–12 Y,Y · 13–17 N,N (R6) · 18–20 Y,Y | R3 ×6, R6 ×5 |
| 5 | Mountain road | 1–4 Y,Y · 5–9 N,N (R7 curve) · 10–12 Y,Y (fog) · 13–15 Y,Y · 16–17 N,N (R7 slope) · 18–20 N,N (R6 tunnel) | R7 ×7, R6 ×3 |
| 6 | Busy kerb | 1–4 Y,Y · 5–9 N,N (R10) · 10–13 N,N (R8) · 14–16 Y,Y · 17–20 Y,N (R9) | R10 ×5, R8 ×4, R9 ×4 |

Result: **120 / 120 frames give the expected answer.** Every rule fires in at least one scenario.

Known simplification: the distances in the frames go down faster than `speed × 200 ms`. At 40 km/h
the car moves about 2.2 m per frame, so 25 m takes about 11 frames. The scenarios show the approach in
5–6 frames to keep 20 frames per scenario. The rules use only `rel_dist`, so the decisions do not change.

## 7. Decision time

Method: 10 runs of each scenario, one value per frame (`<M> AGENT Decision time`), mean and standard
deviation. Raw values: `timing.csv`. Summary: `timing.md`. Measured on a Linux PC with FuzzyCLIPS:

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
| Scenarios 4–6, rules R6–R10 | … |
| Decision rules, test and timing scripts | … |
| Documentation | … |

