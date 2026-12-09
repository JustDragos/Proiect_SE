;;======================================================================
;;
;;  TRAFFIC RULES of module AGENT  (loaded right after AGENT.clp)
;;
;;  The rules that decide whether STOPPING (oprire) and PARKING (stationare)
;;  are allowed. Both are allowed by default; the veto rules R1-R11 only add a
;;  ban belief (stop-banned = both prohibited, park-banned = parking only) and
;;  the decision rules turn the bans into the two answers.
;;
;;  They belong to module AGENT (every rule is named AGENT::...), so they see
;;  the same facts, globals and templates as the rest of the agent. The
;;  plumbing around them (timer, copying sensor facts, printing, cleanup)
;;  stays in AGENT.clp.
;;
;;  Contains: open-decisions-for-this-frame (priority 89), debug-ban helper,
;;            veto rules R1-R11 (priority 0), 4 decision rules (priority -10).
;;
;;======================================================================

;;---------------------------- start of the decision cycle ----------------------------

;
; Mandatory rule: start of the agent cycle
;
(defrule AGENT::open-decisions-for-this-frame
    (declare (salience 89))
    (timp (valoare ?t))
=>
    (if (eq ?*ag-in-debug* TRUE) then
        (printout t "    <D>open-decisions-for-this-frame t=" ?t ": stopping and parking allowed by default" crlf))
    ; one token per maneuver: each decision rule fires exactly once per frame
    (assert (decision-pending stopping) (decision-pending parking))
)

;
; Helper: print the cause of a ban in debug mode
;
(deffunction AGENT::debug-ban (?rule ?kind ?obj)
    (if (eq ?*ag-in-debug* TRUE) then
        (printout t "    <D>" ?rule " -> " ?kind " (cause " ?obj ")" crlf)))

;;---------------------------- veto rules ----------------------------

; R1 - intersection closer than 25 m, before or after it (HG 1391/2006 art. 142 f)
(defrule AGENT::R1-no-stopping-near-intersection
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_elem))
    (belief (lifetime moment) (object ?obj) (property type) (value intersection))
    (belief (lifetime moment) (object ?obj) (property position) (value front|back))
    (belief (lifetime moment) (object ?obj) (property distance_cm) (value ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R1-no-stopping-near-intersection stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R2 - pedestrian crossing closer than 25 m, before or after it (art. 142 e)
(defrule AGENT::R2-no-stopping-near-crosswalk
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_elem))
    (belief (lifetime moment) (object ?obj) (property type) (value crosswalk))
    (belief (lifetime moment) (object ?obj) (property position) (value front|back))
    (belief (lifetime moment) (object ?obj) (property distance_cm) (value ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R2-no-stopping-near-crosswalk stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R3 - railway level crossing closer than 50 m, before or after it (art. 142 b)
(defrule AGENT::R3-no-stopping-near-railway-crossing
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_elem))
    (belief (lifetime moment) (object ?obj) (property type) (value railway_level_crossing))
    (belief (lifetime moment) (object ?obj) (property position) (value front|back))
    (belief (lifetime moment) (object ?obj) (property distance_cm) (value ?d&:(numberp ?d)&:(< ?d 5000)))
=>
    (debug-ban R3-no-stopping-near-railway-crossing stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R4 - tram or bus station closer than 25 m, before or after it (art. 142 g)
(defrule AGENT::R4-no-stopping-near-public-transport-stop
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_elem))
    (belief (lifetime moment) (object ?obj) (property type) (value tram_station|tram_station_without_shelter|bus_station))
    (belief (lifetime moment) (object ?obj) (property position) (value front|right_front|back))
    (belief (lifetime moment) (object ?obj) (property distance_cm) (value ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R4-no-stopping-near-public-transport-stop stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R5 - tram tracks on the carriageway: a stopped car would block the tram (art. 142 l)
(defrule AGENT::R5-no-stopping-on-tram-tracks
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_attribute))
    (belief (lifetime moment) (object ?obj) (property type) (value tram_tracks))
=>
    (debug-ban R5-no-stopping-on-tram-tracks stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R6 - on a bridge, under a bridge / overpass, on a viaduct (art. 142 c) or in a tunnel (art. 141 (7))
(defrule AGENT::R6-no-stopping-on-bridge-or-in-tunnel
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_nature))
    (belief (lifetime moment) (object ?obj) (property type) (value bridge|under_bridge|viaduct|tunnel))
=>
    (debug-ban R6-no-stopping-on-bridge-or-in-tunnel stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R7 - visibility under 50 m, whatever the cause: curve, slope, fog (art. 142 d)
(defrule AGENT::R7-no-stopping-when-visibility-under-50m
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_nature))
    (belief (lifetime moment) (object ?obj) (property visibility_cm) (value ?v&:(numberp ?v)&:(< ?v 5000)))
=>
    (debug-ban R7-no-stopping-when-visibility-under-50m stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R8 - inside the zone of a "no stopping" sign (art. 142 a): from the sign to the next intersection
;      or a sign ending that prohibition (art. 66 (6)); the sensors report the zone, not just the sign
(defrule AGENT::R8-no-stopping-in-no-stopping-zone
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_attribute))
    (belief (lifetime moment) (object ?obj) (property type) (value no_stopping_sign))
=>
    (debug-ban R8-no-stopping-in-no-stopping-zone stop-banned ?obj)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object ?obj)))
)

; R9 - inside the zone of a "no parking" sign: parking only (art. 143 b, zone as in art. 66 (6))
(defrule AGENT::R9-no-parking-in-no-parking-zone
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_attribute))
    (belief (lifetime moment) (object ?obj) (property type) (value no_parking_sign))
=>
    (debug-ban R9-no-parking-in-no-parking-zone park-banned ?obj)
    (assert (belief (lifetime moment) (property park-banned) (value yes) (object ?obj)))
)

; R10 - no free space at the right kerb: the car must stop at the edge, parallel to it (OUG 195/2002 art. 63 (5))
(defrule AGENT::R10-no-stopping-without-free-kerb-space
    (timp (valoare ?t))
    (decision-pending stopping)   ; only while the frame is being decided, not after cleanup
    (not (and (belief (lifetime moment) (object ?o) (property type) (value free_space))
              (belief (lifetime moment) (object ?o) (property position) (value right))))
=>
    (debug-ban R10-no-stopping-without-free-kerb-space stop-banned kerb)
    (assert (belief (lifetime moment) (property stop-banned) (value yes) (object kerb)))
)

; R11 - on a slope: parking only, whatever the visibility (art. 143 e)
(defrule AGENT::R11-no-parking-on-slope
    (timp (valoare ?t))
    (belief (lifetime moment) (object ?obj) (property is_a) (value road_nature))
    (belief (lifetime moment) (object ?obj) (property type) (value slope))
=>
    (debug-ban R11-no-parking-on-slope park-banned ?obj)
    (assert (belief (lifetime moment) (property park-banned) (value yes) (object ?obj)))
)

;;--------------------------- decision rules ---------------------------

(defrule AGENT::decide-stopping-prohibited-when-stop-banned
    (declare (salience -10))
    ?d <- (decision-pending stopping)
    (exists (belief (lifetime moment) (property stop-banned)))
=>
    (assert (belief (lifetime moment) (property stopping-maneuver) (value prohibited)))
    (retract ?d)
)

(defrule AGENT::decide-stopping-allowed-when-no-stop-ban
    (declare (salience -10))
    ?d <- (decision-pending stopping)
    (not (belief (lifetime moment) (property stop-banned)))
=>
    (assert (belief (lifetime moment) (property stopping-maneuver) (value allowed)))
    (retract ?d)
)

(defrule AGENT::decide-parking-prohibited-when-any-ban
    (declare (salience -10))
    ?d <- (decision-pending parking)
    (exists (belief (lifetime moment) (property stop-banned|park-banned)))
=>
    (assert (belief (lifetime moment) (property parking-maneuver) (value prohibited)))
    (retract ?d)
)

(defrule AGENT::decide-parking-allowed-when-no-ban
    (declare (salience -10))
    ?d <- (decision-pending parking)
    (not (belief (lifetime moment) (property stop-banned|park-banned)))
=>
    (assert (belief (lifetime moment) (property parking-maneuver) (value allowed)))
    (retract ?d)
)
