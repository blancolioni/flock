; Attack the closest enemy, and steer the ship as the pilot of a small one with
; Newtonian flight does. Large ships need more than this.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/attack.s --output=ships/attack.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
r3  = %3
sp  = %6
v1  = %1
v2  = %2
v3  = %3
ac0 = %0
ac1 = %1
ac2 = %2
ac3 = %3

count    = 100004               ; how many contacts there are
own      = 100014               ; our velocity
top      = 100060               ; our top speed
fights   = 100070               ; how far the pilot would stay away
chase    = 100074               ; how many missiles chase us
reach    = 100124               ; of our weapons
state    = 100134               ; 1 if we retreat
contacts = 102000               ; the first of them, nearest first
target   = 160000               ; our orders
wanted   = 160040               ; the velocity to fly at
within   = 160054               ; and how soon

number   = 0                    ; in a contact
flags    = 2
gap      = 4
place    = 10
veloc    = 24                   ; compared with ours
size     = 40                   ; of a contact

enemy    = 1                    ; flags
large    = 2
present  = 4

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

; Choose a target, as closest.s does

look:   clr r3                  ; the best so far, and ac0 is how far it is
        mov @#count, r0
        beq pilot
        mov #contacts, r1
next:   bit #enemy, flags(r1)
        beq skip
        bit #large, flags(r1)
        bne long
        ldv place(r1), v1       ; small ships: from centre to centre
        absv v1, ac1
        br known
long:   ldf gap(r1), ac1        ; large ships: from hull to hull
known:  bit #present, flags(r1)
        beq fresh
        mulf @#keep, ac1        ; do not change targets all the time
fresh:  tst r3
        beq better
        cmpf ac1, ac0
        bge skip
better: ldf ac1, ac0
        mov r1, r3
skip:   add #size, r1
        dec r0
        bne next
        tst r3
        beq pilot
        mov number(r3), @#target

; The pilot knows how to flee, and how to dodge missiles

        bit #1, @#state
        bne steer
        tst @#chase
        bne steer

; Fly to the target, and then along with it

        ldf @#top, ac0
        mulf @#share, ac0       ; ac0 is how fast we go
        ldf gap(r3), ac1        ; ac1 is how far it is
        ldv place(r3), v2       ; v2 is which way to go
        ldv veloc(r3), v1
        ldv @#own, v3
        addv v3, v1             ; v1 is the velocity of the target
        cmpf @#reach, ac1
        bge near
        cmpf @#fights, ac1
        bge near

        ldf ac0, ac3            ; out of reach: go to where it will be when
        cmpf @#crawl, ac3       ; we get there, but no more than 3 seconds
        ble moves               ; ahead
        ldf @#crawl, ac3
moves:  ldf ac1, ac2
        divf ac3, ac2
        cmpf @#ahead, ac2
        bge lead
        ldf @#ahead, ac2
lead:   ldv v1, v3
        mulfv ac2, v3
        addv v3, v2
        ldf @#hurry, ac2        ; ac2 is how soon
        br aim
near:   ldf @#steady, ac2

aim:    absv v2, ac3            ; it can be in the same place
        tstf ac3
        beq steer
        normv v2
        cmpf @#off, ac1         ; slow down when it is close
        ble fast
        mulf ac1, ac0
        divf @#off, ac0
fast:   mulfv ac0, v2
        addv v1, v2
        stv v2, @#wanted
        stf ac2, @#within       ; this comes last, and gives the order
        rti

pilot:  clr @#target
steer:  clr @#within            ; leave it to the pilot
        clr @#within+2
        rti

keep:   .float 0.7
share:  .float 0.86             ; of the top speed
off:    .float 60.0             ; metres from the target
crawl:  .float 0.1              ; without an engine, do not divide by zero
ahead:  .float 3.0              ; seconds, like the next two
hurry:  .float 1.0
steady: .float 3.0
