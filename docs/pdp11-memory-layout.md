# Memory layout of ship computers

Each computer of a ship is a PDP-11 with 64 KiB of memory of its own. The program, the tables that say what
the ship knows, and the orders that the program gives are all in there. This document says where. The
[README](../README.md#ship-computers) describes how to write a program and what the orders do in a fight.

The layout is defined in [flock-computers.adb](../src/flock-computers.adb) and
[flock-computers.ads](../src/flock-computers.ads).

All addresses, offsets and flags here are octal. Numbers of bytes, words and entries are decimal.

## Overview

| Addresses | Bytes | What | Program can | Starts as |
|---|---|---|---|---|
| 000000-077777 | 32768 | [Program](#program), its data and its stack | read, write | The program file, then zeros |
| 100000-100777 | 512 | [Ship](#ship) | read | Zeros, except 100310 and 100312 |
| 101000-101777 | 512 | [Parts](#parts): 64 of 8 bytes | read | Zeros |
| 102000-105777 | 2048 | [Contacts](#contacts): 64 of 32 bytes | read | Zeros |
| 106000-111777 | 2048 | [Missiles](#missiles): 64 of 32 bytes | read | Zeros |
| 112000-113777 | 1024 | [Teammates](#teammates): 64 of 16 bytes | read | Zeros |
| 114000-115777 | 1024 | [Messages](#messages): 64 of 16 bytes | read | Zeros |
| 116000-117777 | 1024 | [Weapons](#weapons): 32 of 32 bytes | read | Zeros |
| 120000-137777 | 8192 | Nothing | | |
| 140000-140777 | 512 | [Shared memory](#shared-memory) of the computers of the ship | read, write | Zeros for a new ship |
| 141000-157777 | 7680 | Nothing | | |
| 160000-160277 | 192 | [Orders](#orders) | read, write | Zeros |
| 160300-177777 | 8000 | Nothing | | |

A program stops when it writes to a table, or reads or writes where there is nothing. There are no device
registers. The processor status is not in memory either: use `mtps` and `mfps`, not 177776.

## Formats

| Format | Bytes | How |
|---|---|---|
| word | 2 | An unsigned integer, low byte first. A larger number than 65535 is shown as 65535 |
| float | 4 | IEEE single, not the format of DEC. The low word comes first, so the sign and the exponent are in the second |
| vector | 12 | Three floats: x at 0, y at 4 and z at 10. `ldv` loads it at once, and `stv` stores it |
| percent | 2 | A word from 0 to 100, rounded up. Only what is broken or empty has 0 |
| tenths | 2 | A word with tenths of a second, rounded up, and at most 60000 |

Vectors are in the directions of the ship: x is forward, y is up and z is right. The exceptions are those at
100030, 100044 and 100110, which are in the directions of the world.

Ships have numbers from 1 to 177776. In the tables 0 means no ship.

## Program

The program file is copied to address 0. It can have up to 32768 bytes.

| Address | What |
|---|---|
| 000000 | The first instruction |
| 000020, 000022 | Vector of `iot`: new program counter, new status |
| 000030, 000032 | Vector of `emt` |
| 000034, 000036 | Vector of `trap` |
| 000100, 000102 | Vector of the interrupt for new tables |

The program only has to fill in the vectors that it uses. The rest of this memory is free.

- **At the start** all registers are 0 and the priority is 7, so there are no interrupts. Set the stack pointer
  before anything uses the stack: the first push from 0 goes to 177776, where there is nothing. `mov #100000, sp`
  puts the stack right below the tables.
- **The interrupt** has priority 6, so it needs a priority of 5 or less. Give it a status of 340 (priority 7).
- **Errors have no vectors.** A bad address, an illegal instruction, a division by zero, a floating point overflow
  or a `halt` stops the program. After 3 seconds it is loaded again.

The program has 10 ms of its own time before the first tables are filled in. During that time only 100310 and
100312 mean something.

## When the tables change

In each step the ship fills in all tables and causes the interrupt. If the program is still busy with the last one,
its priority is too high for that, and it keeps the old tables until it has finished. A program that has never taken
an interrupt gets new tables in each step, even while it reads them.

Entries that are not used have only zeros. The number of entries is in the ship table, not in the tables themselves.

## Ship

| Address | Format | What |
|---|---|---|
| 100000 | float | Time in seconds |
| 100004 | word | How many contacts there are in the table |
| 100006 | word | How many parts |
| 100010 | word | The number of the present target, or 0 |
| 100012 | word | How many missiles the ship has left |
| 100014 | vector | Velocity |
| 100030 | vector | Which way the bow points, in the world |
| 100044 | vector | Which way the top of the ship faces, in the world |
| 100060 | float | Top speed |
| 100064 | float | How full the fuel tanks are, from 0 to 1 |
| 100070 | float | How far the pilot would stay from the target. 0 is the usual distance |
| 100074 | word | How many missiles that chase the ship are in the table |
| 100076 | word | How many teammates |
| 100100 | float | Of the last missiles of the team, roughly what share hit, from 0 to 1 |
| 100104 | word | How many messages |
| 100106 | | Not used |
| 100110 | vector | Where the ship is, in the world |
| 100124 | float | The reach of the weapon that reaches furthest |
| 100130 | float | How many seconds the ship takes to turn around |
| 100134 | word | [Flags](#ship-flags) |
| 100136 | word | How many weapons are in the table |
| 100140 | word | The number of the ship itself |
| 100142 | word | The number of the ship that hit it last, or 0 |
| 100144 | float | How many seconds ago that was. Very large if it was never hit |
| 100150 | vector | Where that ship was then, from where this one is now |
| 100164 | float | The most that the engine can do, in m/s² |
| 100170 | float | How much damage the front can take, more or less |
| 100174 | float | The same for the back |
| 100200 | float | How full the wall on the left is, from 0 to 1 |
| 100204 | float | The same for the right |
| 100210 | vector | Where the team should go, from the ship |
| 100224 | float | How close to that is close enough, in metres |
| 100230 | word | How many ships are left that this one should protect |
| 100232 | | Not used |
| 100234 | vector | Where the middle of those is, from the ship. It knows this from any distance |
| 100250 | vector | The velocity of that middle, compared with that of the ship |
| 100264 | word | 1 if the ship has ECM that works, and its team uses it |
| 100266 | tenths | Until it can use that again, if there is enough energy |
| 100270 | float | The energy that it has for ECM |
| 100274 | float | What it takes to use it once |
| 100300 | float | ECM destroys all missiles within this many metres, also those of friends |
| 100304 | word | How many missile pods the ship tows |
| 100306 | tenths | Until it can launch the next |
| 100310 | word | Which computer of the ship this is, from 1, in the order of the design |
| 100312 | word | How many computers it has, also if they are broken |
| 100314-100777 | | Not used |

### Ship flags

| Bit | What |
|---|---|
| 1 | The ship retreats |
| 2 | It has to point its bow at a target to use all its weapons |
| 4 | It has bands |
| 10 | There is somewhere to go, at 100210 |
| 20 | It is safe there |
| 40 | The ship should keep its course, and not fly to its target |

## Parts

Entry *n*, from 0, is at 101000 + 10 × *n*. They are in the order of the design. How many there are is at 100006.

| Offset | Format | What |
|---|---|---|
| 0 | word | [Kind](#kinds-of-parts) |
| 2 | percent | How well it is. 0 is broken |
| 4 | percent | How full a fuel tank, shield generator, band drive or ECM is |
| 6 | tenths | Until a weapon, missile rack or launcher can fire |

### Kinds of parts

| Octal | Decimal | Kind | | Octal | Decimal | Kind |
|---|---|---|---|---|---|---|
| 1 | 1 | Hull | | 11 | 9 | Sensors |
| 2 | 2 | Armour | | 12 | 10 | Cargo |
| 3 | 3 | Drive | | 13 | 11 | Shield generator |
| 4 | 4 | Thrusters | | 14 | 12 | Hangar |
| 5 | 5 | Power plant | | 15 | 13 | Band drive |
| 6 | 6 | Fuel tank | | 16 | 14 | Launcher |
| 7 | 7 | Weapon | | 17 | 15 | Computer |
| 10 | 8 | Missile rack | | 20 | 16 | ECM |

## Contacts

The ships that the pilot knows of, friends included, nearest first. Entry *n*, from 0, is at 102000 + 40 × *n*. How
many there are is at 100004.

| Offset | Format | What |
|---|---|---|
| 0 | word | The number of the ship |
| 2 | word | Flags, below |
| 4 | float | The gap between the hulls, in metres |
| 10 | vector | Where its centre is, from the centre of this ship |
| 24 | vector | Its velocity, compared with that of this ship |

| Bit | What |
|---|---|
| 1 | Enemy |
| 2 | Large ship |
| 4 | The present target |
| 10 | Attacked by a teammate |
| 20 | Carries thargons |
| 40 | Shows a band |
| 100 | Has a lance |
| 200 | That lance reaches this ship, and can fire within a second |
| 400 | One that this ship should protect |

## Missiles

Those that chase the ship, nearest first. Entry *n*, from 0, is at 106000 + 40 × *n*. How many there are is at 100074.

| Offset | Format | What |
|---|---|---|
| 0 | word | The number of the missile. This is not that of a ship |
| 2 | | Not used |
| 4 | float | The gap between the missile and the hull, in metres |
| 10 | vector | Where it is, from the centre of this ship |
| 24 | vector | Its velocity, compared with that of this ship |

## Teammates

Those that are among the contacts, nearest first. Entry *n*, from 0, is at 112000 + 20 × *n*. How many there are is at
100076.

| Offset | Format | What |
|---|---|---|
| 0 | word | The number of the ship |
| 2 | word | The number of its target, or 0 |
| 4 | word | Flags: 1 retreats, 2 hides behind a band |
| 6 | percent | How well its ship is |
| 10 | word | How many missiles it has left |
| 12 | word | The address of its entry in the contacts |
| 14-17 | | Not used |

## Messages

What other ships of the team said on the [channel](#orders) of this computer. Entry *n*, from 0, is at 114000 + 20 × *n*. How
many there are is at 100104.

| Offset | Format | What |
|---|---|---|
| 0 | word | The number of the ship that sent it |
| 2-17 | 7 words | What it wrote at 160020 in the step before |

## Weapons

Those that work. When one breaks, those after it move up. Entry *n*, from 0, is at 116000 + 40 × *n*. How many there are
is at 100136.

| Offset | Format | What |
|---|---|---|
| 0 | word | Flags, below |
| 2 | tenths | Until it can fire |
| 4 | float | Its reach, in metres |
| 10 | vector | Which way it points at rest. Zero for a turret that the ship is never in the way of |
| 24 | float | The cosine of the largest angle from there at which it can fire |
| 30-37 | | Not used |

| Bit | What |
|---|---|
| 1 | Turret |
| 2 | Only fires at missiles |
| 4 | Lance |
| 10 | Only fires out of the face that it is on, because of the bands |

## Shared memory

All computers of a ship find the same 512 bytes at 140000. What they mean is up to the programs. In each step the
computers work one after the other, in the order of the design, and each finds what those before it wrote. This memory
stays as it is when a program stops and is loaded again.

## Orders

An order stands until the program changes it. 0 leaves the choice to the next computer of the ship, and in the end to
the pilot. Where 1 is yes, 2 is no.

| Address | Format | What |
|---|---|---|
| 160000 | word | The number of the ship to attack |
| 160002 | word | 1 to launch missiles as soon as they are loaded and it is safe, 2 to keep them. If the team does not use missiles, neither does the ship |
| 160004 | float | How far to stay from the target, between the hulls, in metres. Ships with classic flight cannot stop, so they come closer |
| 160010 | word | 1 to roll away from waves of missiles, 2 not to. Only for ships with bands |
| 160012 | word | 1 to retreat, 2 not to. A ship with nothing left to fight with always retreats. With `--break-off=on` a ship with a 1 here can escape, and one with a 2 stays when its team leaves |
| 160014 | word | 1 to point the bow at the target, 2 to show it the best side. A ship that points at its target does not roll away. Only for Newtonian flight |
| 160016 | | Not used |
| 160020 | 7 words | A message for the team. All zeros is no message |
| 160036 | word | The channel on which to send that, and to listen |
| 160040 | vector | The velocity to fly at |
| 160054 | float | In how many seconds to get most of the way there. 0 leaves the steering to the pilot. **Gives the order** |
| 160060 | vector | Where to point the bow. Only for Newtonian flight, like the next two. **The last float gives the order** |
| 160074 | vector | Where the top of the ship should face. It rolls until it is as close to this as it can be. **The last float gives the order** |
| 160110 | word | 1 to keep the bow there whatever happens, 0 to steer first when that is urgent, as a pilot does |
| 160112 | word | 1 to use ECM as soon as it is ready, even if there are no missiles, 2 to save it |
| 160114 | word | The same as 160002, but for pods. With 0, the order at 160002 is for the pods too |
| 160116-160177 | | Not used |
| 160200 | 32 words | What each weapon fires at, in the order of the [weapons](#weapons): the number of a ship, or 177777 to hold its fire |

The three orders with directions stay the same in the world while the ship turns. The ship converts them when the
program gives them, which is when it writes the last byte: 160057 for the velocity, 160073 for the bow and 160107 for
the top. Without that write the old order stands, whatever is in the rest. Write it again to give the same directions anew.

A float that is infinite or not a number counts as 0. If one of a vector is, the whole vector is 0.

## Damage

A damaged computer loses lines of its tables. A line has 32 bytes and starts at a multiple of 40, and there are 256 of
them, from 100000 to 117777. A lost line has only zeros. The program, the shared memory and the orders are safe.

| Table | Lines | In a line |
|---|---|---|
| Ship | 16, of which 7 are used | See below |
| Parts | 16 | 4 parts |
| Contacts | 64 | 1 contact |
| Missiles | 64 | 1 missile |
| Teammates | 32 | 2 teammates |
| Messages | 32 | 2 messages |
| Weapons | 32 | 1 weapon |

The numbers of entries at 100004 and so on still count the lost ones, unless they are in a lost line themselves. These
are the lines of the ship table:

| Line | What is lost with it |
|---|---|
| 100000 | Time, contacts, parts, target, missiles left, velocity, forward part of the bow |
| 100040 | Rest of the bow, top of the ship, top speed, fuel, distance, missiles that chase the ship, teammates |
| 100100 | Share of hits, messages, position, reach, time to turn, flags, weapons |
| 100140 | Own number, who hit it, when and from where, acceleration, front, back |
| 100200 | Walls, where to go, ships to protect, forward part of their middle |
| 100240 | Rest of their middle, its velocity, when ECM is ready, its energy and cost |
| 100300 | Reach of ECM, pods, number of the computer, how many computers |

A program that needs the number of its computer can keep it from before the first interrupt, as below. It is there again
each time that the program is loaded.

## A program with this layout

This attacks the nearest enemy:

```
r0 = %0
r1 = %1
sp = %6
pc = %7

        . = 0
        jmp @#start

        . = 100                 ; new tables: call step, at priority 7
        .word step, 340

        . = 1000
start:  mov #100000, sp         ; the stack comes down from the tables
        mov @#100310, number    ; which computer this is
        mtps #0                 ; from now on, new tables interrupt us
rest:   wait
        br rest

step:   mov @#100004, r0        ; how many contacts there are
        beq none
        mov #102000, r1         ; the first of them
next:   bit #1, 2(r1)           ; is it an enemy?
        bne found
        add #40, r1
        dec r0
        bne next
none:   clr @#160000            ; the pilot decides
        rti
found:  mov (r1), @#160000      ; attack it
        rti

number: .word 0
```
