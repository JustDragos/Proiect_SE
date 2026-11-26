;;----------------------------------------------------------------------
;;
;;  DRIVER-AGENT: stopping (oprire) and parking (stationare) validation
;;
;;  Simplified Romanian traffic code, 10 veto rules R1-R10.
;;  Both maneuvers are allowed by default. A veto rule does not retract
;;  anything: it only asserts a ban belief
;;      stop-banned  -> stopping AND parking prohibited
;;      park-banned  -> parking prohibited only
;;  The decision rules (salience -10) turn the bans into the two answers.
;;  bel_pobj of a ban = the object that caused it (visible in debug mode).
;;
;;----------------------------------------------------------------------

;
; Mandatory rule: start of the agent cycle
;
(defrule AGENT::initCycle-stop-park
    (declare (salience 89))
    (timp (valoare ?t))
=>
    (if (eq ?*ag-in-debug* TRUE) then
        (printout t "    <D>initCycle-stop-park t=" ?t ": stopping and parking allowed by default" crlf))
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

; R1 - intersection ahead, closer than 25 m
(defrule AGENT::R1-intersectie
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval intersection))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R1-intersectie stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R2 - pedestrian crossing ahead, closer than 25 m
(defrule AGENT::R2-trecere_pietoni
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval crosswalk))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R2-trecere_pietoni stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R3 - railway level crossing ahead, closer than 50 m
(defrule AGENT::R3-trecere_cale_ferata
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval railway_level_crossing))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 5000)))
=>
    (debug-ban R3-trecere_cale_ferata stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R4 - tram or bus station ahead, closer than 25 m
(defrule AGENT::R4-statie_transport_public
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval tram_station|tram_station_without_shelter|bus_station))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front|right_front))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R4-statie_transport_public stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R5 - tram tracks on the carriageway
(defrule AGENT::R5-linii_tramvai
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_attribute))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval tram_tracks))
=>
    (debug-ban R5-linii_tramvai stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R6 - on a bridge, under a bridge or in a tunnel
(defrule AGENT::R6-pasaj_pod_tunel
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_nature))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval bridge|under_bridge|tunnel))
=>
    (debug-ban R6-pasaj_pod_tunel stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R7 - curve or slope with visibility under 50 m (fog alone does not ban)
(defrule AGENT::R7-vizibilitate_redusa
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_nature))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval curve|slope))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_visibility) (bel_pval ?v&:(numberp ?v)&:(< ?v 5000)))
=>
    (debug-ban R7-vizibilitate_redusa stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R8 - "no stopping" sign
(defrule AGENT::R8-semn_oprire_interzisa
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_attribute))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval no_stopping_sign))
=>
    (debug-ban R8-semn_oprire_interzisa stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R9 - "no parking" sign: parking only
(defrule AGENT::R9-semn_stationare_interzisa
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_attribute))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval no_parking_sign))
=>
    (debug-ban R9-semn_stationare_interzisa park-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname park-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R10 - no free space at the right kerb
(defrule AGENT::R10-fara_loc_pe_dreapta
    (timp (valoare ?t))
    (decision-pending stopping)   ; only while the frame is being decided, not after cleanup
    (not (and (ag_bel (bel_type moment) (bel_pobj ?o) (bel_pname has_type) (bel_pval free_space))
              (ag_bel (bel_type moment) (bel_pobj ?o) (bel_pname rel_pos) (bel_pval right))))
=>
    (debug-ban R10-fara_loc_pe_dreapta stop-banned kerb)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj kerb)))
)

;;--------------------------- decision rules ---------------------------

(defrule AGENT::decide-stopping-prohibited
    (declare (salience -10))
    ?d <- (decision-pending stopping)
    (exists (ag_bel (bel_type moment) (bel_pname stop-banned)))
=>
    (assert (ag_bel (bel_type moment) (bel_pname stopping-maneuver) (bel_pval prohibited)))
    (retract ?d)
)

(defrule AGENT::decide-stopping-allowed
    (declare (salience -10))
    ?d <- (decision-pending stopping)
    (not (ag_bel (bel_type moment) (bel_pname stop-banned)))
=>
    (assert (ag_bel (bel_type moment) (bel_pname stopping-maneuver) (bel_pval allowed)))
    (retract ?d)
)

(defrule AGENT::decide-parking-prohibited
    (declare (salience -10))
    ?d <- (decision-pending parking)
    (exists (ag_bel (bel_type moment) (bel_pname stop-banned|park-banned)))
=>
    (assert (ag_bel (bel_type moment) (bel_pname parking-maneuver) (bel_pval prohibited)))
    (retract ?d)
)

(defrule AGENT::decide-parking-allowed
    (declare (salience -10))
    ?d <- (decision-pending parking)
    (not (ag_bel (bel_type moment) (bel_pname stop-banned|park-banned)))
=>
    (assert (ag_bel (bel_type moment) (bel_pname parking-maneuver) (bel_pval allowed)))
    (retract ?d)
)
