;; MODULE PERCEPT-MANAGER: simulates the sensors. Deletes the previous frame, advances `timp`,
;; loads percepts/sceneN/t<timp>.clp and halts when that file does not exist.

(defmodule PERCEPT-MANAGER
 (import MAIN deftemplate tic)
 (import MAIN defglobal debug)
 (export deftemplate timp)
 (export deftemplate sensor_fact)
)

; scenario folder: edit here, or use ./run.sh N
(defglobal ?*perceptsDir* = "./percepts/scene1/")

(deftemplate PERCEPT-MANAGER::timp (slot valoare))

(deftemplate PERCEPT-MANAGER::sensor_fact
    (slot property)
    (slot value)
    (slot object))

; Rules

; Delete the previous frame's facts when a new frame starts
(defrule PERCEPT-MANAGER::delete-previous-frame-facts
    (tic)
    ?fp <- (sensor_fact (property ?pn) (value ?pv))
=>
    (if (eq ?*debug* TRUE) then (printout t "    <D>delete-previous-frame-facts retract " ?pn " " ?pv crlf))
    (retract ?fp)
)

; Advance the clock once the old facts are gone
(defrule PERCEPT-MANAGER::advance-time
    (declare (salience -95))
    ?tc <- (tic)
    ?tp <- (timp (valoare ?t))
=>
    (bind ?nt (+ 1 ?t))
    (printout t "   PERCEPT-MANAGER: timp = " ?nt crlf)
    (retract ?tp ?tc) ; the tic is used up, so this rule fires once per frame
    (assert (timp (valoare ?nt)) (load-frame ?nt))
)


; Here we load the sensor data into memory (damn)
; Load the frame file, or halt when the scenario has no more frames
(defrule PERCEPT-MANAGER::load-next-frame-or-stop
    (declare (salience -96))
    ?lf <- (load-frame ?nt)
=>
    (retract ?lf)
    (bind ?frame (sym-cat ?*perceptsDir* "t" ?nt ".clp"))
    ; probe with open first: in CLIPS 6.4 a failing load-facts does not report failure
    (if (open ?frame frame-probe "r")
     then (close frame-probe)
          (load-facts ?frame) ; the sensor facts of this frame enter the working memory here
     else (printout t "   PERCEPT-MANAGER: no frame t" ?nt ".clp - end of scenario" crlf)
          (halt))
)

; Initial facts
(deffacts PERCEPT-MANAGER::timp
    (timp (valoare 0))
)
