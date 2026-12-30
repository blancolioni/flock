; Fly a small ship with Newtonian flight, as its pilot does: attack the closest
; enemy, flee when the ship is weak, dodge missiles, and evade fire. The pilot
; still avoids rocks and other ships, and patrols when there is no enemy.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/pilot.s --output=ships/pilot.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers". attack.s is a simpler program.

r0  = %0
r1  = %1
r2  = %2
r3  = %3
r4  = %4
sp  = %6
pc  = %7
v0  = %0
v1  = %1
v2  = %2
v3  = %3
ac0 = %0
ac1 = %1
ac2 = %2
ac3 = %3

time     = 100000
count    = 100004               ; how many contacts there are
own      = 100014               ; our velocity
bow      = 100030               ; which way we point, in the world
roof     = 100044               ; and which way is up for us
top      = 100060               ; our top speed
fights   = 100070               ; how far the pilot would stay away
chase    = 100074               ; how many missiles chase us
reach    = 100124               ; of our weapons
state    = 100134               ; 1 if we retreat, 2 if we have to aim
guns     = 100136               ; how many weapons there are
self     = 100140               ; our own number
hitter   = 100142               ; who hit us last
ago      = 100144               ; how long ago
origin   = 100150               ; and from where
power    = 100164               ; the most that our engine can do
contacts = 102000               ; the first of them, nearest first
missile  = 106000
weapons  = 116000
target   = 160000               ; our orders
wanted   = 160040               ; the velocity to fly at
within   = 160054               ; and how soon

number   = 0                    ; in a contact or missile
flags    = 2
gap      = 4
place    = 10
veloc    = 24                   ; compared with ours
size     = 40                   ; of a contact, missile or weapon

enemy    = 1                    ; flags
large    = 2
present  = 4

turret   = 1                    ; a flag, in the first word of a weapon
range    = 4                    ; in a weapon
mount    = 10
limit    = 24

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

; Every two seconds there is another way to evade. Ships start with different
; ones.

look:   tst @#ready
        bne due
        inc @#ready
        mov @#self, r0
        beq due
first:  jsr pc, @#turn
        dec r0
        bne first
due:    ldf @#time, ac0
        addf @#soon, ac0
        cmpf @#change, ac0
        bgt choose
        jsr pc, @#turn
        ldf @#change, ac0
        addf @#period, ac0
        stf ac0, @#change
        br due

; Choose a target, as closest.s does

choose: clr r3                  ; the best so far, and ac0 is how far it is
        clr r4                  ; the nearest enemy
        mov @#count, r0
        beq chosen
        mov #contacts, r1
next:   bit #enemy, flags(r1)
        beq skip
        tst r4
        bne again
        mov r1, r4              ; the nearest of all
again:  bit #large, flags(r1)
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
chosen: clr r2
        tst r3
        beq order
        mov number(r3), r2
order:  mov r2, @#target

; Look for the nearest missile that the pilot would notice

        mov @#chase, r0
        beq calm
        mov #missile, r1
watch:  ldv place(r1), v1
        absv v1, ac1            ; ac1 is how far it is
        cmpf @#notice, ac1
        blt calm
        ldf ac1, ac2
        mulf @#view, ac2
        cmpf place(r1), ac2
        bge seen
        add #size, r1
        dec r0
        bne watch
        br calm

; Do not dodge it if a weapon can shoot it down

seen:   bit #1, @#state
        bne dodge
        mov @#guns, r0
        beq dodge
        mov #weapons, r2
gun:    cmpf range(r2), ac1
        blt other
        bit #turret, (r2)
        bne turn2
        ldf ac1, ac2            ; the bow has to be more or less that way
        mulf @#half, ac2
        cmpf place(r1), ac2
        bgt calm
        br other
turn2:  ldf place(r1), ac2      ; the ship can be in the way of a turret
        mulf mount(r2), ac2
        ldf place+4(r1), ac3
        mulf mount+4(r2), ac3
        addf ac3, ac2
        ldf place+10(r1), ac3
        mulf mount+10(r2), ac3
        addf ac3, ac2
        ldf ac1, ac3
        mulf limit(r2), ac3
        cmpf ac2, ac3
        bge calm
other:  add #size, r2
        dec r0
        bne gun

dodge:  tstf ac1
        beq calm
        normv v1
        negv v1
        ldf @#power, ac0
        mulf @#hard, ac0
        mulfv ac0, v1
        ldv @#own, v2
        addv v1, v2
        ldf @#hurry, ac2
        jmp @#give

; Flee from the nearest enemy, or attack the target

calm:   bit #1, @#state
        beq attack
        tst r4
        beq leave
        ldv place(r4), v2
        absv v2, ac0
        tstf ac0
        beq leave
        normv v2
        negv v2
        ldf @#top, ac0
        mulfv ac0, v2
        ldf @#hurry, ac2
        br evade
leave:  jmp @#steer

attack: tst r3
        beq leave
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

aim:    absv v2, ac3
        tstf ac3
        bne apart
        jmp @#steer             ; it is in the same place
apart:  normv v2
        cmpf @#off, ac1         ; slow down when it is close
        ble fast
        mulf ac1, ac0
        divf @#off, ac0
fast:   mulfv ac0, v2
        addv v1, v2

; v2 is now the velocity that we want, and ac2 how soon. If something else
; than our target hit us, or we cannot fire back, go to a side as well.

evade:  ldf @#ago, ac0
        cmpf @#lasting, ac0
        blt give
        ldv @#origin, v0
        absv v0, ac0
        tstf ac0
        beq give
        bit #1, @#state
        bne aside
        cmp @#hitter, @#target
        bne aside
        bit #2, @#state
        beq give
        mulf @#facing, ac0
        cmpf @#origin, ac0
        bgt give

aside:  ldv v2, v1              ; v1 is the acceleration that we want
        ldv @#own, v3
        subv v3, v1
        ldf @#one, ac3
        divf ac2, ac3
        mulfv ac3, v1
        absv v1, ac0
        ldf @#power, ac1
        mulf @#spare, ac1       ; what evading leaves of our thrust
        cmpf ac1, ac0
        bge fits
        bit #1, @#state
        bne give                ; to flee is more important
        divf ac0, ac1
        mulfv ac1, v1

fits:   normv v0                ; the line to who hit us
        stv v0, @#line
        ldf @#bow+10, ac0       ; an axis of the world, as we see it
        stf ac0, @#axis
        ldf @#roof+10, ac0
        stf ac0, @#axis+4
        ldf @#bow, ac0
        mulf @#roof+4, ac0
        ldf @#bow+4, ac1
        mulf @#roof, ac1
        subf ac1, ac0
        stf ac0, @#axis+10
        jsr pc, @#cross
        absv v0, ac0
        tstf ac0
        beq give
        normv v0
        stv v0, @#axis          ; one way to go aside
        ldv v0, v3
        jsr pc, @#cross         ; and v0 is the other
        ldf @#cosine, ac0
        mulfv ac0, v3
        ldf @#sine, ac0
        mulfv ac0, v0
        addv v3, v0
        ldf @#power, ac0
        mulf @#most, ac0
        mulfv ac0, v0
        addv v0, v1
        ldv @#own, v2
        addv v1, v2
        ldf @#one, ac2

give:   stv v2, @#wanted
        stf ac2, @#within       ; this comes last, and gives the order
        rti

steer:  clr @#within            ; leave it to the pilot
        clr @#within+2
        rti

; v0 is at right angles to both line and axis

cross:  ldf @#line+4, ac0
        mulf @#axis+10, ac0
        ldf @#line+10, ac1
        mulf @#axis+4, ac1
        subf ac1, ac0
        stf ac0, @#answer
        ldf @#line+10, ac0
        mulf @#axis, ac0
        ldf @#line, ac1
        mulf @#axis+10, ac1
        subf ac1, ac0
        stf ac0, @#answer+4
        ldf @#line, ac0
        mulf @#axis+4, ac0
        ldf @#line+4, ac1
        mulf @#axis, ac1
        subf ac1, ac0
        stf ac0, @#answer+10
        ldv @#answer, v0
        rts pc

; Turn the way to evade by 2.4 radians

turn:   ldf @#cosine, ac0
        mulf @#cos24, ac0
        ldf @#sine, ac1
        mulf @#sin24, ac1
        subf ac1, ac0
        ldf @#sine, ac1
        mulf @#cos24, ac1
        ldf @#cosine, ac2
        mulf @#sin24, ac2
        addf ac2, ac1
        stf ac0, @#cosine
        stf ac1, @#sine
        rts pc

keep:   .float 0.7
share:  .float 0.86             ; of the top speed
off:    .float 60.0             ; metres from the target
crawl:  .float 0.1              ; without an engine, do not divide by zero
ahead:  .float 3.0              ; seconds, like the next two
hurry:  .float 1.0
steady: .float 3.0
one:    .float 1.0
soon:   .float 0.15             ; orders are for the next step, and a bit
period: .float 2.0
notice: .float 100.0            ; metres
view:   .float -0.7071068       ; we see 270 degrees
half:   .float 0.5
hard:   .float 0.94             ; of our thrust, to dodge
most:   .float 0.78             ; of our thrust, to evade
spare:  .float 0.6257795        ; what is left then, at right angles
lasting: .float 1.45            ; seconds
facing: .float 0.95
cos24:  .float -0.7373937
sin24:  .float 0.6754632

ready:  .word 0                 ; from here on the program writes
change: .float 2.0
cosine: .float 1.0
sine:   .float 0.0
line:   .float 0.0
        .float 0.0
        .float 0.0
axis:   .float 0.0
        .float 0.0
        .float 0.0
answer: .float 0.0
        .float 0.0
        .float 0.0
