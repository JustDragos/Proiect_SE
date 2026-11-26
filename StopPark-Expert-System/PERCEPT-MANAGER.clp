;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;;  PERCEPT-MANAGER
;;
;;  Current percepts manipulation
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;
;-------Delete prior percepts ------------
;
(defrule PERCEPT-MANAGER::hk-ag_percepts
    (tic) ; to avoid deleting newly added percepts
    ?fp <- (ag_percept (percept_pname ?pn) (percept_pval ?pv))
=> 
    (if (eq ?*sim-in-debug* TRUE) then (printout t "    <D>hk-ag_percepts retract " ?pn " " ?pv crlf))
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
