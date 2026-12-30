; What a program in Ada needs around it. build.sh puts the compiled program
; after this, with a jump to it at main. Numbers are octal.

sp = %6
pc = %7

        . = 0
        jmp @#start

        . = 100                 ; new tables: call step, at priority 7
        .word step, 340

        . = 1000
start:  mov #100000, sp         ; the stack comes down from the tables
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

; Nothing here needs its registers, so the program can use them all. If it
; takes longer than a step, it just goes on in the next one.

step:   jsr pc, @#main
        rti

