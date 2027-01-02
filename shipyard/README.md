# shipyard

Ships designed from components, which fight in [flock](../README.md). The way to design them is
inspired by High Guard for Traveller, but the numbers are our own, volumes are in cubic metres,
and mass matters: it decides how fast a ship accelerates and turns.

This is an Alire crate of its own. It needs the same clone of pdp11 as flock (see its README):

    cd shipyard
    alr build
    bin/shipyard-driver share/shipyard/ships/corvette.design    # describe a ship
    bin/shipyard-driver share/shipyard/ships/corvette.design:4 share/shipyard/ships/interceptor.design:12
    bin/shipyard-driver --seed=7 --output=fight.json share/shipyard/ships/frigate.design:2 share/shipyard/ships/corvette.design:5

With numbers behind the designs, teams of them fight. The fight is recorded in `battle.json`, or the
file that `--output` names, for the viewer of flock. With `--planet` they fight around a big planet:
the first team starts in orbit, and the others come from space to attack it. `--weapons=1.5`, `--defence=1.5`
and `--computers=1.5` make components of the designs after them so many times as good, see [Technology](#technology). Run the tests with `cd tests && alr run`.

## Designing a ship

A design is a text file. It starts with the name of the ship, followed by its components. Each
property of a component has a line of its own, and `#` starts a comment. This is a complete ship:

```
ship Patrol boat

hull
  mass      12                    # tonnes, which gives 180 m³ of room

computer                          # flies the ship
  mass      0.5
  program   pilot.bin
  position  0 0 0

bridge
  model     cockpit
  position  2 0 0
  size      auto 3 4              # length, height and width in metres

drive
  mass      4
  position  -4.2 0 0
  size      auto 3 4

power-plant
  mass      4.5
  position  -2.2 0 0
  size      auto 3 4

thrusters
  mass      1
  position  -1 0 0
  size      auto 3 4

fuel-tank
  mass      1
  position  4.5 0 0
  size      auto 3 4

weapon
  model     turret-laser
  mount     up
  position  1 0 0
```

1. Choose the mass of a **hull**. That decides how much room there is inside.
2. Put components in it. Each takes some of the room, adds mass, and may need power.
3. Say where each of them is.
4. Describe the ship with `shipyard-driver`. This shows how large the inside of the hull is, how
   large and where everything is, what is wrong, and what the ship can do.

The folder `share/shipyard/ships` has four designs to copy and change.

A ship cannot be built if it is too full, if components overlap or stick out, if it has no
**computer** or no bridge, or if it has more weapons than hardpoints. One without enough power can,
but it does everything slowly.

### Layout

- Hulls are boxes, one behind the other from the bow to the stern. A component is in the last hull
  before it in the file.
- `position` is that of the centre of the component: metres forward, up and right of the centre of
  its hull.
- The volume of a component is fixed, so `size` gives two of its dimensions, and the third is
  `auto`. Without a `size` it is a cube.
- A turret stands on the hull, on the side that `mount` says. The distance in that direction does not
  matter. It still takes room in the hull, for its machinery, but that has no place.
- Armour goes all around its hull and has no position. It leaves a little less room inside.
- The layout matters. Mass far from the centre makes a ship turn slowly, and shots damage what they
  pass through. Overlaps of less than a centimetre do not count.

### Computers

Computers fly the ships, and a ship whose computers are all broken drifts. The `program` is the
name of a file. It is looked for next to the design first, and then in `share/shipyard/programs`, which has
`pilot.bin`, `gunner.bin` and `patrol.bin`. A name with a directory, such as `../mine/pilot.bin`, starts from the
directory of the design. The README of flock describes
[the programs that there are, and how to write one](../README.md#ship-computers). `pilot.bin` attacks,
flees and dodges, and `gunner.bin` aims the guns and uses ECM. If two computers give the same order,
the first in the file wins, so a second one with the same program is a spare.

`patrol.bin` flies to where the team should go, for when there is no enemy. It
always steers, so put it after all others that do, and after their spares. It needs little time: 0.2 t of
computer is enough. Its source is next to it, and the first lines say how to assemble it.

The pilots of flock still do what no program does: keeping clear of rocks and other ships, and firing
the guns of a ship without `gunner.bin`. They also fly a ship that has no power left for its computers.

`pilot.bin` and `gunner.bin` are copies from the folder `ships` of flock, where their sources are. Copy them
again when they change there; the tests notice if that is forgotten. An executable of another crate finds
the programs when `alr run` or `alr exec` starts it (but not `alr run --skip-build`, which does not say where
shipyard is), or when they are installed with it.

## Components

Of these you choose the `mass`, and the rest follows:

| Component | Each tonne takes | Each tonne gives | Needs power | Cost per tonne |
|---|---|---|---|---|
| `hull` | | 15 m³ of room | 0.003 per m³ of room | 1 |
| `hull` with `shape compact` | | 18 m³ of room | the same | 1 |
| `hull` with `shape dispersed` | | 30 m³ of room, but half the strength | the same | 1 |
| `armour` | 0.2 m³ | Protection, see below | | 1 |
| `drive` | 6 m³ | 1400 kN | 4.2 per tonne | 4 |
| `thrusters` | 5 m³ | 250 kN to turn with, at half the length of the ship from its centre | 2 per tonne | 3 |
| `power-plant` | 5 m³ | 6 of power | | 3 |
| `fuel-tank` | 14 m³ | 0.9 t of fuel | | 0.5 |
| `shield-generator` | 6 m³ | 45 damage at each end for 1 t, and twice that for 4 t | 1 per tonne | 8 |
| `computer` | 2 m³ | A speed of 40: ms of its own time in each second | 2 per tonne | 10 |
| `cargo` | 4 m³ | | | 0.2 |
| `jump-drive` | 5 m³ | Range, see below | 1 per tonne | 8 |

A hull has a `shape`: `long` (the default), `compact` or `dispersed`. A computer has a `program`, and can
have from 1 to 8 `copies` of its tables.

These have a mass of their own:

| Component | `model` | Mass (t) | Volume (m³) | Power | Cost | |
|---|---|---|---|---|---|---|
| `bridge` | `cockpit` | 3 | 30 | 0.5 | 4 | For ships with up to 300 m³ of room |
| | `standard-bridge` | 15 | 120 | 2 | 15 | Up to 6000 m³ |
| | `command-bridge` | 80 | 800 | 10 | 80 | Any ship |
| `sensors` | `civilian` | 1 | 8 | 1 | 3 | Sees 200 m. A bridge alone sees 120 m |
| | `military` | 3 | 20 | 2 | 12 | 250 m |
| | `advanced` | 8 | 45 | 5 | 40 | 320 m |
| `weapon` | `pulse-laser` | 2 | 15 | 2.5 | 8 | 10 damage every 0.2 s, straight ahead |
| | `turret-laser` | 4 | 30 | 4 | 15 | 10 damage every 0.5 s |
| | `barbette` | 10 | 80 | 10 | 45 | 50 damage every second |
| | `point-defence` | 1 | 6 | 1 | 6 | 10 shots a second, only at missiles, and only up to 50 m |
| `missile-rack` | | 1 each | 8 each | | 2 each | As many as `missiles` says |
| `ecm` | | 3 | 25 | 3 | 15 | Against missiles |

All weapons but the pulse laser are turrets, and need a `mount`: `up`, `down`, `left`, `right`, `forward` or
`back`.

- A ship has one bridge, at most 8 computers, one shield generator and one ECM.
- A ship has one hardpoint, and one more for each full 300 m³ of room, up to 32. Each weapon takes one.
  A weapon for point defence does not, but there can be only one of these for each hardpoint. A ship has at most
  32 weapons in all.
- The other weapons are too slow for missiles. They do not aim at them, and if one happens to be in the way of a shot,
  that hits it in 3 of 100 cases. Each shot of point defence hits in 4 of 100 cases. A missile needs less than two
  seconds for the last 50 m, so a few weapons stop most single missiles, but not all of many at once. ECM helps.
  It spares the missiles of its own side, and destroys 9 in 10 of the others next to the ship, but only 3 in 10 at 150 m.
- Armour goes all around its hull. What counts is its thickness: with a mass of *m* tonnes on a
  surface of *A* m², it stops 1 - exp(-*m* / 0.06 *A*) of a hit. A small ship needs less of it, and
  a compact hull less than a dispersed one.
- Jump drives take a ship to another star. The range is 1 light year for each 10% of the ship's mass that is jump
  drives, counted with full tanks and all of its cargo. In a battle they only take up room and power.
- Costs are in credits. They do nothing in flock, but a game can use them.
- The damage that a component can take grows with its mass to the power 2/3.

All these numbers are at the top of `src/shipyard-components.adb`.

## Explodium

Components contain explodium, and one that is damaged can explode:

| Component | Explodium in each tonne |
|---|---|
| `fuel-tank` | 40 for each tonne of fuel that is left |
| `power-plant` | 12 |
| `drive`, `thrusters`, `jump-drive` | 3 |
| `hull`, `armour` | None |
| All others | 0.2 |

- The more damage a component takes, the greater the chance. One that is damaged until it breaks explodes in
  about 4 of 10 cases, whether that takes one shot or many.
- The explosion does as much damage as there is explodium, to the component itself, to all hulls and to what touches it.
  Others take less the further away they are, and none beyond 0.85 m times the cube root of the explodium: 5 m
  for a power plant of 18 t.
- What it damages can explode too, so one shot can start a chain reaction. Armour does not help against this, but it
  stops the shot that would start it.
- One explosion seldom destroys a ship, but a chain reaction often does. A ship that survives can be adrift, because its
  computers are gone. Nobody attacks it any more, and the driver counts it separately.
- So keep power plants and fuel tanks apart, with something harmless in between, and computers away from both.
  `shipyard-driver` shows how much explodium each component has.

## Technology

A game can have better components than those above. `To_Build` takes a factor for each of these, and 1 is as usual:

- `Weapons`: the damage of lasers, but not that of missiles.
- `Defence`: what shields can take and how fast they recharge, and how thick armour is for its mass.
- `Computers`: their speed.

Nothing gets heavier or larger, or needs more power, so a design stays the same.

## Scale

Designs are full size, and flock flies ships at 1 to 25. `To_Build` divides lengths and forces by 25,
keeps masses, and scales torque so that ships turn as fast as at full size. The reach of weapons and
sensors is the exception: it is in the metres of flock's battlefield.

## In Ada

`Shipyard.Files` reads a design, and `Shipyard.Designs` can also make one in a program. `Problems` says what is
wrong with it, and `Shipyard.Layouts` where everything is. `Shipyard.Builds.To_Build` makes a ship that flock
can fly, and `Shipyard.Battles` sets up a battle.

## Not included

Tech levels, crew and staterooms from High Guard. Flock has
carriers and ships with bands, which these designs cannot have yet.
