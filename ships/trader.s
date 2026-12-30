; Fly a trader to where its team should go, as its pilot does, and dodge missiles
; that no turret can shoot down. The pilot still avoids rocks and other ships,
; and the turrets fire at whoever is in reach.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/trader.s --output=ships/trader.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
sp  = %6
v1  = %1
v2  = %2
ac0 = %0
ac1 = %1
ac2 = %2
ac3 = %3

own      = 100014               ; our velocity
top      = 100060               ; our top speed
chase    = 100074               ; how many missiles chase us
state    = 100134               ; 10 if there is somewhere to go
guns     = 100136               ; how many weapons there are
power    = 100164               ; the most that our engine can do
goal     = 100210               ; where to go, from here
missile  = 106000
weapons  = 116000
wanted   = 160040               ; the velocity to fly at
within   = 160054               ; and how soon

place    = 10                   ; in a missile
size     = 40                   ; of a missile or weapon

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

; Look for the nearest missile that the pilot would notice

look:   mov @#chase, r0
        beq going
        mov #missile, r1
watch:  ldv place(r1), v1
        absv v1, ac1            ; ac1 is how far it is
        cmpf @#notice, ac1
        blt going
        ldf ac1, ac2
        mulf @#view, ac2
        cmpf place(r1), ac2
        bge seen
        add #size, r1
        dec r0
        bne watch
        br going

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
        bgt going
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
        bge going
other:  add #size, r2
        dec r0
        bne gun

dodge:  tstf ac1
        beq going
        normv v1
        negv v1
        ldf @#power, ac0
        mulf @#hard, ac0
        mulfv ac0, v1
        ldv @#own, v2
        addv v1, v2
        ldf @#hurry, ac2
        br give

; Fly there, and slow down for the last few metres

going:  bit #10, @#state
        beq pilot
        ldv @#goal, v2
        ldf @#pace, ac0
        cmpf @#top, ac0
        bge able
        ldf @#top, ac0
able:   absv v2, ac1
        cmpf @#brake, ac1
        bge close
        normv v2
        br fly
close:  divf @#brake, ac0
fly:    mulfv ac0, v2
        ldf @#calm, ac2
give:   stv v2, @#wanted
        stf ac2, @#within       ; this comes last, and gives the order
        rti

pilot:  clr @#within            ; nowhere to go: leave it to the pilot
        clr @#within+2
        rti

pace:   .float 8.0              ; metres per second
brake:  .float 20.0             ; metres
calm:   .float 5.0              ; seconds, like the next one
hurry:  .float 1.0
hard:   .float 0.94             ; of our thrust, to dodge
notice: .float 100.0            ; metres
view:   .float -0.7071068       ; we see 270 degrees
half:   .float 0.5
