; Turn a ship of the wall as its pilot does: a side to the enemy, and a band
; between the ship and waves of missiles or lances. The pilot still steers.
;
; This is for ships without a lance of their own, that do not fight in a line.
; Next to a planet a pilot points the bow up. This does not.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/wall.s --output=ships/wall.bin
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
loaded   = 100012               ; how many missiles we have
own      = 100014               ; our velocity
chase    = 100074               ; how many missiles chase us
reach    = 100124               ; of our weapons
left     = 100200               ; how full our walls are
right    = 100204
contacts = 102000               ; the first of them, nearest first
missile  = 106000               ; the same
target   = 160000               ; our orders
bow      = 160060               ; where to point it
roof     = 160074               ; which way the top of the ship should be
hold     = 160110               ; 1 if the bow is more important than to steer

number   = 0                    ; in a contact or missile
flags    = 2
gap      = 4
place    = 10
veloc    = 24                   ; compared with ours
size     = 40                   ; of a contact or missile

enemy    = 1                    ; flags
large    = 2
present  = 4
danger   = 200                  ; a lance that can hit us now

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

; Choose a target, as closest.s does, and see which lances to hide from

look:   clr r3                  ; the best so far, and ac0 is how far it is
        clr @#hold
        clrv v0
        stv v0, @#sum           ; what to hide from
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
        bge worse
better: ldf ac1, ac0
        mov r1, r3
worse:  bit #danger, flags(r1)
        beq skip
        stf ac0, @#best
        jsr pc, @#avoid
        ldf @#best, ac0
skip:   add #size, r1
        dec r0
        bne next
chosen: tst r3
        bne fight
        clr @#target            ; no enemies: leave it all to the pilot
        clrv v0
        stv v0, @#bow
        stv v0, @#roof
        rti

; Two missiles make a wave. The table has the nearest ones first.

fight:  mov number(r3), @#target
        cmp @#chase, #2
        blt aim
        mov #missile+size, r1
        ldv veloc(r1), v1
        ldv @#own, v2
        addv v2, v1
        absv v1, ac3            ; ac3 is how fast it is
        ldf ac3, ac2
        mulf @#soon, ac2
        cmpf gap(r1), ac2
        bge aim                 ; it is not here for a while

        inc @#hold              ; turn a side to it, whatever else we do
        ldv @#missile+place, v1
        jsr pc, @#side
        mulf @#now, ac3
        cmpf gap(r1), ac3
        bge turned

; Hide from the wave, and forget about lances. The nearest eight missiles are
; enough to know where it comes from.

        clrv v0
        stv v0, @#sum
        mov @#chase, r0
        cmp r0, #10
        ble few
        mov #10, r0
few:    mov #missile, r1
hide:   cmpf gap(r1), ac3
        bge turned
        jsr pc, @#avoid
        add #size, r1
        dec r0
        bne hide
        br turned

; No wave: turn a side to the target if it is close enough

aim:    ldf @#reach, ac0
        tst @#loaded
        beq guns
        cmpf @#flight, ac0
        ble guns
        ldf @#flight, ac0
guns:   mulf @#margin, ac0
        cmpf gap(r3), ac0
        bgt far
        ldv place(r3), v1
        jsr pc, @#side
        br turned
far:    clrv v0
        stv v0, @#bow           ; leave it to the pilot

; Roll a band to what we hide from. A band on one side is as good as one on
; the other, so sum has twice the angle to each, from straight up. What we
; need is in the middle between straight up and sum.

turned: ldf @#sum+4, ac0
        ldf @#sum+10, ac1
        ldv @#sum, v0
        absv v0, ac2
        tstf ac2
        beq show
        addf ac2, ac0
        tstf ac0
        bgt both
        ldf @#one, ac1          ; straight to the side
        br both

; Show the wall on the side of the target, or the other if that one is down

show:   ldv place(r3), v1
        stv v1, @#way
        ldf @#way+10, ac0       ; this and ac1 show it the right side
        ldf @#way+4, ac1
        negf ac1
        ldf @#right, ac2        ; the wall there
        ldf @#left, ac3         ; and the other
        tstf ac0
        bge facing
        negf ac0                ; it is on the left
        negf ac1
        ldf @#left, ac2
        ldf @#right, ac3
facing: cmpf @#weak, ac2
        ble both
        addf @#enough, ac2
        cmpf ac3, ac2
        ble both
        negf ac0
        negf ac1
both:   stf ac0, @#way+4
        stf ac1, @#way+10
        clr @#way
        clr @#way+2
        ldv @#way, v0
        stv v0, @#roof
        rti

; Point the bow at right angles to v1, as close as it can be to where it is

side:   absv v1, ac0
        tstf ac0
        beq there
        normv v1
        stv v1, @#way
        ldf @#way, ac0
        negf ac0
        mulfv ac0, v1
        stv v1, @#way
        ldf @#way, ac0
        addf @#one, ac0
        stf ac0, @#way
        ldv @#way, v1
        absv v1, ac0
        cmpf @#square, ac0
        blt set
        ldv @#beside, v1        ; it is ahead or behind, so go right
set:    stv v1, @#bow
there:  rts pc

; Add the thing at r1 to what we hide from

avoid:  ldv place(r1), v1
        absv v1, ac0
        tstf ac0
        beq there
        normv v1
        stv v1, @#way
        ldf @#way+4, ac0        ; up
        ldf @#way+10, ac1       ; right
        ldf ac0, ac2
        mulf ac1, ac2
        addf ac2, ac2
        addf @#sum+10, ac2
        stf ac2, @#sum+10
        mulf ac0, ac0
        mulf ac1, ac1
        subf ac1, ac0
        addf @#sum+4, ac0
        stf ac0, @#sum+4
        rts pc

keep:   .float 0.7
soon:   .float 6.0              ; seconds, to turn a side to a wave
now:    .float 1.5              ; and to roll away from it
flight: .float 300.0            ; how far our missiles go
margin: .float 1.2
weak:   .float 0.05
enough: .float 0.2
square: .float 0.1
one:    .float 1.0
beside: .float 0.0
        .float 0.0
        .float 1.0

way:    .float 0.0              ; from here on the program writes
        .float 0.0
        .float 0.0
sum:    .float 0.0              ; the first is always zero
        .float 0.0
        .float 0.0
best:   .float 0.0
