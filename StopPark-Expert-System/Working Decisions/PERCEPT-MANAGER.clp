;;======================================================================
;;
;;  MODULE PERCEPT-MANAGER
;;
;;  Simulates the sensors. For every cycle it deletes the previous frame,
;;  advances the clock (timp) and loads the next frame file
;;  percepts/sceneN/t<timp>.clp. It halts the run when that file does not exist.
;;
;;  Contains: module definition, scenario folder (?*perceptsDir*), templates
;;            timp and sensor_fact, rules delete-previous-frame-facts and advance-time-percepts,
;;            the initial fact (timp (valoare 0)).
;;
;;======================================================================

;
;----------Modul: PERCEPT-MANAGER-----------
;
(defmodule PERCEPT-MANAGER
 ;CLIPS 6.4 (import MAIN deftemplate initial-fact)
 (import MAIN deftemplate tic)
 (export deftemplate timp)
 (export deftemplate sensor_fact)
)


(defglobal ?*sim-in-debug* = FALSE)
; (defglobal ?*sim-in-debug* = TRUE)
(defglobal ?*percepts-in-debug* = FALSE)
; (defglobal ?*percepts-in-debug* = TRUE)
; scenario: edit here, or use ./run.sh N
(defglobal ?*perceptsDir* = "./percepts/scene1/")


(deftemplate PERCEPT-MANAGER::timp (slot valoare))

(deftemplate PERCEPT-MANAGER::sensor_fact
    (slot property)
    (slot value)
    (slot object))


;;---------------------------- rules ----------------------------

;
;-------Delete prior percepts ------------
;
(defrule PERCEPT-MANAGER::delete-previous-frame-facts
    (tic) ; to avoid deleting newly added percepts
    ?fp <- (sensor_fact (property ?pn) (value ?pv))
=> 
    (if (eq ?*sim-in-debug* TRUE) then (printout t "    <D>delete-previous-frame-facts retract " ?pn " " ?pv crlf))
    (retract ?fp)
)

;
;-------Trecere la ciclul de timp urmator si adaugarea la WM a perceptii din acest ciclu------------
;
(defrule PERCEPT-MANAGER::advance-time-percepts
    (declare (salience -95)) ; executata dupa stergerea perceptiilor anterioare
    ?tc <- (tic) ; pentru a nu intra in bucla infinita
    ?tp <- (timp (valoare ?t))
=>
    (if (eq ?*sim-in-debug* TRUE) then (printout t "<D>PERCEPT-MANAGER: advance-time-percepts (+ stergere tic)" crlf))
    (bind ?nt (+ 1 ?t))
    (printout t "   PERCEPT-MANAGER: timp = " ?nt crlf)
    (retract ?tp)
    (assert (timp (valoare ?nt)))
    (retract ?tc) ; pentru a nu intra in bucla infinita
    ; stop when the scenario has no more frames (no hand-counted rule budget).
    ; Probe the file with open first: in CLIPS 6.4 a failing load-facts prints an error and
    ; returns no usable value, so the run would never halt (it only worked on older/Fuzzy CLIPS).
    (bind ?frame (sym-cat ?*perceptsDir* "t" ?nt ".clp"))
    (if (open ?frame frame-probe "r")
     then (close frame-probe)
          (load-facts ?frame)
     else (printout t "   PERCEPT-MANAGER: no frame t" ?nt ".clp - end of scenario" crlf)
          (halt))
;    (printout t "   DRIVER-AGENT: facts: " crlf)
;    (facts AGENT)
)

;;---------------------------- initial facts ----------------------------

(deffacts PERCEPT-MANAGER::timp
    (timp (valoare 0))
)
