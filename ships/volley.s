; Attack one target together, and launch missiles so that the waves of all ships
; arrive at the same time. The computers of the team agree on this by message.
; The pilot steers, and keeps the line with --tactics=line.
;
; This does what --concentrate=on does without computers. The ship with the
; lowest number leads. It chooses the target, and says when the waves arrive.
; If it is destroyed or flees, its messages stop, and the next one leads.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/volley.s --output=ships/volley.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
r3  = %3
r4  = %4
sp  = %6
pc  = %7
v0  = %0
v1  = %1
ac0 = %0
ac1 = %1
ac2 = %2
ac3 = %3

time     = 100000
count    = 100004               ; how many contacts there are
parts    = 100006
loaded   = 100012               ; how many missiles we have
mates    = 100076               ; how many teammates there are
letters  = 100104               ; how many messages
state    = 100134               ; 1 if we retreat
ours     = 100140               ; our number
part     = 101000               ; the first of each table
contacts = 102000
mate     = 112000
letter   = 114000
target   = 160000               ; our orders
launch   = 160002               ; 1 to launch, 2 to wait

number   = 0                    ; in a contact
flags    = 2
gap      = 4
place    = 10
size     = 40                   ; of a contact

enemy    = 1                    ; flags
band     = 40

; What we tell the team

aim      = 160020               ; what we attack
ready    = 160022               ; 1 if we take part, 2 if we can launch now
flight   = 160024               ; seconds that our missiles need
arrive   = 160030               ; when they arrive. Only the leader decides
channel  = 160036               ; who listens: other ships with this program

; Where that is in a message, after the number of the ship that sent it

aim.l    = 2
ready.l  = 4
flight.l = 6
arrive.l = 12
size.l   = 20

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mov #2, @#channel       ; line.s has another one
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

look:   clr r3                  ; the contact that we attack
        clr @#ready
        bit #1, @#state
        bne alone
        tst @#letters
        beq lead
        cmp @#letter, @#ours    ; the lowest number comes first
        bhi lead

; Follow the leader, if we can see its target

        mov @#letter+aim.l, r4
        ldf @#letter+arrive.l, ac0
        stf ac0, @#arrive
        mov @#count, r0
        beq alone
        mov #contacts, r1
find:   cmp number(r1), r4
        beq found
        add #size, r1
        dec r0
        bne find
        br alone
found:  mov r1, r3
        jsr pc, @#join
        jmp @#fire

alone:  clr @#aim               ; leave it all to the pilot
        clr @#target
        clr @#launch
        clr @#arrive
        clr @#arrive+2
        clr @#flight
        clr @#flight+2
        rti

; Attack the enemy that is nearest to the middle of the line

lead:   clrv v0
        ldf @#one, ac2          ; the ships that we know of
        mov @#mates, r0
        beq middle
        mov #mate, r2
each:   mov 12(r2), r1          ; its contact
        ldv place(r1), v1
        addv v1, v0
        addf @#one, ac2
        add #20, r2
        dec r0
        bne each
        ldf @#one, ac3
        divf ac2, ac3
        mulfv ac3, v0
middle: mov @#count, r0
        beq alone
        mov #contacts, r1
next:   bit #enemy, flags(r1)
        beq skip
        ldv place(r1), v1
        subv v0, v1
        absv v1, ac1
        cmp number(r1), @#aim
        bne fresh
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
        beq alone
        mov number(r3), r4
        jsr pc, @#join

; Plan the next waves after the last ones have arrived. Wait for ships that
; cannot launch yet, but not for long.

        cmpf @#time, ac0        ; ac0 is still when they arrive
        blt fire
        clr r2                  ; how many are late
        clrf ac1                ; the longest flight
        tst @#ready
        beq others
        cmp @#ready, #2
        beq first
        inc r2
        br others
first:  ldf @#flight, ac1
others: mov @#letters, r0
        beq asked
        mov #letter, r1
ask:    cmp aim.l(r1), r4
        bne heard
        tst ready.l(r1)
        beq heard
        cmp ready.l(r1), #2
        beq can
        inc r2
        br heard
can:    cmpf flight.l(r1), ac1
        ble heard
        ldf flight.l(r1), ac1
heard:  add #size.l, r1
        dec r0
        bne ask

asked:  ldf @#time, ac2
        tstf ac1
        bne some
        clr @#waits             ; nobody is ready
        br fire
some:   tst @#waits
        bne since
        inc @#waits
        stf ac2, @#from
since:  tst r2
        beq plan
        ldf ac2, ac3
        subf @#from, ac3
        cmpf @#patient, ac3
        bgt fire
plan:   clr @#waits
        addf ac2, ac1
        addf @#delay, ac1
        stf ac1, @#arrive

; Launch when our missiles take just as long as is left

fire:   mov #2, @#launch
        ldf @#arrive, ac0
        cmpf @#time, ac0
        bge done
        ldf @#time, ac1
        addf @#flight, ac1
        cmpf ac1, ac0
        blt done
        mov #1, @#launch
done:   rti

; Attack the contact at r3 with number r4, and tell the others whether we can
; launch at it

join:   mov r4, @#target
        mov r4, @#aim
        ldv place(r3), v1
        absv v1, ac1
        divf @#speed, ac1
        stf ac1, @#flight
        ldf @#arrive, ac0
        tst @#loaded
        beq not                 ; never again: nobody has to wait for us
        inc @#ready
        mov @#tube, r1
        bne known
        mov @#parts, r0         ; the first time, look for a launcher
        beq not
        mov #part, r1
seek:   cmp (r1), #16
        beq save
        add #10, r1
        dec r0
        bne seek
        br not
save:   mov r1, @#tube
known:  cmp 6(r1), #1           ; tenths of a second
        bgt not
        bit #band, flags(r3)
        bne not
        cmpf @#near, ac1        ; ac1 is in seconds, like these
        bgt not
        cmpf @#far, ac1
        blt not
        inc @#ready
not:    rts pc

one:    .float 1.0
keep:   .float 0.5
speed:  .float 30.0             ; of a missile
near:   .float 0.8              ; seconds. Closer by, the blast hurts us
far:    .float 10.0             ; missiles give up after 300 m
patient: .float 5.0
delay:  .float 0.1              ; a message arrives a step later

tube:   .word 0                 ; from here on the program writes
waits:  .word 0                 ; 1 if a ship is ready since then
from:   .float 0.0
