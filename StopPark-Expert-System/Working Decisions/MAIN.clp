;; MODULE MAIN: scheduler. Alternates PERCEPT-MANAGER and AGENT, asserting a `tic` for each new frame.

(defmodule MAIN
    (export deftemplate tic)
    (export defglobal debug)
)

(deftemplate MAIN::tic)

; TRUE prints the debug lines (<D>) of all modules
(defglobal ?*debug* = FALSE)

; safety cap on rule firings; the run normally halts earlier, at the first missing frame
(defglobal ?*totalNrRules* = 100000)

(defrule MAIN::succesiune "change current module in sequence"
  ?lista <- (secventa ?urm $?rest)
 =>
  (retract ?lista)
  (assert (secventa $?rest ?urm))
  (if (eq ?urm PERCEPT-MANAGER)
  then (assert (tic))) ; tells PERCEPT-MANAGER to start the next frame
  (if (eq ?*debug* TRUE) then (printout t "    <D> MAIN: switch to " ?urm crlf))
  (focus ?urm)
)

; Initial facts
(deffacts MAIN::succesiune-module
   (secventa PERCEPT-MANAGER AGENT)
)
