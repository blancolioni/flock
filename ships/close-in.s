; Fight from as far away as the design says, but come within reach of the guns
; when hardly any missiles of the team hit, or when there are none left. This
; is what --close-in=on does.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/close-in.s --output=ships/close-in.bin
; Numbers are octal, except those after .float.

sp  = %6
ac0 = %0

missiles = 100012               ; how many we have left
share    = 100100               ; how many of the team's hit, from 0 to 1
distance = 160004               ; our order

        . = 0
        jmp @#start

        . = 100
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0
rest:   wait
        br rest

look:   tst @#hope
        bne lost
        ldf @#share, ac0
        cmpf @#enough, ac0
        ble some
        inc @#hope              ; we never go back
lost:   ldf @#near, ac0
        br give
some:   ldf @#zero, ac0         ; up to the pilot, unless we have none left
        tst @#missiles
        beq lost
give:   stf ac0, @#distance
        rti

hope:   .word 0                 ; not zero once we have given up on missiles
enough: .float 0.1
near:   .float 100.0
zero:   .float 0.0
