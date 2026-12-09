;;======================================================================
;;
;;  MODULE AGENT  (the driver agent): plumbing, timing and output
;;
;;  Everything the agent does around the traffic rules: the module definition,
;;  debug and timing switches, the belief template, the frame timer, copying
;;  sensor facts into beliefs, printing the decisions, cleanup and which
;;  maneuvers are reported. The traffic rules themselves (R1-R11 and the
;;  decisions) are in RULES.clp, which is loaded after this file.
;;
;;  Order of one frame (salience): 96 start timer | 93 percepts -> beliefs |
;;    89 open decisions (RULES.clp) | 0 veto rules R1-R11 (RULES.clp) |
;;    -10 decisions (RULES.clp) | -50 print decisions | -85 delete beliefs |
;;    -92 print decision time
;;
;;  Contains: module definition, debug globals, belief template, start-decision-timer,
;;            copy-sensor-facts-into-beliefs, print-decisions, clear-frame-beliefs,
;;            print-decision-time, ASK facts.
;;
;;======================================================================

;
;-------------Modul: DRIVER-AGENT
;
(defmodule AGENT
    ;CLIPS 6.4 (import MAIN deftemplate initial-fact)
    (import PERCEPT-MANAGER deftemplate timp)
    (import PERCEPT-MANAGER deftemplate sensor_fact)
)

(defglobal ?*ag-in-debug* = FALSE)
; (defglobal ?*ag-in-debug* = TRUE)
(defglobal ?*ag-percepts-in-debug* = FALSE)
; (defglobal ?*ag-percepts-in-debug* = TRUE)

; (defglobal ?*ag-measure-time* = FALSE)
(defglobal ?*ag-measure-time* = TRUE)

(deftemplate belief
    (slot lifetime) ; fluent|moment
    (slot property) ; which property we're talking about: stopping-maneuver|parking-maneuver|stop-banned|park-banned|<percept property>
    (slot value) ; property value: (prohibited|allowed) or (yes) or the percept value
    (slot object)
)


;;---------------------------- frame start: timer and percepts -> beliefs ----------------------------

; Timer technique credit: Portik Annamaria & Stan Lavinia, CTI 2019
(defrule AGENT::start-decision-timer "measure running time"
  (declare (salience 96))
  (timp (valoare ?t))
=>
  (assert (tstart (time))))

(defrule AGENT::copy-sensor-facts-into-beliefs "copy each percept into a moment belief to separate pecepts and beliefs"
  (declare (salience 93))
  (timp (valoare ?t))
  (sensor_fact (object ?pobj) (property ?pname) (value ?pval))
=>
  (if (eq ?*ag-percepts-in-debug* TRUE) then (printout t ?pobj "  " ?pname "  " ?pval crlf))
  (assert (belief (lifetime moment) (object ?pobj) (property ?pname) (value ?pval)))
)

;;---------------------------- print the decisions, clean up, stop the timer ----------------------------

;
;--------Print decision-----------------------------------
;
(defrule AGENT::print-decisions
    (declare (salience -50))
    (timp (valoare ?)) ;make sure it fires each cycle
    (ASK ?bprop)
    ; ?fcvd <- (belief (lifetime moment) (bel_timeslice 0) (property ?bprop) (value ?bval))
    ?fcvd <- (belief (lifetime moment) (property ?bprop) (value ?bval))
=>
    (printout t "         AGENT " ?bprop " " ?bval crlf)
    (retract ?fcvd)
)



;
;---------Delete instantaneous beliefs, i.e, those which are not fluents
;
(defrule AGENT::clear-frame-beliefs
    (declare (salience -85))
    (timp (valoare ?)) ;make sure it fires each cycle
    ?fmcb <- (belief (lifetime moment) (object ?o) (property ?p) (value ?v))
=>
    (if (eq ?*ag-in-debug* TRUE) then (printout t "    <D>clear-frame-beliefs " ?o " " ?p " " ?v crlf))
    (retract ?fmcb)
)


;
;---------measure running time 
;
(defrule AGENT::print-decision-time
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
