; Turn a small ship with a turret above and one below, as its pilot does: roll
; so that both can fire at the target, and turn the tougher end to it. The
; pilot still steers. This is for Newtonian flight.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/best-side.s --output=ships/best-side.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
r3  = %3
sp  = %6
pc  = %7
v0  = %0
v1  = %1
v2  = %2
ac0 = %0
ac1 = %1
ac2 = %2
ac3 = %3

count    = 100004               ; how many contacts there are
reach    = 100124               ; of our weapons
front    = 100170               ; how tough each end is
back     = 100174
contacts = 102000               ; the first of them, nearest first
target   = 160000               ; our orders
bow      = 160060               ; where to point it
roof     = 160074               ; which way the top of the ship should be

number   = 0                    ; in a contact or missile
flags    = 2
gap      = 4
place    = 10
veloc    = 24                   ; compared with ours
size     = 40                   ; of a contact or missile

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
        beq chosen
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
chosen: clrv v0
        tst r3
        bne fight
        clr @#target            ; no enemies: leave it all to the pilot
        stv v0, @#bow
        stv v0, @#roof
        rti

fight:  mov number(r3), @#target
        ldf @#reach, ac0
        mulf @#margin, ac0
        cmpf gap(r3), ac0
        bgt aim                 ; too far: leave the bow to the pilot
        ldf @#front, ac0
        ldf @#back, ac1
        ldf ac1, ac2
        mulf @#tough, ac2
        cmpf ac0, ac2
        ble stern
        ldv place(r3), v0       ; the front is tougher
        br aim
stern:  mulf @#tough, ac0
        cmpf ac1, ac0
        ble aim                 ; it does not matter much
        ldv place(r3), v0
        negv v0
aim:    stv v0, @#bow

        ldv place(r3), v1
        stv v1, @#way
        ldf @#way+10, ac0       ; this and ac1 show it the right side
        ldf @#way+4, ac1
        negf ac1
        tstf ac0
        bge both
        negf ac0                ; the left side is closer
        negf ac1
both:   stf ac0, @#way+4
        stf ac1, @#way+10
        clr @#way
        clr @#way+2
        ldv @#way, v0
        stv v0, @#roof
        rti

keep:   .float 0.7
margin: .float 1.2
tough:  .float 1.15             ; times as tough as the other end

way:    .float 0.0              ; this the program writes
        .float 0.0
        .float 0.0
