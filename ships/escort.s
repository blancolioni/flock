; Protect the ships of another team, as the pilot of a small escort does: attack
; the enemy that is closest to them and to us, and stay with them if there is
; none. The pilot flies to the target, and still flees and dodges missiles.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/escort.s --output=ships/escort.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
r3  = %3
r4  = %4
sp  = %6
v0  = %0
v1  = %1
v2  = %2
ac0 = %0
ac1 = %1
ac2 = %2
ac3 = %3

count    = 100004               ; how many contacts there are
own      = 100014               ; our velocity
top      = 100060               ; our top speed
state    = 100134               ; 1 if we retreat
others   = 100230               ; how many ships to protect
middle   = 100234               ; where their middle is, from us
moving   = 100250               ; its velocity, compared with ours
contacts = 102000               ; the first of them, nearest first
target   = 160000               ; our orders
wanted   = 160040               ; the velocity to fly at
within   = 160054               ; and how soon

number   = 0                    ; in a contact
flags    = 2
gap      = 4
place    = 10
size     = 40                   ; of a contact

enemy    = 1                    ; flags
large    = 2
present  = 4
friend   = 400                  ; one that we protect

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

; Make a list of the places of those that we protect. If we see none of them,
; we still know where their middle is.

look:   clr r3                  ; the best target so far, and ac0 is its cost
        clr @#listed
        mov #list, r2
        mov @#count, r0
        beq choose
        tst @#others
        beq choose
        mov #contacts, r1
seek:   bit #friend, flags(r1)
        beq not
        ldv place(r1), v1
        stv v1, (r2)
        add #14, r2
        inc @#listed
not:    add #size, r1
        dec r0
        bne seek
        tst @#listed
        bne choose
        ldv @#middle, v1
        stv v1, (r2)
        inc @#listed

choose: mov @#count, r0
        beq chosen
        mov #contacts, r1
next:   bit #enemy, flags(r1)
        beq skip
        ldv place(r1), v0
        absv v0, ac1            ; small ships: from centre to centre
        bit #large, flags(r1)
        beq known
        ldf gap(r1), ac1        ; large ships: from hull to hull
known:  mov @#listed, r4
        beq alone

; How far is it from the nearest of them?

        mov #list, r2
        ldf @#far, ac2
each:   ldv (r2), v1
        subv v0, v1
        absv v1, ac3
        cmpf ac3, ac2
        bge further
        ldf ac3, ac2
further: add #14, r2
        dec r4
        bne each
        cmpf @#far, ac2
        ble skip                ; it is no danger to them
        addf ac2, ac1

alone:  bit #present, flags(r1)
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

chosen: tst r3
        beq follow
        mov number(r3), @#target
        br pilot

; Nobody to attack: stay within 30 m of the middle

follow: clr @#target
        bit #1, @#state
        bne pilot
        tst @#others
        beq pilot
        ldv @#middle, v1
        absv v1, ac1
        ldf ac1, ac0
        divf @#near, ac0
        subf @#one, ac0
        tstf ac0
        ble with
        cmpf @#one, ac0
        bge speed
        ldf @#one, ac0
speed:  mulf @#top, ac0
        mulf @#share, ac0
        normv v1
        mulfv ac0, v1
        br go
with:   clrv v1
go:     ldv @#moving, v2
        addv v2, v1
        ldv @#own, v2
        addv v2, v1
        stv v1, @#wanted
        ldf @#steady, ac0
        stf ac0, @#within       ; this comes last, and gives the order
        rti

pilot:  clr @#within            ; the pilot flies to the target, or flees
        clr @#within+2
        rti

keep:   .float 0.7
far:    .float 150.0            ; metres from one that we protect
near:   .float 30.0
share:  .float 0.5              ; of our top speed, to catch up with them
steady: .float 3.0              ; seconds
one:    .float 1.0

listed: .word 0                 ; how many there are in the list, which has
list:                           ; room for all contacts
