;; MODULE MAIN: scheduler. Alternates PERCEPT-MANAGER and AGENT, asserting a `tic` for each new frame.

; Module MAIN
(defmodule MAIN
    ;CLIPS 6.4 (export deftemplate initial-fact)
    (export deftemplate tic)
)

(deftemplate MAIN::tic)

(defglobal ?*main-in-debug* = FALSE)
; (defglobal ?*main-in-debug* = TRUE)
(defglobal ?*ag-tic-in-debug* = FALSE)
; (defglobal ?*ag-tic-in-debug* = TRUE)

; safety budget only: the run stops by itself when no t<N>.clp file exists
(defglobal ?*totalNrRules* = 100000)

; Rule

(defrule MAIN::succesiune "change current module in sequence"
  ?lista <- (secventa ?urm $?rest)
 =>
  (retract ?lista)
  (assert (secventa $?rest ?urm))
  (if (eq ?urm PERCEPT-MANAGER)
  then (assert (tic)) ; folosit in PERCEPT-MANAGER ca sa incrementeze timpul
       (if (eq ?*ag-tic-in-debug* TRUE) then (printout t "    <D> MAIN: adaugare tic" crlf)))
  (if (eq ?*main-in-debug* TRUE) then (printout t "    <D> MAIN: switch to " ?urm  crlf))
  ;(facts ?urm) 
  (focus ?urm)
)

; Initial facts

(deffacts MAIN::succesiune-module
   (secventa PERCEPT-MANAGER AGENT)
)
