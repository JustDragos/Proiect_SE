;;======================================================================
;;
;;  MODULE AGENT  (the driver agent)
;;
;;  Decides, for every frame, whether STOPPING (oprire) and PARKING (stationare)
;;  are allowed. Both are allowed by default; veto rules R1-R11 only add a ban
;;  belief (stop-banned = both prohibited, park-banned = parking only) and the
;;  decision rules turn the bans into the two answers.
;;
;;  Order of one frame (salience): 96 start timer | 93 percepts -> beliefs |
;;    89 start cycle | 0 veto rules R1-R11 | -10 decisions | -50 print decisions |
;;    -85 delete beliefs | -92 print decision time
;;
;;  Contains: module definition, debug globals, ag_bel template, frame start rules,
;;            rules R1-R11, decision rules, print/cleanup/timer rules, ASK facts.
;;
;;======================================================================

;
;-------------Modul: DRIVER-AGENT
;
(defmodule AGENT
    ;CLIPS 6.4 (import MAIN deftemplate initial-fact)
    (import PERCEPT-MANAGER deftemplate timp)
    (import PERCEPT-MANAGER deftemplate ag_percept)
)

(defglobal ?*ag-in-debug* = FALSE)
; (defglobal ?*ag-in-debug* = TRUE)
(defglobal ?*ag-percepts-in-debug* = FALSE)
; (defglobal ?*ag-percepts-in-debug* = TRUE)

; (defglobal ?*ag-measure-time* = FALSE)
(defglobal ?*ag-measure-time* = TRUE)

(deftemplate ag_bel
    (slot bel_type) ; fluent|moment
    (slot bel_pname) ; which property we're talking about: stopping-maneuver|parking-maneuver|stop-banned|park-banned|<percept property>
    (slot bel_pval) ; bel_pname value: (prohibited|allowed) or (yes) or the percept value
    (slot bel_pobj)
)


;;---------------------------- frame start: timer and percepts -> beliefs ----------------------------

; Timer technique credit: Portik Annamaria & Stan Lavinia, CTI 2019
(defrule AGENT::time_start "measure running time"
  (declare (salience 96))
  (timp (valoare ?t))
=>
  (assert (tstart (time))))

(defrule AGENT::percepts_into_beliefs "copy each percept into a moment belief to separate pecepts and beliefs"
  (declare (salience 93))
  (timp (valoare ?t))
  (ag_percept (percept_pobj ?pobj) (percept_pname ?pname) (percept_pval ?pval))
=>
  (if (eq ?*ag-percepts-in-debug* TRUE) then (printout t ?pobj "  " ?pname "  " ?pval crlf))
  (assert (ag_bel (bel_type moment) (bel_pobj ?pobj) (bel_pname ?pname) (bel_pval ?pval)))
)

;;---------------------------- driver agent: veto rules and decisions ----------------------------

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

; R1 - intersection closer than 25 m, before or after it (HG 1391/2006 art. 142 f)
(defrule AGENT::R1-intersectie
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval intersection))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front|back))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R1-intersectie stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R2 - pedestrian crossing closer than 25 m, before or after it (art. 142 e)
(defrule AGENT::R2-trecere_pietoni
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval crosswalk))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front|back))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R2-trecere_pietoni stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R3 - railway level crossing closer than 50 m, before or after it (art. 142 b)
(defrule AGENT::R3-trecere_cale_ferata
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval railway_level_crossing))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front|back))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 5000)))
=>
    (debug-ban R3-trecere_cale_ferata stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R4 - tram or bus station closer than 25 m, before or after it (art. 142 g)
(defrule AGENT::R4-statie_transport_public
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_elem))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval tram_station|tram_station_without_shelter|bus_station))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_pos) (bel_pval front|right_front|back))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname rel_dist) (bel_pval ?d&:(numberp ?d)&:(< ?d 2500)))
=>
    (debug-ban R4-statie_transport_public stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R5 - tram tracks on the carriageway: a stopped car would block the tram (art. 142 l)
(defrule AGENT::R5-linii_tramvai
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_attribute))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval tram_tracks))
=>
    (debug-ban R5-linii_tramvai stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R6 - on a bridge, under a bridge / overpass, on a viaduct (art. 142 c) or in a tunnel (art. 141 (7))
(defrule AGENT::R6-pod_pasaj_viaduct_tunel
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_nature))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval bridge|under_bridge|viaduct|tunnel))
=>
    (debug-ban R6-pod_pasaj_viaduct_tunel stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R7 - visibility under 50 m, whatever the cause: curve, slope, fog (art. 142 d)
(defrule AGENT::R7-vizibilitate_redusa
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_nature))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_visibility) (bel_pval ?v&:(numberp ?v)&:(< ?v 5000)))
=>
    (debug-ban R7-vizibilitate_redusa stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R8 - inside the zone of a "no stopping" sign (art. 142 a): from the sign to the next intersection
;      or a sign ending that prohibition (art. 66 (6)); the sensors report the zone, not just the sign
(defrule AGENT::R8-semn_oprire_interzisa
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_attribute))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval no_stopping_sign))
=>
    (debug-ban R8-semn_oprire_interzisa stop-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R9 - inside the zone of a "no parking" sign: parking only (art. 143 b, zone as in art. 66 (6))
(defrule AGENT::R9-semn_stationare_interzisa
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_attribute))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval no_parking_sign))
=>
    (debug-ban R9-semn_stationare_interzisa park-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname park-banned) (bel_pval yes) (bel_pobj ?obj)))
)

; R10 - no free space at the right kerb: the car must stop at the edge, parallel to it (OUG 195/2002 art. 63 (5))
(defrule AGENT::R10-fara_loc_pe_dreapta
    (timp (valoare ?t))
    (decision-pending stopping)   ; only while the frame is being decided, not after cleanup
    (not (and (ag_bel (bel_type moment) (bel_pobj ?o) (bel_pname has_type) (bel_pval free_space))
              (ag_bel (bel_type moment) (bel_pobj ?o) (bel_pname rel_pos) (bel_pval right))))
=>
    (debug-ban R10-fara_loc_pe_dreapta stop-banned kerb)
    (assert (ag_bel (bel_type moment) (bel_pname stop-banned) (bel_pval yes) (bel_pobj kerb)))
)

; R11 - on a slope: parking only, whatever the visibility (art. 143 e)
(defrule AGENT::R11-panta
    (timp (valoare ?t))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname isa) (bel_pval road_nature))
    (ag_bel (bel_type moment) (bel_pobj ?obj) (bel_pname has_type) (bel_pval slope))
=>
    (debug-ban R11-panta park-banned ?obj)
    (assert (ag_bel (bel_type moment) (bel_pname park-banned) (bel_pval yes) (bel_pobj ?obj)))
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

;;---------------------------- print the decisions, clean up, stop the timer ----------------------------

;
;--------Print decision-----------------------------------
;
(defrule AGENT::tell
    (declare (salience -50))
    (timp (valoare ?)) ;make sure it fires each cycle
    (ASK ?bprop)
    ; ?fcvd <- (ag_bel (bel_type moment) (bel_timeslice 0) (bel_pname ?bprop) (bel_pval ?bval))
    ?fcvd <- (ag_bel (bel_type moment) (bel_pname ?bprop) (bel_pval ?bval))
=>
    (printout t "         AGENT " ?bprop " " ?bval crlf)
    (retract ?fcvd)
)



;
;---------Delete instantaneous beliefs, i.e, those which are not fluents
;
(defrule AGENT::hk-eliminate-momentan-current-bel
    (declare (salience -85))
    (timp (valoare ?)) ;make sure it fires each cycle
    ?fmcb <- (ag_bel (bel_type moment) (bel_pobj ?o) (bel_pname ?p) (bel_pval ?v))
=>
    (if (eq ?*ag-in-debug* TRUE) then (printout t "    <D>hk-eliminate-momentan-current-bel " ?o " " ?p " " ?v crlf))
    (retract ?fmcb)
)


;
;---------measure running time 
;
(defrule AGENT::time_end
  (declare (salience -92))
  ?fsta <- (tstart ?time_start)
=>
  (bind ?time_end (time))
  (bind ?ex_time (- ?time_end ?time_start))
  (if (eq ?*ag-measure-time* TRUE) then (printout t "            <M> AGENT Decision time: " ?ex_time " sec." crlf))
  (retract ?fsta))

;;---------------------------- which maneuvers are reported ----------------------------

(deffacts AGENT::maneuvers-to-validate
    (ASK stopping-maneuver)
    (ASK parking-maneuver)
)
