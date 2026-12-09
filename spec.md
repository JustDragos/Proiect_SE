# Specification — Stopping & Parking Expert System

> Course project, Expert Systems (Sisteme Expert), year IV.
> Maneuver: **oprire + staționare** (stopping + parking).
> Reference implementation this project builds on: the overtaking expert system
> (code in `Overtaking-Expert-System/`).
> The analysis of that system is kept in [docs/spec-overtaking-reference.md](docs/spec-overtaking-reference.md).

This document specifies what the new system must do. Everything marked **(inherited)** is reused unchanged from
the overtaking system; everything marked **(new)** has to be written.

---

## 1. Purpose

A rule-based **driving agent** for an autonomous car, written in **CLIPS**. At every time frame it receives the
facts produced by the car's sensors and answers two questions:

1. Is **stopping** (oprire) allowed here and now?
2. Is **parking** (staționare) allowed here and now?

The decision is based on a **simplified** version of the current Romanian traffic law, HG 1391/2006 art. 142–143 (11 rules, §6).

### 1.1 Definitions used by the system

| Term | Meaning (simplified from the Romanian code) |
|---|---|
| **Oprire** (stopping) | Voluntary immobilisation of the vehicle for a short time (≤ 5 min), e.g. to let people get in/out or to load/unload, with the driver staying at the vehicle. |
| **Staționare** (parking) | Voluntary immobilisation longer than 5 min, or with the driver leaving the vehicle. |
| Relation | Every place where **stopping is prohibited**, **parking is prohibited too**. Some places prohibit only parking. |

The agent does not receive the intended duration; it reports the status of **both** maneuvers for every frame.

## 2. Course requirements (from the lecture notes)

### 2.1 Data model

| Requirement | How it is met |
|---|---|
| Input is a series of **frames** (clips); a frame is one instant holding a set of **facts** (sensor readings). | A frame is a file of `sensor_fact` facts **(inherited)**. |
| Facts are *object – property – value* (e.g. "object 1 is a car", "object 1 relative position left", "distance from object 2"). | Same fact shape **(inherited)**, new vocabulary (§5). |
| Each **folder** is one **test scenario** holding *k* frames. | `percepts/sceneN/t1.clp … tk.clp`. |
| **3 scenarios per student, 20–30 frames per scenario.** | **6 scenarios × 20 frames** (§7). The overtaking project only had 10. |
| After the first frame is processed it is removed from working memory; intermediate data may be kept. | Percepts of frame *t* are retracted before *t+1* is loaded **(inherited)**. |
| Sensors have a **transfer time**; the car's **speed** is a per-frame sensor reading. | Timings in §4; `speed_kmh` is a per-frame fact (§5) and is used in the timing analysis (§8). |

### 2.2 Rules

* Model the traffic rules: given the frame, is the maneuver permitted?
* Simplifying assumption allowed: the maneuver is **permitted by default** and rules only veto it.
* The rules are in `Working Decisions/RULES.clp` (module `AGENT`); `Working Decisions/AGENT.clp` holds the rest of the agent (timer, copying sensor facts, printing *allowed / prohibited*, cleanup).

### 2.3 Performance

* Measure the response time: debug mode on, decision time recorded per frame, **average decision time** over
  repeated runs, and relate it to the car's speed (§8).

### 2.4 Documentation (the deliverable)

* Sensors needed and their response times.
* **Syntax of the facts** and how to interpret the data.
* **Individual contributions** (rule *x* by student *k*, scenario *y* by student *l*).
* External references / bibliography, stating where each was used.

### 2.5 Grading order

1. Model the scenarios → model the facts.
2. Model the rules.
3. Documentation.

The project is run and checked for correct inference. **Submit on Moodle: documentation only**, file named
`nume_prenume`, **before the summer holiday**.

## 3. System architecture

Same three-module CLIPS design as the overtaking system **(inherited)**.

```
            ┌────────────────────────── MAIN ──────────────────────────┐
            │  secventa (PERCEPT-MANAGER AGENT)  — rotates, asserts tic │
            └───────────────┬───────────────────────────┬──────────────┘
                   focus     │                           │ focus
                             ▼                           ▼
              ┌──────────────────────────┐   ┌───────────────────────────────┐
              │     PERCEPT-MANAGER      │   │             AGENT             │
              │ delete old sensor_fact    │   │ percepts → moment beliefs     │
              │ timp := timp + 1         │──▶│ veto rules → stop-banned /    │
              │ load-facts t<timp>.clp   │   │              park-banned      │
              └──────────────────────────┘   │ decide + print both maneuvers │
                                             │ print decision time, cleanup  │
                                             └───────────────────────────────┘
```

| Module | Role |
|---|---|
| `MAIN` | Rotates focus between the other modules via `secventa`; asserts `tic` when handing control to `PERCEPT-MANAGER`. |
| `PERCEPT-MANAGER` | Clears the previous frame, increments `timp`, runs `(load-facts "<dir>/t<timp>.clp")`. |
| `AGENT` | Reasoning, decision output, housekeeping, timing. |

### 3.1 Agent cycle (priorities) — what changes

| Salience | Rule | Status |
|---|---|---|
| 96 | `start-decision-timer` — `(tstart (time))` | inherited |
| 93 | `copy-sensor-facts-into-beliefs` — each `sensor_fact` → `belief` of type `moment` | inherited |
| 89 | `open-decisions-for-this-frame` — asserts nothing banned; both maneuvers *allowed* by default | **new** (replaces `initCycle-overtaking`) |
| 0 | veto rules R1–R11 (§6) — assert `stop-banned` or `park-banned` | **new** |
| −10 | `decide-stopping` / `decide-parking` — turn the bans into the two decisions (§3.2) | **new** |
| −50 | `print-decisions` — print one line per maneuver in `(ASK …)` | adapted |
| −85 | `clear-frame-beliefs` | inherited |
| −92 | `print-decision-time` — print decision time | inherited |

### 3.2 Decision logic (new)

Veto rules **do not retract the default**. They only assert an intermediate belief, so several rules can fire
on the same frame without racing for the same fact (the overtaking design retracts one shared *allowed* fact):

```clips
(belief (lifetime moment) (property stop-banned) (value yes) (object ?cause))   ; stopping and parking banned
(belief (lifetime moment) (property park-banned) (value yes) (object ?cause))   ; parking only
```

`?cause` is the object (e.g. `thing2`) that triggered the ban, so the output can explain itself in debug mode.

| Condition | `stopping-maneuver` | `parking-maneuver` |
|---|---|---|
| a `stop-banned` belief exists | prohibited | prohibited |
| only `park-banned` exists | allowed | prohibited |
| neither | allowed | allowed |

Control facts: `(ASK stopping-maneuver)` and `(ASK parking-maneuver)` in `Working Decisions/AGENT.clp`
(the file already supports several `ASK` facts). Output lines:

```
AGENT stopping-maneuver allowed
AGENT parking-maneuver prohibited
```

Termination is the same as before: `(run ?*totalNrRules*)` with a per-scenario firing budget
**(inherited; to be recounted)** — see §11.

### 3.3 Why the rules are in their own file (`RULES.clp`)

The traffic rules (R1–R11, the four decision rules and the `open-decisions-for-this-frame` rule) were moved out of
`AGENT.clp` into `Working Decisions/RULES.clp`. They still belong to module `AGENT` (every rule is named
`AGENT::…`), so no behaviour changed: all six scenarios still match their expected results frame by frame.

Reasons:

* **The agent has other jobs than checking rules.** Timing, copying sensor facts into beliefs, printing and
  cleanup are about *how the agent runs*; R1–R11 are about *what the law says*. Mixing them made `AGENT.clp`
  long and hid the parts that are not rules.
* **Room to grow.** New agent behaviour (more time measurement, new outputs, persistent beliefs, §12) can be added
  to `AGENT.clp` or to new files without touching the law.
* **Easier to navigate.** To change or review a legal rule one opens one file, and the rule list of §6 maps directly
  to `RULES.clp`.
* **Fewer merge conflicts.** Rule edits and plumbing edits no longer collide in the same file.
* **Load order.** `go` loads `AGENT.clp` first (module, template, globals), then `RULES.clp`, because the rules use
  the module and the `belief` template defined there.

## 4. Sensors

Reused from the overtaking project **(inherited)**. A frame is extracted every **200 ms**; a scenario is
**20 frames = 4 s**. Timings from the original documentation; row/timing pairing recovered from PDF text
extraction order.

| Sensor | Purpose for stop/park | Response time |
|---|---|---|
| Rangefinder laser / LiDAR | distance to crossings, stations, obstacles, vehicles | < 5 ms |
| Ultrasonic sensors in mirrors | free space along the **right kerb**, blind spots | < 1 ms |
| Stereo-vision camera (front and rear) | max road depth → visibility; kerb and markings | 10–30 ms |
| PPP or RTK positioning | position (precision of centimetres) | < 5 ms |
| Advanced map system | static restrictions from position: stations, crossings, signs | 5 ms + 150 ms |
| Gyroscope | road slope / inclination | < 1 ms |
| Front camera + deep-learning classifier | classifies signs, stations, crossings, tracks | 16 ms + 150 ms |
| **Speed sensor** (new) | speed of our own car, one value per frame | not specified — to be documented |

Assumptions:

* Distances and visibility are in **centimetres**; speed in **km/h**.
* If the rangefinder reports its maximum distance, there is nothing nearby.
* Detected **free space** on the right is automatically large enough for the car (≥ 3.5 m long, as in the original).
* Buffers signal entry onto a bridge, a viaduct, under a bridge or into a tunnel.
* `object` can be any object name (`thing1`, `thing2`, …).

## 5. Fact syntax

### 5.1 Templates **(inherited structure, fields renamed for readability)**

```clips
(deftemplate PERCEPT-MANAGER::sensor_fact (slot object) (slot property) (slot value))
(deftemplate AGENT::belief (slot lifetime) (slot property) (slot value) (slot object))   ; lifetime: moment
(deftemplate PERCEPT-MANAGER::timp (slot valoare))
(deftemplate MAIN::tic)
```

### 5.2 Frame file layout

```clips
(sensor_fact (object frame)   (property is_a)      (value frame))      ; the frame
(sensor_fact (object own_car) (property is_a)      (value own_car))    ; the car itself  (new)
(sensor_fact (object own_car) (property speed_kmh) (value 40))         ; km/h            (new)
(sensor_fact (object thing1)  (property part_of)   (value frame))
(sensor_fact (object thing1)  (property is_a)      (value road_elem))
… further properties of thing1 …
```

### 5.3 Properties by category

Dominant change versus the overtaking system: fewer vehicle facts, more road-element and sign facts.

**`is_a own_car`** (new) — the car. `speed_kmh`: number, km/h.

**`is_a road_elem`** — stereo camera + DL classifier + maps

| `pname` | `pval` |
|---|---|
| `distance_cm` | number (cm); `0` = the car is on/at the element |
| `position` | `front`, `back`, `left`, `right`, `right_front`. Elements with `back` are already passed; the law bans stopping before **and after** intersections, crossings and stations, so they still trigger R1–R4 while closer than the threshold. |
| `type` | `intersection`\*, `crosswalk`, `railway_level_crossing`, `tram_station`, `tram_station_without_shelter`, `bus_station` |

\* Unlike the overtaking system, intersections are modelled as a plain `road_elem` of type `intersection`; the
`is_road` / `is_driven` attributes are not needed for stop/park.

**`is_a road_nature`** — rangefinder + gyroscope + maps + stereo camera

| `pname` | `pval` |
|---|---|
| `visibility_cm` | number (cm) |
| `type` | `curve`, `slope`, `fog`, `bridge`, `under_bridge`, `viaduct`, `tunnel` |

*Use `road_nature` exactly — the hyphenated `road-nature` in the old overtaking data must not be copied.*

**`is_a road_attribute`** — gyroscope + maps + DL classifier

| `pname` | `pval` |
|---|---|
| `distance_cm` | number (cm), optional |
| `position` | for `free_space`: `right` (the kerb side the car would stop on) |
| `type` | `tram_tracks`, `no_stopping_sign`, `no_parking_sign` (= car inside the sign's zone, art. 66 (6)), `end_of_no_stopping_zone`, `end_of_no_parking_zone`, `free_space`, `discontinuous_strip`, `continuous_strip` |

**`is_a vehicle`** — kept for realism (parked cars, traffic) but **not used** by any rule in this version
(`type car`, `bus`, `tram`, …; `position`, `distance_cm`).

Rule of thumb for modelling a frame: *to forbid something, a sensor must report it; the absence of
`free_space` on the right is itself a reportable condition (R10).*

## 6. Rule base (simplified Romanian law) — 11 rules

All rules live in `AGENT` (`Working Decisions/RULES.clp`). Each fires when its pattern matches in the current frame and
asserts a ban belief (§3.2). Distances use the sensor's centimetres. Thresholds come from the current law.
Legal source: HG 1391/2006 (regulation for OUG 195/2002), art. 142 (stopping banned) and art. 143 (parking banned),
consolidated text of 19.07.2024: https://legislatie.just.ro/Public/DetaliiDocument/285008 ; OUG 195/2002 art. 63
(definitions, 5 minutes, stand at the edge), consolidated text of 06.11.2026:
https://legislatie.just.ro/Public/DetaliiDocument/315458 . Every place where stopping is banned bans parking too (art. 143 a).

| # | Rule name | Situation | Condition on beliefs | Stopping | Parking |
|---|---|---|---|---|---|
| R1 | `R1-no-stopping-near-intersection` | Intersection (art. 142 f) | `road_elem` type `intersection`, `position` ∈ {front, back}, `distance_cm` < 2500 (25 m) | ✗ | ✗ |
| R2 | `R2-no-stopping-near-crosswalk` | Pedestrian crossing (art. 142 e) | `road_elem` type `crosswalk`, `position` ∈ {front, back}, `distance_cm` < 2500 | ✗ | ✗ |
| R3 | `R3-no-stopping-near-railway-crossing` | Railway level crossing (art. 142 b) | `road_elem` type `railway_level_crossing`, `position` ∈ {front, back}, `distance_cm` < 5000 (50 m) | ✗ | ✗ |
| R4 | `R4-no-stopping-near-public-transport-stop` | Tram / bus station (art. 142 g) | `road_elem` type `tram_station`, `tram_station_without_shelter` or `bus_station`, `position` ∈ {front, right_front, back}, `distance_cm` < 2500 | ✗ | ✗ |
| R5 | `R5-no-stopping-on-tram-tracks` | Tram tracks on the carriageway (art. 142 l) | `road_attribute` type `tram_tracks` | ✗ | ✗ |
| R6 | `R6-no-stopping-on-bridge-or-in-tunnel` | Bridge, under a bridge / overpass, viaduct (art. 142 c), tunnel (art. 141 (7)) | `road_nature` type ∈ {`bridge`, `under_bridge`, `viaduct`, `tunnel`} | ✗ | ✗ |
| R7 | `R7-no-stopping-when-visibility-under-50m` | Visibility under 50 m (art. 142 d) | any `road_nature` (curve, slope, fog, …) with `visibility_cm` < 5000 | ✗ | ✗ |
| R8 | `R8-no-stopping-in-no-stopping-zone` | Inside a "no stopping" sign zone (art. 142 a, art. 66 (6)) | `road_attribute` type `no_stopping_sign` | ✗ | ✗ |
| R9 | `R9-no-parking-in-no-parking-zone` | Inside a "no parking" sign zone (art. 143 b, art. 66 (6)) | `road_attribute` type `no_parking_sign` | ✓ | ✗ |
| R10 | `R10-no-stopping-without-free-kerb-space` | No room at the kerb (OUG art. 63 (5)) | the frame contains **no** `road_attribute` `free_space` with `position right` | ✗ | ✗ |
| R11 | `R11-no-parking-on-slope` | Slope (art. 143 e) | `road_nature` type `slope`, any visibility | ✓ | ✗ |

✗ = banned (assert `stop-banned` for ✗/✗ rows, `park-banned` for R9 and R11), ✓ = unaffected.
Default (§3.1): both maneuvers allowed when no rule fires.

Notes on the design choices:

* **Fog** bans stopping only through R7, when visibility is under 50 m; scenario 5 has fog above 50 m (no ban)
  and fog under 50 m (ban). Tunnels are banned by art. 141 (7), in R6.
* A sign percept means the car is **inside the sign's zone**, as reported by the map system: from the sign to the
  next intersection or to a sign announcing the end of that prohibition (HG 1391/2006 art. 66 (6)). It is not
  the sign seen at a distance. In the scenarios the zone ends with the same sign carrying an "end of zone"
  panel (`end_of_no_stopping_zone` / `end_of_no_parking_zone`), which no rule needs to read. The general
  "end of all restrictions" sign is not used: it only ends restrictions on moving vehicles.
* R10 mirrors the "negated pattern" used in the overtaking rules (`not … free_space`).
* Rules R1–R4 ban **before and after** the element (`front` or `back`) while it is closer than the threshold.
* Other cases of art. 142–143 (roundabouts, no-overtaking sections, double parking, driveways, reserved lanes,
  roads narrower than 6 m, …) are intentionally left out to keep the code to 11 rules; see §12.

## 7. Scenarios and expected results

6 scenarios (3 per student) of **20 frames** each. Each frame has one decision pair. Notation: **S** = stopping,
**P** = parking; `Y` allowed, `N` prohibited. Unless a row says otherwise a `free_space right` is present in every
frame and the car drives at 30–50 km/h. A segment lists the frames it covers and the rule that causes the result.

| # | Story | Frames → (S, P), cause |
|---|---|---|
| 1 | **Residential street.** Free kerb, then a "no parking" sign, then free again. | 1–6 → Y,Y · 7–12 → **Y,N** (R9, no-parking zone) · 13 → Y,Y (end-of-zone sign closes the zone) · 14–20 → Y,Y (17–20: crosswalk > 25 m ahead, decoy) |
| 2 | **Junction and crossing.** Intersection ahead, passed, then a pedestrian crossing. | 1–4 → Y,Y · 5–13 → **N,N** (R1, intersection < 25 m ahead or behind) · 14 → Y,Y · 15–20 → **N,N** (R2, crosswalk < 25 m ahead or behind) |
| 3 | **Public transport.** Tram station ahead, then tram tracks, then a bus station. | 1–5 → Y,Y · 6–16 → **N,N** (R4, tram station < 25 m ahead or behind; 12–14 also R5, tracks) · 17 → Y,Y · 18–20 → **N,N** (R4, bus station) |
| 4 | **Level crossing and bridge.** Slope, railway crossing, then a bridge. | 1–3 → **Y,N** (R11, slope) · 4–14 → **N,N** (R3, crossing < 50 m ahead or behind) · 15 → Y,Y · 16–19 → **N,N** (R6, bridge) · 20 → Y,Y |
| 5 | **Mountain road.** Curve with low visibility, fog, a slope, a viaduct, then a tunnel. | 1–4 → Y,Y · 5–9 → **N,N** (R7, curve, visibility 3000) · 10–11 → Y,Y (light fog, visibility 7000, **no rule** — decoy) · 12 → **N,N** (R7, thick fog, visibility 3000) · 13–15 → **Y,N** (R11, slope) · 16–17 → **N,N** (R7 + R11, slope, visibility 2000) · 18–19 → **N,N** (R6, viaduct) · 20 → **N,N** (R6, tunnel) |
| 6 | **Busy kerb.** Parked cars fill the kerb (no free space), then a free kerb with a "no stopping" sign, then free, then a "no parking" sign. | 1–4 → Y,Y · 5–9 → **N,N** (R10, no `free_space right`) · 10–13 → **N,N** (R8 zone, free space present) · 14 → Y,Y (end-of-zone sign closes the zone) · 15–16 → Y,Y · 17–20 → **Y,N** (R9 zone) |

Coverage: every rule R1–R11 is the cause of at least one segment (R9 twice).

Acceptance: running a scenario prints, per frame, the two lines `AGENT stopping-maneuver …` and
`AGENT parking-maneuver …`, and both values equal the table. The textual description + the per-frame expected
result go into `scenes/scenariul N` (as before), one frame per entry, so they can later be compared automatically.

## 8. Performance measurement

* `?*measure-time*` enables a `<M> AGENT Decision time: x sec.` line per frame (inherited; `start-decision-timer` at
  salience 96 → `print-decision-time` at −92).
* Method (inherited from `DocuSE.ods`): 10 runs per frame per scenario; mean and standard deviation per frame,
  then per scenario. For 20-frame scenarios the sheet needs 20 rows per scenario.
* Baseline from the overtaking system: **~2×10⁻⁵ s … 1.2×10⁻⁴ s** per frame. The stop/park system does two
  decisions and a slightly larger fact vocabulary, so expect the same order of magnitude.
* **Speed-aware check (new, required by the course notes):** distance the car covers while the agent decides is
  `d = v × t_decision`. At 50 km/h (13.9 m/s) and 120 µs this is ≈ 1.7 mm; the dominant delays are the sensors
  (up to 150 ms + 16 ms for the classifier path ≈ 2.3 m at 50 km/h), which must be reported next to the decision
  time to judge whether the car can still stop before a banned zone. The documentation reports, per scenario,
  the largest ban threshold (50 m for a railway crossing) against this total latency.

## 9. How to run

Requires CLIPS 6.x. From the project folder:

```
CLIPS> (batch "go")
```

`go` clears the environment, loads the module files in dependency order (`Working Decisions/MAIN.clp`,
`PERCEPT-MANAGER.clp`, `AGENT.clp` — one file per module, each with its module definition, templates, globals,
rules and initial facts — then `RULES.clp`, the traffic rules of module `AGENT`), then `(reset)` and `(run ?*totalNrRules*)`.

Choose a scenario with `./run.sh N`, or by editing `?*perceptsDir*` (`./percepts/sceneN/`) in
`Working Decisions/PERCEPT-MANAGER.clp`. `?*totalNrRules*` (in `MAIN.clp`) is only a safety cap; the run halts by itself.

Debug output has one switch, `?*debug*` (in `MAIN.clp`, imported by the other modules); `?*measure-time*` (in `AGENT.clp`) controls the decision-time line.

## 10. Planned repository layout

```
spec.md                                   this document
docs/spec-overtaking-reference.md         analysis of the original overtaking system
Overtaking-Expert-System/                 original code (reference, unchanged)
StopPark-Expert-System/                   new system (to be created)
  go, run.sh                              entry points
  Working Decisions/MAIN.clp              module MAIN
  Working Decisions/PERCEPT-MANAGER.clp   module PERCEPT-MANAGER (halts when the next frame is missing)
  Working Decisions/AGENT.clp             module AGENT: timer, sensor facts -> beliefs, printing, cleanup, ASK facts
  Working Decisions/RULES.clp             module AGENT: the traffic rules R1–R11 + decision rules (new)
  percepts/scene1..6/t1..t20.clp          frames (new)
  scenes/scenariul 1..6                   scenario text + expected result per frame (new)
  docs: documentation (PDF) + timing spreadsheet
```

## 11. Lessons from the overtaking implementation to avoid

Details in [docs/spec-overtaking-reference.md](docs/spec-overtaking-reference.md) §11.

| Problem in the original | What to do here |
|---|---|
| Typos in fact values (`interection`, `bumpy` vs `bumpy_road`, `road-nature`, strip names in two orders) made rules silently dead. | Fix a vocabulary list (§5), reuse it verbatim in rules and frames; check every rule against at least one frame. |
| Shared `allowed` fact retracted by each veto rule. | Ban beliefs + separate decision rules (§3.2). |
| `?*totalNrRules*` hand-counted and edited per scenario. | Recount for the new rule set; better, stop the run when no frame file exists for `timp`. |
| Scenario switched by editing two lines in the old `headers.clp`. | Keep, or take the scenario name as a parameter of `go`. |
| Expected results only in prose, compared by eye. | Keep one expected `(S,P)` pair per frame in `scenes/` so a diff can check them. |
| 10 frames per scenario. | 20 frames (course requirement). |

## 12. Possible extensions (out of scope for the 11 rules)

* Vehicle-based rules: double parking, stopping in front of a driveway/gate, bus-only lane.
* Fire hydrant, taxi stand, disabled-person bay.
* Using the stopping duration as an input fact (`(request stopping 3min)`).
* Persistent beliefs across frames (`lifetime fluent`): "a ban seen 1 s ago and not yet passed".
* A speed-based feasibility rule (can the car actually stop before the zone?).

## 13. Contributions

To be filled in per the notes (rule *x* by student *k*, scenario *y* by student *l*). Suggested split for a
two-person team: scenarios 1–3 and rules R1–R5 for the first student, scenarios 4–6 and rules R6–R11 for the
second; documentation sections written by whoever wrote the corresponding part, measurements shared.

## 14. Deliverables

| Deliverable | Status |
|---|---|
| Scenarios and facts | to do (6 × 20 frames; §7 gives the design) |
| Rules | to do (R1–R11 + decision rules; §6) |
| Documentation (PDF, Moodle, `nume_prenume`) | to do; based on this spec |
| Deadline | before the summer holiday |

## References

1. *OUG 195/2002 privind circulația pe drumurile publice (Codul rutier)* and its application regulation — the
   sections on stopping and parking (oprirea și staționarea): HG 1391/2006 art. 142–143 (consolidated 19.07.2024,
   https://legislatie.just.ro/Public/DetaliiDocument/285008) and OUG 195/2002 art. 63 (consolidated 06.11.2026,
   https://legislatie.just.ro/Public/DetaliiDocument/315458). Used for rules R1–R11.
2. Overtaking Expert System (reference implementation in `Overtaking-Expert-System/`) — architecture, fact
   syntax, timing method.
3. CLIPS 6.x reference manual (modules, salience, `load-facts`, `time`).
4. Time-measurement technique credited in `Working Decisions/AGENT.clp` (`start-decision-timer`): Portik Annamaria & Stan Lavinia, CTI 2019.
