; Stay 140 metres away from the target. The turrets of a scout still reach it
; from there. This is a good way to fight light fighters, which have to point
; their bow at us, and a bad way to fight other scouts.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/keep-away.s --output=ships/keep-away.bin

ac0 = %0

distance = 160004               ; our order

        . = 0
        ldf @#away, ac0
        stf ac0, @#distance     ; it stands until we change it, so that is all
rest:   wait
        br rest

away:   .float 140.0
