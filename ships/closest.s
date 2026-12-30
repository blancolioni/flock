; Attack the closest enemy, as a pilot does without orders.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/closest.s --output=ships/closest.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
sp  = %6
v1  = %1
ac0 = %0
ac1 = %1

count    = 100004               ; how many contacts there are
contacts = 102000               ; the first of them, nearest first
target   = 160000               ; our order

number   = 0                    ; in a contact
flags    = 2
gap      = 4
place    = 10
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

; If this takes longer than a step, it just goes on in the next one.

look:   clr r2                  ; the best so far, and ac0 is how far it is
        mov @#count, r0
        beq done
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
fresh:  tst r2
        beq better
        cmpf ac1, ac0
        bge skip
better: ldf ac1, ac0
        mov number(r1), r2
skip:   add #size, r1
        dec r0
        bne next
done:   mov r2, @#target
        rti

keep:   .float 0.7
