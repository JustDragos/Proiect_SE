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
| `AGENT` | Copies percepts into beliefs, applies the rules (in `RULES.clp`), prints the decisions and the decision time, deletes the frame beliefs. |

Order of the rules in one frame (salience):

| Salience | Rule | Job |
|---|---|---|
| 96 | `start-decision-timer` | start timer |
| 93 | `copy-sensor-facts-into-beliefs` | each `sensor_fact` → `belief` of type `moment` |
| 89 | `open-decisions-for-this-frame` | asserts `(decision-pending stopping)` and `(decision-pending parking)` |
| 0 | R1 … R11 | assert `stop-banned` or `park-banned` beliefs |
| −10 | `decide-*` (4 rules) | turn the bans into the two answers; each uses up its `decision-pending` token |
| −50 | `print-decisions` | prints `AGENT stopping-maneuver …` and `AGENT parking-maneuver …` |
| −85 | `clear-frame-beliefs` | deletes the beliefs of the frame |
| −92 | `print-decision-time` | prints the decision time |

The veto rules never delete a shared "allowed" fact (the overtaking design did that). They only add a
ban. So several rules can fire on the same frame without conflict. The `decision-pending` token makes
each decision rule fire exactly one time per frame; without it the decision fires again after the
cleanup deletes the bans.

| Beliefs present | stopping | parking |
|---|---|---|
| a `stop-banned` | prohibited | prohibited |
| only `park-banned` | allowed | prohibited |
| none | allowed | allowed |

### Why the rules are in a separate file

The traffic rules (R1–R11, the four `decide-*` rules and `open-decisions-for-this-frame`) are in
`Working Decisions/RULES.clp`; `AGENT.clp` keeps the rest of the agent (module definition, belief template,
timer, copying sensor facts, printing, cleanup, `ASK` facts). Both files define module `AGENT`, so the behaviour is
the same as before the split. We did it because the agent does more than check rules (timing, output), a legal rule
is now easy to find and review in one file, new agent behaviour can be added without touching the law, and rule
edits no longer conflict with plumbing edits. `go` loads `AGENT.clp` first, then `RULES.clp`, since the rules use
the module and the `belief` template defined in `AGENT.clp`.

## 3. Sensors and response times

Inherited from the overtaking documentation. A frame is extracted every 200 ms.

| Sensor | Gives us | Response time |
|---|---|---|
| Rangefinder laser / LiDAR | distance to crossings, stations, vehicles (`distance_cm`) | < 5 ms |
| Ultrasonic sensors in the mirrors | free space at the right kerb (`free_space`) | < 1 ms |
| Stereo camera (front + rear) | visibility depth (`visibility_cm`), kerb, markings | 10–30 ms |
| PPP / RTK positioning | position, cm precision | < 5 ms |
| Map system | static restrictions from position: stations, crossings, bridges, viaducts, tunnels, sign zones | 5 ms + 150 ms |
| Gyroscope | slope | < 1 ms |
| Front camera + deep-learning classifier | signs, stations, tram tracks, crossings | 16 ms + 150 ms |
| Speed sensor (wheel encoder / CAN bus) | speed of our own car, km/h, one value per frame | ≈ 10–20 ms (assumption) |

The slowest path is camera + classifier: **≈ 166 ms**.

## 4. Fact syntax

Every frame file holds facts of one template:

```clips
(deftemplate sensor_fact (slot object) (slot property) (slot value))
```

Read a fact as **object – property – value**: `(sensor_fact (object thing2) (property distance_cm) (value 1800))`
means "object thing2 is at 18 m". Units: distance and visibility in **cm**, speed in **km/h**.

Every frame starts with:

```clips
(sensor_fact (object frame)   (property is_a)      (value frame))     ; the frame
(sensor_fact (object own_car) (property is_a)      (value own_car))   ; our car
(sensor_fact (object own_car) (property speed_kmh) (value 40))        ; km/h
```

Then each object has `part_of frame`, an `is_a` class and properties:

| `is_a` | Properties | Values |
|---|---|---|
| `road_elem` | `type` | `intersection`, `crosswalk`, `railway_level_crossing`, `tram_station`, `tram_station_without_shelter`, `bus_station` |
| | `position` | `front`, `right_front`, `back` (`back` = already passed; still bans while closer than the threshold) |
| | `distance_cm` | number, cm |
| `road_nature` | `type` | `curve`, `slope`, `fog`, `bridge`, `under_bridge`, `viaduct`, `tunnel` |
| | `visibility_cm` | number, cm |
| `road_attribute` | `type` | `free_space`, `tram_tracks`, `no_stopping_sign`, `no_parking_sign` (= inside the sign's zone), `end_of_no_stopping_zone`, `end_of_no_parking_zone` |
| | `position` | `right` for `free_space` |
| | `distance_cm` | number, cm (optional) |
| `vehicle` | `type`, `position`, `distance_cm` | `car`, `bus`, `tram`, … — for realism only; no rule reads them |

The agent copies each percept into a belief with the same three values:
`(belief (lifetime moment) (object …) (property …) (value …))`.

## 5. Rules

| # | Rule | Fires when | Stop | Park | Law |
|---|---|---|---|---|---|
| R1 | `R1-no-stopping-near-intersection` | `intersection` in `front` or `back`, `distance_cm` < 2500 | ✗ | ✗ | art. 142 f (25 m from the corner) |
| R2 | `R2-no-stopping-near-crosswalk` | `crosswalk` in `front` or `back`, `distance_cm` < 2500 | ✗ | ✗ | art. 142 e (25 m before and after) |
| R3 | `R3-no-stopping-near-railway-crossing` | `railway_level_crossing` in `front` or `back`, `distance_cm` < 5000 | ✗ | ✗ | art. 142 b (50 m before and after) |
| R4 | `R4-no-stopping-near-public-transport-stop` | tram/bus station in `front`, `right_front` or `back`, `distance_cm` < 2500 | ✗ | ✗ | art. 142 g (25 m before and after) |
| R5 | `R5-no-stopping-on-tram-tracks` | `tram_tracks` present | ✗ | ✗ | art. 142 l (would block the tram) |
| R6 | `R6-no-stopping-on-bridge-or-in-tunnel` | `bridge`, `under_bridge`, `viaduct` or `tunnel` | ✗ | ✗ | art. 142 c, art. 141 (7) |
| R7 | `R7-no-stopping-when-visibility-under-50m` | any `road_nature` (curve, slope, fog, …) with `visibility_cm` < 5000 | ✗ | ✗ | art. 142 d |
| R8 | `R8-no-stopping-in-no-stopping-zone` | inside a `no_stopping_sign` zone | ✗ | ✗ | art. 142 a, zone art. 66 (6) |
| R9 | `R9-no-parking-in-no-parking-zone` | inside a `no_parking_sign` zone | ✓ | ✗ | art. 143 b, zone art. 66 (6) |
| R10 | `R10-no-stopping-without-free-kerb-space` | no `free_space` with `position right` in the frame | ✗ | ✗ | OUG art. 63 (5) (stand at the edge, parallel) |
| R11 | `R11-no-parking-on-slope` | `slope`, whatever the visibility | ✓ | ✗ | art. 143 e |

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

Known simplification: the distances in the frames go down faster than `speed_kmh × 200 ms`. At 40 km/h
the car moves about 2.2 m per frame, so 25 m takes about 11 frames. The scenarios show the approach in
5–6 frames to keep 20 frames per scenario. The rules use only `distance_cm`, so the decisions do not change.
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

