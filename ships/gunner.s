; Use ECM at the last moment, and fire all guns at one target. The pilot does
; the rest.
;
; ECM works best close to the ship, and its energy is soon gone. A pilot uses it
; for each missile that the guns cannot hit. This waits until one is about to
; hit, so that it is less likely to miss, and takes more of them at once.
;
; Without this, each gun of a large ship fires at the enemy that is nearest to
; it. A gun that cannot hit the target of the ship still does.
;
; This needs a ship with an ecm part, and --ecm. Without them, it only orders
; the guns.
;
; Assemble this with macro-11, from the directory above this one:
;     macro11-driver ships/gunner.s --output=ships/gunner.bin
; Numbers are octal, except those after .float. The README of flock describes
; the tables, under "Ship computers".

r0  = %0
r1  = %1
r2  = %2
r3  = %3
sp  = %6
ac0 = %0

present  = 100010               ; what the ship attacks
incoming = 100074               ; how many missiles chase us
state    = 100134               ; 4 if we have bands
guns     = 100136               ; how many weapons there are
jammer   = 100264               ; 1 if we have ECM
missile  = 106000               ; the first of each table
weapon   = 116000
ecm      = 160112               ; our orders: 1 to use it, 2 to save it
fire.at  = 160200               ; a word for each weapon

gap      = 4                    ; of a missile
size     = 40                   ; of a weapon

        . = 0
        jmp @#start

        . = 100                 ; new tables: call look, at priority 7
        .word look, 340

        . = 1000
start:  mov #1000, sp
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

look:   mov #2, r0
        tst @#incoming
        beq save
        tst @#jammer
        beq save
        ldf @#small, ac0
        bit #4, @#state
        beq near
        ldf @#large, ac0
near:   cmpf @#missile+gap, ac0 ; the nearest comes first
        bgt save
        mov #1, r0
save:   mov r0, @#ecm

; Guns fire at missiles by themselves, but not at the same time as at a target.
; Leave them alone if there are missiles, unless we have other guns for those.

        mov @#guns, r0
        beq done
        mov @#present, r3
        tst @#incoming
        beq aim
        mov #weapon, r1
seek:   bit #2, (r1)            ; this one only fires at missiles
        bne aim
        add #size, r1
        dec r0
        bne seek
        clr r3
aim:    mov @#guns, r0
        mov #fire.at, r2
each:   mov r3, (r2)+
        dec r0
        bne each
done:   rti

small:  .float 10.0             ; metres. A missile takes a third of a second
large:  .float 40.0             ; measured from the middle of a long ship
