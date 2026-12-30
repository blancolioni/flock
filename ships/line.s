; Keep a line of battle with the rest of the team: side by side, square to the
; enemy, and all turned the same way. This is what --tactics=line does without
; computers, but here each ship only knows what it sees and what the others tell
; it. The pilot still chooses targets, fires, and turns away from waves.
;
; This is for ships of the wall. It takes about 660 instructions for four of
; them, so it does better if the computer has a speed of 40.
; Until someone sees an enemy they guess that it is ahead. A ship that hears
; from no others leaves the steering to its pilot.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/line.s --output=ships/line.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
r3  = %3
r4  = %4
r5  = %5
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

count    = 100004               ; how many contacts there are
own      = 100014               ; our velocity
bow      = 100030               ; which way we point, in the world
roof     = 100044               ; and which way is up for us
top      = 100060               ; our top speed
fights   = 100070               ; how far the pilot would stay away
chase    = 100074               ; how many missiles chase us
letters  = 100104               ; how many messages there are
here     = 100110               ; where we are
state    = 100134               ; 1 if we retreat
ours     = 100140               ; our number
contacts = 102000               ; the first of them, nearest first
letter   = 114000               ; the first message
tell     = 160020               ; what we tell the team
channel  = 160036               ; who listens: other ships with this program
wanted   = 160040               ; the velocity to fly at
within   = 160054               ; and how soon
point    = 160060               ; where to point the bow

flags    = 2                    ; in a contact
gap      = 4
place    = 10
veloc    = 24                   ; compared with ours
size     = 40                   ; of a contact

enemy    = 1                    ; a flag

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mov #1, @#channel       ; volley.s has another one
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

; Find the middle of the enemies that we see, and how fast it moves

look:   bit #1, @#state
        bne flee
        clr @#seen
        clrv v0
        clrv v3
        clrf ac2
        mov @#count, r0
        beq turn
        mov #contacts, r1
next:   bit #enemy, flags(r1)
        beq skip
        tst @#seen
        bne more
        inc @#seen
        ldf gap(r1), ac0        ; the first one is the nearest
        stf ac0, @#close
more:   ldv place(r1), v1
        addv v1, v0
        ldv veloc(r1), v1
        addv v1, v3
        addf @#one, ac2
skip:   add #size, r1
        dec r0
        bne next
        tst @#seen
        beq turn
        ldf @#one, ac3
        divf ac2, ac3
        mulfv ac3, v0
        mulfv ac3, v3
        br turn

flee:   clrv v0                 ; leave it to the pilot
        stv v0, @#tell
        stv v0, @#tell+2
pilot:  clrv v0
        stv v0, @#point
        clr @#within
        clr @#within+2
        rti

; Which way is right for us, in the world

turn:   stv v0, @#middle
        ldf @#bow+4, ac0
        mulf @#roof+10, ac0
        ldf @#bow+10, ac1
        mulf @#roof+4, ac1
        subf ac1, ac0
        stf ac0, @#right
        ldf @#bow+10, ac0
        mulf @#roof, ac0
        ldf @#bow, ac1
        mulf @#roof+10, ac1
        subf ac1, ac0
        stf ac0, @#right+4
        ldf @#bow, ac0
        mulf @#roof+4, ac0
        ldf @#bow+4, ac1
        mulf @#roof, ac1
        subf ac1, ac0
        stf ac0, @#right+10

        ldv @#own, v1
        addv v1, v3             ; how fast the enemy is itself
        jsr pc, @#world
        stv v1, @#going
        clrv v1
        tst @#seen
        beq still
        ldv v3, v1
        jsr pc, @#world
still:  stv v1, @#moves

; Tell the others where we are, and where the enemy is. There is only room for
; the high word of each number. That is good enough: it is right to within half
; a percent once the low word is in the middle again.

        ldv @#here, v0
        stv v0, @#temp
        mov @#temp+2, @#tell
        mov @#temp+6, @#tell+2
        mov @#temp+12, @#tell+4
        mov @#seen, @#tell+14
        beq blind
        ldv @#middle, v1
        jsr pc, @#world
        br both
blind:  ldv @#going, v1         ; we see nobody, so guess that they are ahead
        ldf @#guess, ac0
        mulfv ac0, v1
both:   addv v0, v1
        stv v1, @#temp
        mov @#temp+2, @#tell+6
        mov @#temp+6, @#tell+10
        mov @#temp+12, @#tell+12

; Read what everyone says, ourselves too: the places of the ships go to a list,
; v0 and ac2 are their sum and number, and v3 and ac3 those of the enemy

        mov @#letters, r3
        beq nobody
        cmp r3, #17             ; there is room for sixteen ships
        ble room
        mov #17, r3
room:   mov @#seen, @#sure      ; does anyone see an enemy?
        mov #letter+16, r1
        mov r3, r0
any:    bis (r1), @#sure
        add #20, r1
        dec r0
        bne any
        clrv v0
        clrv v3
        clrf ac2
        clrf ac3
        mov #where, r2
        mov #tell, r1
        jsr pc, @#hear
        mov #letter+2, r1
        mov r3, r0
read:   jsr pc, @#hear
        add #20, r1
        dec r0
        bne read
        inc r3                  ; how many ships there are
        tstf ac3
        bne known
nobody: jmp @#pilot
known:  ldf @#one, ac0
        divf ac2, ac0
        mulfv ac0, v0
        ldf @#one, ac0
        divf ac3, ac0
        mulfv ac0, v3
        subv v0, v3             ; from our middle to theirs
        absv v3, ac3
        tstf ac3
        beq nobody
        stf ac3, @#range
        normv v3
        stv v3, @#way

; The line is square to that, along the ships that are already furthest apart

        clrf ac2
        mov #where, r1
        mov #way, r5
        mov r3, r0
stretch: ldv (r1), v1
        subv v0, v1
        jsr pc, @#dot
        ldv v3, v2
        mulfv ac0, v2
        subv v2, v1
        absv v1, ac0
        cmpf ac0, ac2
        ble short
        ldf ac0, ac2
        stv v1, @#axis
short:  add #14, r1
        dec r0
        bne stretch
        tstf ac2
        beq nobody
        ldv @#axis, v2
        normv v2
        stv v2, @#axis

; It points from the ship with the highest number to the one with the lowest.
; We are first in the list, and the others are in order after that.

        mov #where, r1          ; the lowest
        cmp @#letter, @#ours
        bhi low
        add #14, r1
low:    ldv (r1), v1
        mov r3, r2              ; the highest
        dec r2
        mov r2, r1
        ash #4, r1
        cmp letter-20(r1), @#ours
        bhi high
        clr r2
high:   mul #14, r2
        ldv where(r3), v3
        subv v3, v1
        mov #axis, r5
        jsr pc, @#dot
        tstf ac0
        bge order
        negv v2
        stv v2, @#axis

; Our place: how many ships are before us, from half of the others

order:  mov #where, r1
        ldv (r1), v1
        jsr pc, @#dot
        ldf ac0, ac2            ; where we are along the line
        clrf ac3
        mov @#letters, r0
        cmp r0, #17
        ble before
        mov #17, r0
before: add #14, r1
        subf @#half, ac3
        ldv (r1), v1
        jsr pc, @#dot
        cmpf ac0, ac2
        bge behind
        addf @#one, ac3
behind: dec r0
        bne before
        mulf @#space, ac3
        mulfv ac3, v2
        addv v2, v0
        ldv @#here, v1
        subv v1, v0             ; from us to our place

; Go there, and as a line to where we fight from, and keep that distance

        ldf @#tenth, ac0
        mulfv ac0, v0
        ldf @#top, ac2
        absv v0, ac1
        cmpf ac1, ac2
        ble catch
        normv v0
        mulfv ac2, v0
catch:  ldf @#fights, ac0
        cmpf @#apart, ac0
        ble keep
        ldf @#apart, ac0
keep:   ldf @#range, ac3
        subf ac0, ac3
        divf @#brake, ac3
        tstf ac3
        bge closer
        clrf ac3
closer: cmpf @#one, ac3
        bge pace
        ldf @#one, ac3
pace:   mulf ac2, ac3
        ldv @#moves, v1
        mov #way, r5
        jsr pc, @#dot
        addf ac0, ac3
        ldv @#way, v3
        ldv v3, v1
        mulfv ac3, v1
        addv v1, v0
        ldv @#going, v1
        subv v1, v0             ; how much our velocity has to change

; In battle, keep the distance, but do not turn away from the enemy to get to
; our place sooner

        clrv v1
        tst @#seen
        beq far
        ldf @#fights, ac0
        mulf @#margin, ac0
        cmpf @#battle, ac0
        ble reach
        ldf @#battle, ac0
reach:  cmpf @#close, ac0
        bgt far
        ldv v0, v1
        jsr pc, @#dot
        mulfv ac0, v3
        subv v3, v0
        ldf @#calm, ac0
        mulfv ac0, v0
        addv v3, v0
        clrv v1
        cmp @#chase, #2
        bge far                 ; the pilot turns a side to a wave
        ldv @#axis, v1
        jsr pc, @#ship
far:    stv v1, @#point

        ldv v0, v1
        jsr pc, @#ship
        ldv @#own, v0
        addv v0, v1
        stv v1, @#wanted
        ldf @#three, ac0
        stf ac0, @#within       ; this comes last, and gives the order
        rti

; Turn v1 from the directions of the ship to those of the world

world:  stv v1, @#temp
        ldv @#bow, v1
        ldf @#temp, ac0
        mulfv ac0, v1
        ldv @#roof, v2
        ldf @#temp+4, ac0
        mulfv ac0, v2
        addv v2, v1
        ldv @#right, v2
        ldf @#temp+10, ac0
        mulfv ac0, v2
        addv v2, v1
        rts pc

; And the other way

ship:   mov #bow, r5
        jsr pc, @#dot
        stf ac0, @#turned
        mov #roof, r5
        jsr pc, @#dot
        stf ac0, @#turned+4
        mov #right, r5
        jsr pc, @#dot
        stf ac0, @#turned+10
        ldv @#turned, v1
        rts pc

; Multiply v1 with the vector at r5, and leave the number in ac0

dot:    stv v1, @#temp
        ldf @#temp, ac0
        mulf (r5), ac0
        ldf @#temp+4, ac1
        mulf 4(r5), ac1
        addf ac1, ac0
        ldf @#temp+10, ac1
        mulf 10(r5), ac1
        addf ac1, ac0
        rts pc

; Read a message, without the number of its ship, at r1. Add it to the list at
; r2, and to the sums.

hear:   mov (r1), 2(r2)
        mov 2(r1), 6(r2)
        mov 4(r1), 12(r2)
        ldv (r2), v1
        addv v1, v0
        addf @#one, ac2
        add #14, r2
        cmp 14(r1), @#sure
        bne heard               ; only a guess, and we know better
        mov 6(r1), @#foe+2
        mov 10(r1), @#foe+6
        mov 12(r1), @#foe+12
        ldv @#foe, v1
        addv v1, v3
        addf @#one, ac3
heard:  rts pc

half:   .float 0.5
one:    .float 1.0
three:  .float 3.0              ; seconds
tenth:  .float 0.1              ; one in the seconds to get to our place
space:  .float 96.0             ; metres from one ship to the next: 66 is its
                                ; length
apart:  .float 120.0            ; how close we go at least
brake:  .float 80.0             ; over how many metres we slow down
battle: .float 160.0            ; a hull that is so close can be fired at
margin: .float 1.2
calm:   .float 0.3
guess:  .float 30.0             ; seconds

foe:    .word 100000, 0, 100000, 0, 100000, 0
where:
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0
        .word 100000, 0, 100000, 0, 100000, 0

sure:   .word 0                 ; 1 if anyone sees an enemy
seen:   .word 0                 ; 1 if we do, and then:
close:  .float 0.0              ; how far the nearest is
range:  .float 0.0              ; from our middle to theirs
middle: .float 0.0              ; of the enemies that we see, from us
        .float 0.0
        .float 0.0
right:  .float 0.0
        .float 0.0
        .float 0.0
going:  .float 0.0
        .float 0.0
        .float 0.0
moves:  .float 0.0
        .float 0.0
        .float 0.0
way:    .float 0.0
        .float 0.0
        .float 0.0
axis:   .float 0.0
        .float 0.0
        .float 0.0
turned: .float 0.0
        .float 0.0
        .float 0.0
temp:   .float 0.0
        .float 0.0
        .float 0.0
