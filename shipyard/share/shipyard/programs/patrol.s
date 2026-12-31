; Fly to where the team should go, for when there is no enemy. If there is
; nowhere to go, stop.
;
; This always gives an order to steer. Of all computers of a ship, the first in
; the design that steers wins, so put this one after those that fight, such as
; pilot.bin, and after their spares. The pilot of flock still avoids rocks and
; other ships.
;
; Assemble this with macro-11, from the directory shipyard:
;     macro11-driver share/shipyard/programs/patrol.s --output=share/shipyard/programs/patrol.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

sp  = %6
v2  = %2
ac0 = %0
ac1 = %1
ac2 = %2

top    = 100060                 ; our top speed
state  = 100134                 ; 10 if there is somewhere to go
goal   = 100210                 ; where that is, from here
wanted = 160040                 ; our orders: the velocity to fly at
within = 160054                 ; and how soon

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

look:   ldv @#still, v2
        bit #10, @#state
        beq give
        ldv @#goal, v2
        ldf @#top, ac0
        mulf @#share, ac0       ; ac0 is how fast we go
        absv v2, ac1            ; and ac1 how far
        cmpf @#brake, ac1
        bge close
        normv v2
        br fly
close:  divf @#brake, ac0       ; slow down for the last few metres
fly:    mulfv ac0, v2
give:   stv v2, @#wanted
        ldf @#calm, ac2
        stf ac2, @#within       ; this comes last, and gives the order
        rti

still:  .float 0.0, 0.0, 0.0
share:  .float 0.6              ; of our top speed
brake:  .float 20.0             ; metres
calm:   .float 5.0              ; seconds
