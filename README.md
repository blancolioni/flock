# flock

A 3D flocking simulator for boids in space, with gravity and obstacles.
All quantities are in SI units.

You need [Alire](https://alire.ada.dev), and a clone of the
[pdp11](https://github.com/blancolioni/pdp11) emulator inside this directory, because it
is not in the Alire index yet:

    git clone https://github.com/blancolioni/flock.git
    cd flock
    git clone https://github.com/blancolioni/pdp11.git

Then build flock and run it:

    alr build
    bin/flock-driver --output=flock.json
    bin/flock-driver --boids=200 --teams=2 --seed=42
    bin/flock-driver --cruise-speed=5
    bin/flock-driver --scenario=tour --teams=2
    bin/flock-driver --scenario=rock --field-of-view=200 --neighbours=5
    bin/flock-driver --scenario=tour --teams=4 --teams-alike
    bin/flock-driver --scenario=tour --teams=4 --flight=free
    bin/flock-driver --scenario=hunt --boids=60 --hunters=3
    bin/flock-driver --scenario=battle --teams=4
    bin/flock-driver --scenario=battle --same-ships --flight=classic,newtonian
    bin/flock-driver --scenario=battle --same-ships --tactics=spread,flock
    bin/flock-driver --scenario=battle --ships=viper,thargoid --boids=20,5 --planet
    bin/flock-driver --scenario=battle --ships=viper,thargoid --boids=20,5 --planet --tactics=motherships
    bin/flock-driver --scenario=battle --ships=viper,fer-de-lance --missiles=early,save --ecm
    bin/flock-driver --scenario=battle --ships=trader,light-fighter --boids=6,12
    bin/flock-driver --scenario=battle --ships=scout --boids=10,10 --shields=on,off
    bin/flock-driver --scenario=battle --ships=scout --boids=10,10 --best-side=on,off
    bin/flock-driver --scenario=battle --ships=ships/gunboat.ship,scout --boids=10,10
    bin/flock-driver --scenario=battle --ships=ships/computer-scout.ship,scout --boids=10,10
    bin/flock-driver --scenario=convoy
    bin/flock-driver --scenario=convoy --boids=6,12 --tactics=alone,flock
    bin/flock-driver --scenario=delivery --save-fuel=on,off
    bin/flock-driver --scenario=planet
    bin/flock-driver --scenario=planet --flight=newtonian
    bin/flock-driver --scenario=orbit
    bin/flock-driver --help

Run the tests with `cd tests && alr run`. To run only some of them, name the
sections: `tests/bin/flock_tests senses routes`. See [ROADMAP.md](ROADMAP.md) for
what is planned.

For runs with many boids, `alr build --release` makes a driver that is about twice as
fast. It is optimised, and does not check the contracts in the code. `alr build` goes
back to the normal one.

## Scenarios

- `flock` (default): boids start with random positions and velocities in empty
  space, and form a flock. The same seed always gives the same run. Add
  `--cruise-speed` to keep the flock moving.
- `tour`: each team flies laps of a route with four waypoints, with a rock
  halfway along each leg.
- `rock`: a flock with a goal has to split around a large rock and join up
  again.
- `hunt`: Thargoids wait at the centre of the route of `tour`, and hunt the
  Cobras that fly along it. `--boids` is the number of prey, in up to 3 teams.
- `battle`: two or more teams of armed ships fight each other among a few rocks,
  or around the planet of `planet` with `--planet`.
- `convoy`: traders fly to a safe place 1.5 km away, past fighters that lie in wait
  for them. See [Convoys](#convoys).
- `delivery`: traders with little fuel fly to a port on the far side of the miniature planet.
  See [Saving fuel](#saving-fuel).
- `planet`: a flock flies through moving rocks, straight at a miniature planet
  with an atmosphere. Add `--no-avoidance` to see what happens when boids do
  not steer around obstacles.
- `orbit`: a single boid in a circular orbit around an asteroid.

## Behaviours

Each boid adds up the weighted forces from a list of behaviours, limited to
its maximum thrust. Avoidance comes first: the other behaviours share the thrust
that is left, and cannot push against it. Use `--no-priorities` to add all
forces up as equals. To add a behaviour, implement
`Flock.Behaviours.Behaviour_Interface` and append it to the list.

- Separation: move away from nearby boids of any team. Ships measure the distance
  between their hulls.
- Passing: steer around other ships on a collision course. Free boids do not do
  this.
- Alignment: match the velocity of nearby teammates
- Cohesion: move towards the centre of nearby teammates

- Avoidance: steer around obstacles on the present course. Large ships brake or push aside in time, even in battle
- Gravity compensation: thrust against gravity
- Goals: fly to the next waypoint on the team's route. The team moves on when
  its centre arrives.
- Cruising: keep a steady speed, in any direction
- Hunting: chase the nearest prey in sight, aiming ahead of it
- Fleeing: fly away from the hunter or enemy that the boid is alarmed about
- Attacking: fly to where the ship's laser can hit its target. Classic ships
  that have passed their target fly on for a while before they turn back.
- Escorting: stay near the centre of the team to protect, and keep up with it
- Evading: move sideways after a hit, unless the ship can fire back. A ship that has to point itself to
  aim only evades while it flees or has no target.
- Dodging: run from a missile until it gives up, unless the ship can shoot it down

## Flight

In `flock`, `tour`, `rock`, `hunt`, `battle` and `convoy`, boids fly ships as in classic Elite. A ship always
moves the way it points, and controls only its speed, roll and pitch. The total
force from the behaviours is what the pilot aims for: it rolls until the way it
wants to go is straight above or below, pitches towards it, and slows down if it
is far off course. Gravity and air do not affect these ships.

Each team has the limits of its own ship, taken from Oolite. Sizes, speeds and
accelerations are divided by 25, to suit the size of a flock:

| Team | Ship | Longest side | Top speed | Acceleration | Roll | Pitch |
|---|---|---|---|---|---|---|
| 1 | Cobra Mark III | 5.2 m | 14 m/s | 6.4 m/s^2 | 2.0 rad/s | 1.0 rad/s |
| 2 | Fer-de-Lance | 3.8 m | 12 m/s | 7.2 m/s^2 | 3.6 rad/s | 1.0 rad/s |
| 3 | Viper | 2.6 m | 12.8 m/s | 6.4 m/s^2 | 2.8 rad/s | 1.8 rad/s |
| 4 | Thargoid | 6.7 m | 20 m/s | 10 m/s^2 | 2.0 rad/s | 1.0 rad/s |

It takes half a second to reach the full roll or pitch rate. With `--flight=free`,
boids push equally hard in any direction, at once. `planet` and `orbit` work this
way unless you choose otherwise, because classic flight ignores gravity.

With `--flight=newtonian`, ships have real physics. The main engine only pushes
forwards, and thrusters turn the ship by roll, pitch and yaw. The velocity does
not depend on where the ship points, so a ship has to turn around to brake. There
is no top speed, and gravity and air matter. The pilot points the ship where it
wants to go and fires the engine, and coasts when it wants less than 0.3 m/s^2.
Yaw has the same limits as pitch.

To give each team its own flight model, list them: `--flight=classic,newtonian`.
Further teams use the last one.

## Teams

Each team of ships also behaves in its own way:

| Ship | Distance it keeps | Speed on `tour` and `rock` | Character |
|---|---|---|---|
| Cobra Mark III | 10 m | 8 m/s | a loose, unhurried convoy |
| Fer-de-Lance | 16 m | 8 m/s | keeps its distance |
| Viper | 6 m | 10 m/s | close formation, quick to align |
| Thargoid | 6 m | 12 m/s | a fast, crowded swarm |

Use `--teams-alike` to make every team behave like the Cobras. They still fly
their own ships. Free boids all behave alike.

## Hunters and prey

A hunter sees prey up to 150 m away. It catches one when their hulls are within
3 m of each other, and then rests for 15 seconds. Hunters without prey in sight
go back to the centre.

Prey see a hunter up to 40 m away, become alarmed, and flee. Alarm passes from
one boid to the teammates that follow it, a little weaker each time, along with
where the hunter is. It fades once the danger is out of sight. With
`--no-alarm`, prey do not warn each other, and hunters catch more of them.

## Battles

A ship chooses the nearest enemy that it sees within 250 m, points at it, and
fires if its laser would pass close to the target and no teammate is in the way.
A beam stops at the first ship or rock that it meets. A hit takes energy, and a
ship without energy is destroyed. A ship with less than 25% of its energy turns
red and flees until it is back to 60%.

The run stops 50 steps after only one team is left; thargons that have gone dead do not
count. If nobody wins, it goes on for 1800 steps, or 3000 with `--planet`, or as many as
`--steps` says.

With `--break-off=on`, or `on,off` for only team 1, a team that is losing leaves for good. It does so when the share of
its ships and their hulls that is left is less than 70% of that of an enemy, or when all its ships fight from far away and
have no missiles left. A ship has escaped, and leaves the simulation, once no enemy can see it. With Newtonian flight it
does not have to brake, so it gets faster than others. [Ships with bands](#ships-of-the-wall) turn one of them to the
enemy on the way, and nobody follows them, because nobody could hurt them. The run ends when one side is gone, and the
driver says who broke off. Small ships hardly ever get away:

    bin/flock-driver --scenario=battle --ships=ships/missile-ship.ship --boids=4,4 --tactics=line --break-off=on --steps=6000

Ships attack at 86% of their top speed and flee flat out. With Newtonian flight there
is no top speed, and pilots go no faster than they can brake from within 15 m:

| Ship | Attacks, classic | Flees, classic | Attacks, Newtonian | Flees, Newtonian |
|---|---|---|---|---|
| Cobra Mark III | 12.0 m/s | 14.0 m/s | 11.9 m/s | 13.9 m/s |
| Fer-de-Lance | 10.3 m/s | 12.0 m/s | 12.6 m/s | 14.7 m/s |
| Viper | 11.0 m/s | 12.8 m/s | 11.9 m/s | 13.9 m/s |
| Thargoid | 17.2 m/s | 20.0 m/s | 14.9 m/s | 17.3 m/s |

Energy, damage and time between shots are Oolite's. The reach of lasers is
divided by 100 and not by 25, or they would reach across the whole battle:

| Ship | Energy | Recharge | Laser | Damage | Reach |
|---|---|---|---|---|---|
| Cobra Mark III | 256 | 4.0 per second | beam | 6 every 0.1 s | 150 m |
| Fer-de-Lance | 150 | 4.5 per second | beam | 6 every 0.1 s | 150 m |
| Viper | 180 | 4.0 per second | beam | 6 every 0.1 s | 150 m |
| Thargoid | 600 | 4.0 per second | turret | 12.5 every second | 175 m |
| Thargon | 150 | 3.0 per second | pulse | 15 every 0.5 s | 125 m |

The turret of a Thargoid fires in any direction, so it does not have to aim. The heat
and energy that lasers cost in Oolite are left out.

Choose how teams fight with `--tactics`, one for all or a list with one for each:

- `flock` (default): stay together, and attack whatever is nearest
- `spread`: the same, but prefer targets that no teammate attacks
- `focus`: the same, but prefer targets that teammates attack
- `alone`: do not align or group with teammates
- `motherships`: stay together, and prefer Thargoids to their thargons

A Viper carries one missile, a Fer-de-Lance two and a Cobra three. A pilot launches
one at a target that it has not been able to hit with its laser for a second, but
not at a thargon, not if a teammate is in the way or next to the target, and not
if a missile of its team is already on its way there. It then waits 5 seconds
before the next.

A missile flies at 30 m/s, turns very fast, and gives up after 300 m. It explodes
next to its target and does at least 180 damage within 1.3 m of a hull when it
closes in, more if it does so fast, and less further away. The blast hurts everyone,
teammates included, and reaches about 17 m. Any laser hit destroys a missile, and so
does a rock or planet. Pilots notice a missile that chases them within 100 m, and
shoot at it if it is in front of them.

- `--missiles=save` keeps missiles for enemies that flee, instead of the default
  `early`, and `none` leaves them out. A list gives each team its own.
- `--no-missiles` leaves them out for everyone.
- `--ecm` lets ships use ECM when a missile chases them. It destroys every missile
  within 150 m, friend or enemy, and works once every 2 seconds. Each use costs 50
  energy, as it does for the player in Oolite, and a ship needs more than that left.
  A pilot who can shoot at the missile tries that first, and uses ECM once it is
  within 30 m. As in Oolite, all ships from there have ECM except most
  Cobras: only 3 in 20 do. [Your own designs](#your-own-designs) can have it too.

Each Thargoid carries five thargons, small robot ships. It launches one every 1.5
seconds once it has a target. Thargons attack whatever is nearest, each for
itself, and never retreat. When their team has no Thargoids left they go dead:
they drift, and nobody attacks them. `--no-thargons` keeps them aboard, and
`--thargons-flock` makes them fly as a flock.

`--ships` chooses the ship of each team: `cobra`, `fer-de-lance`, `viper`,
`thargoid`, or one of the [ships made from parts](#ships-made-from-parts):
`light-fighter`, `scout` or `trader`. It can also be a file with
[your own design](#your-own-designs). Each ship is flown in its own way, whatever team it is in.
`--same-ships` puts all teams in the ship of team 1, for a fair comparison.
`--boids=20,5` gives each team its own number of ships, and one number is divided
evenly. There are as many teams as the longest of these lists, unless `--teams`
says otherwise. If `--ships` lists fewer ships, the last one is used again.

With `--planet`, a planet with gravity and an atmosphere takes the place of the
rocks. The teams start on different sides of it and head for a point above one of
its poles. It blocks sight and lasers. Ships fly with Newtonian flight, because
classic flight ignores gravity.

The engines of large ships can hardly lift them there. Their pilots put staying up first, and ships
with bands show their side with the bow up, so that the engine carries them while they fire. If it
is shot away, they fall. It takes them about three minutes to meet, so give them longer:

    bin/flock-driver --scenario=battle --ships=ships/missile-ship.ship --boids=4,4 --tactics=line --steps=6000 --planet

## Shields

`--shields=on` gives every ship shields, in a battle or convoy, and `--shields=on,off` only
those of team 1. One shield covers the front half of a ship and another the back. Each takes
the damage that comes from its side until it is empty, and comes back slowly.

Elite ships get those of the player in Oolite, where other ships have none: 128 on each
side, and 2 more per second. They recharge with the ship's energy, but leave it the last
quarter unless one of them is down to a quarter itself. Thargons have no shields.

Ships made from parts get a shield generator, which has mass and needs power that they were
not designed for. That makes them slower, and their lasers take longer to reload. If the
generator breaks, the shields are gone. If power runs short, they recharge more slowly.

| Ship | Each side | Recharges | Generator | Power left for everything |
|---|---|---|---|---|
| Light fighter | 40 | 1.5 per second | 0.5 t | 91% |
| Scout | 90 | 3 per second | 5 t | 90% |
| Trader | 130 | 4 per second | 8 t | 95% |

Pilots flee when the ship itself is weak, however full its shields are.

## Convoys

In `convoy`, team 1 has 6 traders, team 2 has 12 light fighters halfway along the
traders' way, and team 3 has 4 scouts that escort the traders. A trader that reaches its
destination is safe and leaves the simulation. The run ends 50 steps after there is nothing
left to find out: when no trader is left, or when nobody can fight any more and no trader
can still arrive. The driver reports how many have arrived.

Traders keep to their course, and their turrets fire at whoever is in reach. Escorts stay
near the traders, and attack enemies that come within 150 m of one. A
[capital ship](#capital-ships) leads the way instead.

- `--boids=6,12,4` sets the numbers of traders, raiders and escorts. Leave out the last
  for no escort.
- `--ships=trader,light-fighter,scout` sets their ships.
- `--tactics` works as in a battle. Traders also have `fight`: they turn to fight when
  enemies are near, instead of flying on. `--tactics=alone,flock` lets each trader fly for
  itself.
- `--fuel=5` fills the tanks of all ships made from parts to 5%. It works for battles too.
  The trip takes less than 1% of a trader's tank, so it needs very little to matter.

Ships fly with Newtonian flight unless `--flight` says otherwise.

## Saving fuel

Usually pilots do not know that their fuel can run out. With `--save-fuel=on`, or `on,off` for
only team 1, they do. It makes no difference as long as they have more than enough.

`delivery` shows this best. Two teams of 4 traders start high above the miniature planet, at
opposite sides, and each has a port nearly halfway round it. The port is low in the atmosphere,
and a ship can only stop there if it is no faster than 8 m/s. Their tanks are filled to only 0.8%:

    bin/flock-driver --scenario=delivery --save-fuel=on,off

A trader that does not save fuel pushes against gravity all the way, runs out of fuel and falls.
One that does looks where it would go with its engine off. Gravity bends that path, and air
slows the ship down.

- As long as the path ends at the port, the pilot does nothing.
- If not, it looks for a small change of speed after which it does, without coming too close
  to the planet or a rock. The less fuel it has left, the more time it is willing to take.
- If it would arrive too fast, it brakes just before the port, when air has already done
  what it can.
- If there is no such path, it flies on as usual and looks again 2 seconds later.

At the end the driver says for each team how many ships arrived, and with how much of their
fuel. `--boids`, `--teams`, `--ships` and `--fuel` work as in a battle. Ships have to be made
from parts to use any fuel, and need Newtonian flight.

In a `convoy`, traders with little fuel do the same on their way to the safe place. Without
gravity, flying straight on is nearly free, so it only matters with a tank that is almost empty.

In a battle, only the fighters of a [carrier](#capital-ships) have a place to go to. Usually they
go back when their tanks are a fifth full. With `--save-fuel=on` they go back when they have
twice the fuel left that this takes. That depends on how far away they are, and how fast they fly
in the wrong direction. `--fuel` also sets how full the tanks of these fighters are.

## Ships made from parts

Next to the ships from Elite there are three of our own, inspired by Traveller. They are
built from parts: a hull, armour, drives, thrusters, a power plant, fuel tanks, weapons,
missile racks, sensors and cargo. What a ship can do follows from the mass of its parts
and where they are:

| Ship | Mass | Acceleration | Pitch | Yaw | Hull | Front armour stops | Weapons | Missiles | Sees |
|---|---|---|---|---|---|---|---|---|---|
| Light fighter | 10 t | 8.0 m/s^2 | 1.7 rad/s | 1.5 rad/s | 130 | 20% | fixed laser, 10 every 0.2 s | none | 200 m |
| Scout | 100 t | 4.5 m/s^2 | 0.9 rad/s | 0.8 rad/s | 260 | 25% | 2 turrets, each 10 every 0.5 s | 3 | 250 m |
| Trader | 200 t | 2.5 m/s^2 | 0.7 rad/s | 0.6 rad/s | 420 | 10% | 2 turrets, each 10 every 0.5 s | none | 220 m |

They all roll at 4 rad/s, and all their lasers reach 150 m. Mass includes full fuel tanks.
Drives burn fuel, which makes a ship lighter and quicker. Flat out, a light fighter has
enough for about 10 minutes, a scout for 11 and a trader for 33. Without fuel a ship can
still turn and fire, but not accelerate.

A laser beam damages the parts that it meets on its way through the ship. Each takes half
of the damage that is left, and the hull takes the rest. If the beam misses the hull, the
parts outside it take all that they can. Armour takes its share first, but only if the beam
meets it before the hull. A missile's blast is spread over the side that faces it, and does
not get through the hull. Where a shot hits is chance, but the same seed always gives the
same run.

Damaged drives, thrusters, power plants, armour and [computers](#damage-to-computers) do less. Other parts work until they
break. Without enough power everything gets slower, a broken tank loses its fuel, a broken
rack loses its missiles, and without sensors a pilot sees only 50 m. A ship is destroyed
when its hull is gone, and flees when it has less than 25% of it left or nothing to fight
with. Nothing is repaired during a battle. These ships only have ECM with an `ecm` part.

A turret covers its own half of the sky, above or below the ship, and 10 degrees more. If
it cannot fire at the ship's target, it fires at the nearest enemy that it can hit. If no
turret can fire at the target, the pilot turns the ship.

With Newtonian flight, pilots show the enemy their best side. They roll so that both
turrets can fire at the target, also while they keep a course. If one end of the ship can
take at least 15% more than the other, because of armour or shields, a pilot who does not
have to point the ship to fire turns that end to the target. `--best-side=off` stops both,
and `--best-side=on,off` leaves them to team 1.

A ship with fixed guns cannot aim while it evades fire, so its pilot attacks instead, and only evades while
it flees or has no target. Ships with turrets evade whenever they are hit. `--evade=on` lets every ship do
that, `--evade=off` none, and `--evade=idle,on` compares the default with the first.

These ships fly with Newtonian flight unless `--flight` says otherwise. Against ships
from Elite, use `--flight=newtonian` for a fair fight, because those still fly classic
by default. With classic flight they do not use fuel, and their top speed is the one
from which they could brake within 15 m.

For ships that work in another way altogether, implement `Flock.Builds.Build_Interface`.

## Capital ships

`ships/cruiser.ship` is a capital ship: 40 m long, 7,100 t, with twelve turrets and shields. Try
one against a swarm, against its own kind, or as the escort of a convoy:

    bin/flock-driver --scenario=battle --ships=ships/cruiser.ship,light-fighter --boids=1,25
    bin/flock-driver --scenario=battle --ships=ships/cruiser.ship --boids=2,2
    bin/flock-driver --scenario=convoy --ships=trader,light-fighter,ships/cruiser.ship --boids=6,24,1

Any ship that reaches further than 6 m from its centre counts as large, if it is longer than it is
wide and high. Smaller ships count as spheres. Large ones differ in these ways:

- They have a length and sides. Others can fly close along them, and a shot damages the part of
  the ship that it hits. Pilots attack the part that is nearest to them.
- Each turret fires at the nearest enemy that it can hit, whatever the pilot attacks. Its shots
  start at the turret, and do not go through the ship.
- They do not dodge shots or missiles. Small ships have to keep out of their way.
- They stop 60 m from their target, and start to brake early, because they turn slowly.
- As an escort, they fly 60 m in front of the traders and stay with them. Raiders attack what they
  meet first, and the turrets do the rest.
- Up to six missiles of a team can chase one at the same time, instead of one.

A blast covers only a part of a large ship.

## Carriers

`ships/carrier.ship` is a capital ship with fewer turrets, and two hangars with eight light
fighters each:

    bin/flock-driver --scenario=battle --ships=ships/carrier.ship,light-fighter --boids=1,30
    bin/flock-driver --scenario=convoy --ships=trader,light-fighter,ships/carrier.ship --boids=6,24,1

- A carrier launches its fighters when it has a target, one from each hangar every 1.5 seconds. They
  leave on the side that is furthest from the target, where the ship covers them. The carrier
  stays 150 m from its target, and tries to keep that distance from large enemies.
- Fighters only attack enemies within 200 m of their carrier.
- They go back when they have lost half of their hull, have little fuel or no missiles left, or
  have had no target for 5 seconds. To land, they have to slow down next to the carrier.
- It takes 15 seconds to refuel and rearm a fighter, and up to 45 more to repair it. Then it can
  go out again. The carrier has enough fuel, missiles and spare parts for all of them.
- Fighters that are aboard are lost with their carrier. Those that are out look for another
  carrier of their team with room, or fight on without one.
- A hangar that is broken cannot launch fighters or take them.

A battle stops soon after the last enemy is gone, so fighters may still be out then. In a convoy
you see all of them land.

## Ships of the wall

`ships/ship-of-the-wall.ship` is inspired by the Honorverse. It is 64 m long and weighs 20,000 t:
thick in the middle, with a narrow neck towards each end and a wider hammerhead at the very ends.
Its drives also protect it:

    bin/flock-driver --scenario=battle --ships=ships/ship-of-the-wall.ship --boids=4,4 --steps=3000
    bin/flock-driver --scenario=battle --ships=ships/ship-of-the-wall.ship --boids=4,4 --tactics=line,flock --steps=3000

- A band above the ship and one below it stop everything, also its own shots.
- A wall on each side takes damage until it is empty, and comes back slowly. It bends beams away, so
  they do only a third of their damage to it. Missiles do all of theirs.
- The bow and the stern are open. A laser gets through up to 30 degrees from straight ahead or
  behind. Missiles can come in at a wider angle, past the edges of the bands and walls.
- Missiles explode where they meet a band or a wall that is not empty. Only the wall takes damage
  then. One that gets inside explodes next to the hull.
- The bands and walls are gone when both drives are broken, or when there is no power or fuel.

Each side has four turrets, and eight launchers that fire together every 10 seconds. The ends have
one turret and two launchers each. Five turrets on each side and one at each end are only for
defence against missiles. They fire at the nearest one that they can hit, whichever ship it
chases, and the other weapons ignore missiles. The missiles of a team that are launched in waves do
not destroy each other when they explode.

Pilots turn their side to an enemy in reach, and their other side when that wall is nearly empty.
When a wave of missiles is about 6 seconds away, they turn a side to it, whatever else they were
doing, so that it does not come in through the open bow or stern. When it is about 1.5 seconds away,
they roll to meet it with a band, and then roll back to fire. `--roll-away` changes that:

- `off`: they do neither.
- `walls`: they wait until both walls are below 5%, and then stay behind a band until one is back to
  20%. They cannot fire then. It makes little difference.
- `on,off` lets only team 1 roll. `--best-side=off` stops turning the side to the enemy too.

`ships/missile-ship.ship` has the same hull, drives, bands and walls, but half as many guns and
waves of 16 missiles. It stays 200 m from its target, out of reach of most guns. Meeting the waves
matters most here. If both teams do it, hardly any missiles get through and most battles are
undecided, so let only one of them:

    bin/flock-driver --scenario=battle --ships=ships/missile-ship.ship --boids=4,4 --tactics=line --roll-away=on,off --steps=3000

With `--close-in=on`, or `on,off` for only team 1, ships that fight from far away come within reach of
their guns when fewer than about one in ten of their missiles hit, or when they have none left. More
battles are settled then, but a team that does it alone usually loses:

    bin/flock-driver --scenario=battle --ships=ships/missile-ship.ship --boids=4,4 --tactics=line --close-in=on --steps=6000

These ships do not form a line of battle by themselves. With `--tactics=line` they do: they
approach side by side, square to the enemy, and then all turn the same way. With `--tactics=pincer` they
split into two lines, which fly around the enemy in opposite directions and then close in, so that
missiles arrive from two sides. It is good to watch, but it usually loses against a line:

    bin/flock-driver --scenario=battle --ships=ships/missile-ship.ship --boids=4,4 --tactics=pincer,line --steps=4000

With `--concentrate=on`, or `on,off` for only team 1, the ships of a line all attack one target and time their
waves so that they arrive together. The nearest ship launches last, and nobody waits longer than 5 seconds for
the others. For ships of the wall it wins about twice as many battles as it loses:

    bin/flock-driver --scenario=battle --ships=ships/ship-of-the-wall.ship --boids=4,4 --tactics=line --concentrate=on,off --steps=3000

Ships with bands can tow missile pods, two by two behind the stern. With `--pods=4` each has four, with ten
missiles in each, and with `--pods=4,0` only those of team 1 do. As soon as its target is in reach, a ship
launches what is in them, one pod a second, and leaves the empty ones behind. These missiles do not fly
straight at the target. They spread out in a ring and close in from all around, so that a ship cannot meet
them all with one band.

The bands do not protect the pods. An explosion within 25 m destroys those that a ship still tows, whoever
launched the missile. Each also weighs 100 t with its missiles, which makes the ship slower. So the more pods
a ship has, the more it can lose.

Four each are enough for three light cruisers to destroy a ship of the wall most of the time, usually within
two minutes:

    bin/flock-driver --scenario=battle --ships=ships/light-cruiser.ship,ships/ship-of-the-wall.ship --boids=3,1 --pods=4,0 --steps=3000

`ships/light-cruiser.ship` is a fifth of the weight, and much weaker. But it has a lance on each side,
after the grav lance in "On Basilisk Station", which empties a wall at once however full it is. It reaches
only 60 m, does no damage to the ship, and takes 20 seconds to recharge. A band stops it.

Pilots of ships with bands guard their walls against it. They roll a band to a lance that reaches them and
is loaded, and back away when one comes within about 100 m. They cannot fire at that ship while the band is in
between. A ship that has a lance of its own does not do this, because it has to come close. A ship of the
wall that guards its walls usually survives three light cruisers. With `--guard-walls=off` they destroy
it about half of the time:

    bin/flock-driver --scenario=battle --ships=ships/light-cruiser.ship,ships/ship-of-the-wall.ship --boids=3,1 --steps=3000
    bin/flock-driver --scenario=battle --ships=ships/light-cruiser.ship,ships/ship-of-the-wall.ship --boids=3,1 --steps=3000 --guard-walls=off

Do not put light cruisers in a line of battle: it stays too far away for their lances and guns.

## Your own designs

A design is a text file whose name ends in `.ship`. Use it wherever `--ships` takes the name
of a ship:

    bin/flock-driver --ships=ships/gunboat.ship,scout --describe
    bin/flock-driver --scenario=battle --ships=ships/gunboat.ship,scout --boids=10,10

`--describe` says what each ship can do, and does not run anything. The folder `ships` has
our three designs, to copy and change, a gunboat with thick front armour, two turrets and
shields, a [cruiser](#capital-ships), a [carrier](#carriers), a
[ship of the wall, a missile ship and a light cruiser](#ships-of-the-wall), and a scout with a
[computer](#ship-computers).

A file starts with the name of the ship, followed by its parts. Each property of a part has
a line of its own, and `#` starts a comment. Order and indentation do not matter within a
part. This is how a design might start, but it still needs a drive, thrusters and power:

    ship Patrol boat
    flown-like scout

    hull
      mass      20
      size      3 0.6 1.2
      strength  150

    weapon
      mass      1.5
      position  0.2 0.42 0      # on top of the hull
      size      0.4 0.3 0.4
      strength  20
      needs     4
      damage    10
      reach     150
      interval  0.4
      turret    up

The name can have letters, digits, spaces and hyphens. Different ships in one run need
different names, and those of the ships from Elite are taken. `flown-like` is `light-fighter`,
`scout`, `trader` or `capital-ship`, and says how its pilots fly. Without it they fly like those of
a scout. A ship with a `band-drive` can also have a line such as `fights-at 200`, before its parts:
how many metres it stays from its target, instead of 100.

All parts have these properties:

| Property | Meaning |
|---|---|
| `mass` | In tonnes. For a fuel tank, without the fuel |
| `position` | Of its centre: metres forward, up and right of the centre of the ship. Default `0 0 0` |
| `size` | Its length, height and width in metres |
| `strength` | Damage that it can take |
| `needs` | Power that it takes, default 0. A `computer` needs at least its `speed` / 20, which is its default |

Some have more, which cannot be left out unless the table says so:

| Part | Property | Meaning |
|---|---|---|
| `hull`, `cargo` | | None. A ship needs a hull |
| `armour` | `protection` | Share of the damage that it stops, such as `20%` |
| `drive` | `thrust` | In kN. 1 kN gives 1 tonne an acceleration of 1 m/s^2 |
| `thrusters` | `torque` | In kN m. More of it turns the ship faster |
| `power-plant` | `output` | Power, in the same unit as `needs` |
| `fuel-tank` | `capacity` | Tonnes of fuel |
| `weapon` | `damage`, `reach`, `interval` | Damage of each shot, metres, and seconds between shots |
| | `turret` | `up`, `down`, `left`, `right`, `forward`, `back` or `all-round`: the half of the sky that it covers. Leave it out for a laser that only fires straight ahead |
| | `targets` | `missiles`, for a turret that is only for defence against missiles, or `walls`, for a lance: a turret without `damage` that empties the wall it hits. Leave it out for one that fires at ships |
| `missile-rack` | `missiles` | How many it holds. The ship launches them one at a time |
| `launcher` | `missiles`, `tubes`, `face` | How many it holds, how many it launches at once, and which way: `up`, `down`, `left`, `right`, `forward` or `back`. All launchers that face the target fire together |
| `band-drive` | `thrust`, `wall`, `recharge` | As for a drive, the damage that the [wall](#ships-of-the-wall) on each side can take, of which a beam does only a third, and what it gains per second. With several, the walls add up |
| `sensors` | `sight` | How far the pilot sees, in metres |
| `shield-generator` | `shield`, `recharge` | Damage that the shield at each end can take, and what it gains per second |
| `hangar` | `fighters`, `carries` | How many fighters it holds, and which: `light-fighter` or `scout`. All hangars of a ship carry the same. Its mass includes them |
| `computer` | `speed`, `program` | Milliseconds of its own time that the [computer](#ship-computers) gets in each second, and the file with its program, from the directory of the design |
| | `copies` | From 1 to 8 [copies of its tables](#copies-of-the-tables), default 1 |
| `ecm` | `energy`, `recharge` | The energy that it can hold, and what it gains per second. It takes 50 to use ECM once. The team also needs `--ecm` |

A ship can have any number of most parts, but at most 32 weapons, one shield generator, one ecm and 8 computers.
On a ship with bands, a turret only fires out of the face that it is mounted on, so those with `up`
and `down` are useless while the drive works.
A ship with a generator always has shields, also with `--shields=off`. `--shields=on` does not
add a generator to a design from a file, but reports that it is missing.

Some advice:

- Put armour ahead of the front of the hull. It does nothing against a shot that meets the hull first.
- If `--describe` says that there is less than 100% of the power that the parts need,
  everything gets slower.
- Mass far from the centre makes a ship turn slowly.

If there is a mistake in the file, the message says where:

    flock-driver: ships/gunboat.ship:18: protection must be a percentage, such as 20%

A design can also say what its [cockpit](#cockpit) looks like in the viewer. That does not change how
the ship flies, and it is not a part, so it has no mass:

    cockpit
      position      2 9 0         # the pilot's eyes
      frame         bridge        # around the windows
      centre        crosshair markers
      top           warnings
      bottom-left   hull shields
      bottom        scanner
      bottom-right  target speed

Everything is optional. Without a `position` the viewer finds a place on top of the ship. `frame` is
`canopy`, `bridge` or `none`. Without it, ships longer than about 12 metres have a bridge, and others a
canopy. The places are
`top-left`, `top`, `top-right`, `left`, `centre`, `right`, `bottom-left`, `bottom` and `bottom-right`.
Each can have several components, from top to bottom. If you name any place, you only get
what you list. Otherwise you get the default, which has all of these:

| Component | Shows |
|---|---|
| `crosshair` | Where the ship points. Only in the `centre` |
| `markers` | Brackets around the target or an arrow towards it, and a diamond around each missile that comes in. Only in the `centre` |
| `target` | Its name, distance, how fast it comes closer, and its hull or energy |
| `scanner` | The ships around this one, each on a line from the disc that shows how far above or below it is |
| `speed`, `engine` | Speed, and how hard the engine pushes. The red piece at the end is what damage took away, so a bar that reaches it is at full power |
| `fuel` | How full the tanks are, for ships that need fuel |
| `hull` | The hull, or the energy of a ship that has that |
| `shields`, `walls` | For ships that have them |
| `missiles` | How many are left aboard, for ships that carry them |
| `pods` | A light for each missile pod: bright while the ship tows it, dark once it is launched, and red if it was destroyed |
| `computer` | Whether each [computer](#ship-computers) runs, has stopped or is broken, and the target that they order |
| `damage` | A small bar for each part, for ships made from parts: green as new, yellow down to 50%, orange down to 25%, and red below that. A broken part is an empty red box |
| `warnings` | Missiles that come in, a hull that is nearly gone, little fuel, no missiles left, lost bands or sensors, computers that do not run, and a ship that nobody flies |

`ships/ship-of-the-wall.ship` and `ships/missile-ship.ship` have a cockpit of their own.

## Ship computers

A ship can have a computer that decides how it fights, with a program that you write. It is a PDP-11 with
floating point, emulated by [pdp11](https://github.com/blancolioni/pdp11). Only simple computers survive the
rigours of space. Or starships are so complicated that the most powerful computers of the future are PDP-11s
in comparison.

`ships/computer-scout.ship` has one, and `ships/closest.s` is its program. There are eleven more to try in its
place: `close-in.s` does the same as `--close-in=on`, and `keep-away.s` stays 140 m from the target, which is a
good way to fight light fighters with `--flight=newtonian`. `attack.s` steers the ship itself, and
`pilot.s` does that too, but also flees, dodges missiles and evades fire when the pilot would. Both are for
small ships with that same flight. `best-side.s` rolls and turns a small ship like this one, and `wall.s` a
[ship of the wall](#ships-of-the-wall), while the pilot steers. Change the `program` line of the ship to use them.

    bin/flock-driver --scenario=battle --ships=ships/computer-scout.ship,scout --boids=10,10

Two more are for a team of ships of the wall, whose computers work together with [messages](#messages):

- `volley.s` does what `--concentrate=on` does: they attack one target, and their waves arrive together. Use it
  with `--tactics=line`.
- `line.s` keeps a line of battle, without `--tactics=line`. With a `speed` of 20 it takes two steps for each
  decision in a team of four. It fights better with 40, which is enough for one step.

Two are for a [convoy](#convoys). `escort.s` protects the traders: it attacks the enemy that threatens them
most, and stays with them if there is none. `trader.s` flies a trader to safety, and dodges missiles.
With `escort.bin` in the scouts:

    bin/flock-driver --scenario=convoy --ships=trader,light-fighter,ships/computer-scout.ship

The last is `gunner.s`. It fires all guns of a ship at one target, and uses ECM at the last moment. It is good for
ships of the wall with `--tactics=line --concentrate=on --ecm`, if they have an `ecm` part.

Ships of the wall and traders have no computer, so add one, like the one below, to a copy of the design in `ships`.
None of the designs has ECM. This is what `gunner.s` was tried with:

    ecm
      mass      30
      size      0.6 0.4 0.6
      strength  100
      needs     10
      energy    100
      recharge  2

To change the program, assemble it with [macro-11](https://github.com/blancolioni/macro-11):

    macro11-driver ships/closest.s --output=ships/closest.bin

You can also [write it in Ada](#programs-in-ada).

The computer is a part of the design:

    computer
      mass      1
      size      0.2 0.15 0.2
      strength  10
      needs     1
      speed     20
      program   closest.bin

A ship can have [several](#several-computers). A small one inside the hull is safest, because a ship without a
working computer [drifts](#damage-to-computers).

With a `speed` of 20, a program gets 2 ms of its own time in each step of 0.1 s. That is about 400
instructions. With less power than the ship needs, it gets less.

Speed costs power. A computer needs at least 1 for each 20 of its `speed`: 2 for a speed of 40. Give the ship a larger
power plant too, or everything gets slower. Only pay for it if the program needs the time.

The program is loaded at address 0, and starts there. In each step the ship fills in the tables below and
causes an interrupt at vector 100. The program does its work, and waits for the next one with `wait`. It keeps
its memory, so it can take several steps to think. The tables do not change until it has returned from the
interrupt, and its orders are for the directions of the ship in those tables. A program that never lets an interrupt through
can read the tables again and again, and they are new in each step. This is all it takes:

            . = 0
            jmp @#start
            . = 100
            .word tables, 340
            . = 1000
    start:  mov #1000, sp
            mtps #0             ; without this, there are no interrupts
    rest:   wait
            br rest
    tables: ...                 ; look at the tables, and give orders
            rti

Addresses are octal, integers are words, and floats are IEEE singles with the low word first. The program can
use the memory below 100000 as it likes, and cannot write to its tables.

| Address | What |
|---|---|
| 100000 | Time in seconds (float) |
| 100004 | How many contacts there are |
| 100006 | How many parts |
| 100010 | The present target, or zero |
| 100012 | Missiles left |
| 100014 | Velocity (vector) |
| 100030 | Which way the bow points, in the directions of the world (vector) |
| 100044 | The same for the top of the ship |
| 100060 | Top speed (float) |
| 100064 | How full the fuel tanks are, from 0 to 1 (float) |
| 100070 | How far the pilot would stay from the target, or zero for the usual distance (float) |
| 100074 | How many missiles chase the ship |
| 100076 | How many teammates there are among the contacts |
| 100100 | Of the last missiles of the team, roughly how many hit, from 0 to 1 (float) |
| 100104 | How many messages there are |
| 100110 | Where the ship is in the world (vector, in the directions of the world) |
| 100124 | The reach of the weapon that reaches furthest (float) |
| 100130 | How many seconds the ship takes to turn around (float) |
| 100134 | Flags, added up, in octal: 1 the ship retreats, 2 it has to point its bow at a target to use all its weapons, 4 it has bands, 10 there is somewhere to go, 20 it is safe there, 40 the ship should keep its course and not fly to its target |
| 100136 | How many weapons there are |
| 100140 | The number of the ship itself |
| 100142 | The number of the ship that hit it last, or zero |
| 100144 | How many seconds ago that was (float) |
| 100150 | Where that ship was then, from where this one is now (vector) |
| 100164 | The most that the engine can do, in m/s^2 (float) |
| 100170 | How much damage the front can take, more or less (float) |
| 100174 | The same for the back |
| 100200 | How full the wall on the left is, from 0 to 1 (float) |
| 100204 | The same for the right |
| 100210 | Where the team should go, from where the ship is now (vector) |
| 100224 | How close to that is close enough, in metres (float) |
| 100230 | How many ships are left that this one should protect |
| 100234 | Where the middle of those is, from where the ship is now (vector). It knows this from any distance |
| 100250 | The velocity of that middle, compared with that of the ship (vector) |
| 100264 | 1 if the ship has ECM that works, and its team uses it |
| 100266 | Tenths of a second until it can use that again, if there is enough energy |
| 100270 | The energy that it has for this (float) |
| 100274 | What it takes to use it once (float) |
| 100300 | ECM destroys all missiles within this many metres, also those of friends (float) |
| 100304 | How many missile pods the ship tows |
| 100306 | Tenths of a second until it can launch the next |
| 100310 | Which computer of the ship this is, from 1, in the order of the design |
| 100312 | How many it has, also if they are broken |
| 101000 | Up to 64 parts of 8 bytes, in the order of the design |
| 102000 | Up to 64 contacts of 32 bytes, nearest first |
| 106000 | Up to 64 missiles that chase the ship, of 32 bytes, nearest first |
| 112000 | Up to 64 teammates of 16 bytes, nearest first |
| 114000 | Up to 64 messages of 16 bytes |
| 116000 | Up to 32 weapons of 32 bytes. Broken ones are left out |
| 140000 | 1000 (octal) bytes that all [computers of the ship](#several-computers) can read and write |
| 160000 | Orders |
| 160020 | 7 words to tell the team |
| 160036 | The channel for messages |
| 160040 | The velocity to steer for, and how soon |
| 160060 | Where to point and how to roll |
| 160112 | ECM and pods |
| 160200 | A word for each weapon |

A vector is three floats: forward, up and right, as in a design. `ldv` loads it at once.

| In a part | What |
|---|---|
| 0 | Its kind: 1 hull, 2 armour, 3 drive, 4 thrusters, 5 power plant, 6 fuel tank, 7 weapon, 8 missile rack, 9 sensors, 10 cargo, 11 shield generator, 12 hangar, 13 band drive, 14 launcher, 15 computer, 16 ecm (these are decimal) |
| 2 | How well it is, in percent. Zero is broken |
| 4 | How full a fuel tank, shield generator, band drive or ecm is, in percent |
| 6 | Tenths of a second until a weapon, missile rack or launcher can fire |

| In a contact | What |
|---|---|
| 0 | Its number |
| 2 | Flags, added up, in octal: 1 enemy, 2 large ship, 4 present target, 10 attacked by a teammate, 20 carries thargons, 40 shows a band, 100 has a lance, 200 that lance reaches us and can fire within a second, 400 one to protect |
| 4 | The gap between the hulls, in metres (float) |
| 10 | Where it is, from the centre of the ship to its centre (vector) |
| 24 | Its velocity compared with that of the ship (vector) |

A missile has the same as a contact, but no flags. The number is that of the missile.

| In a teammate | What |
|---|---|
| 0 | Its number |
| 2 | Its target, or zero |
| 4 | Flags, added up: 1 retreats, 2 hides behind a band |
| 6 | How well its ship is, in percent |
| 10 | Missiles left |
| 12 | The address of its contact, which says where it is |

| In a weapon | What |
|---|---|
| 0 | Flags, added up, in octal: 1 turret, 2 only fires at missiles, 4 lance, 10 only fires out of the face that it is on, because of the bands |
| 2 | Tenths of a second until it can fire |
| 4 | Its reach, in metres (float) |
| 10 | Which way it points at rest (vector). Zero for a turret that the ship is never in the way of |
| 24 | The cosine of the largest angle from there at which it can fire (float) |

An order stands until the program changes it, and zero always leaves the choice to the pilot:

| Order | What |
|---|---|
| 160000 | The number of the target |
| 160002 | 1 to launch missiles as soon as they are loaded and it is safe, 2 to keep them. If the team does not use missiles, neither does the ship |
| 160004 | How many metres to stay from the target, between the hulls (float). Ships with classic flight cannot stop, so they come closer |
| 160010 | 1 to roll away from waves, 2 not to. Only for ships with bands |
| 160012 | 1 to retreat, 2 not to. A ship with nothing left to fight with always retreats. With `--break-off=on` a ship with a 1 here can escape, and one with a 2 stays when its team leaves |
| 160014 | 1 to point the bow at the target, 2 to show it the best side. A ship that points at its target does not roll away. Only for Newtonian flight |
| 160040 | The velocity to fly at (vector) |
| 160054 | In how many seconds to get most of the way there (float). Zero leaves the steering to the pilot |
| 160060 | Where to point the bow (vector). Only for Newtonian flight, like the next two |
| 160074 | Where the top of the ship should face (vector). The ship rolls until it is as close to this as it can be |
| 160110 | 1 to keep the bow there whatever happens, 0 to steer first when that is urgent, as a pilot does |
| 160112 | 1 to use ECM as soon as it is ready, even if there are no missiles, 2 to save it |
| 160114 | The same as 160002, but for pods. With 0, the order at 160002 is for the pods too |
| 160200 | What the first weapon in the table fires at: the number of an enemy, or 177777 to hold its fire. The other weapons follow, a word for each |

With the velocity and the seconds a program steers the ship. The velocity is in the directions of the ship, like the one at 100014.
Write the seconds last, because that gives the order. The ship then remembers the velocity in the directions of the
world, so that it stays the same while the ship turns. For a new velocity, write the seconds again.

A ship that is steered like this does not fly to its target or destination, flee, dodge, evade, escort or keep a
line by itself: that
is up to the program. The pilot still fires, keeps clear of rocks and other ships, stays up near a planet, and
takes a fighter that its carrier calls back home. The bow still turns to the target when the engine is not needed.

The bow and the top of the ship work in the same way: their directions are those of the ship, and stay the same in
the world while it turns. Writing the last float of a vector gives the order, so `stv` always does. A vector of
zeros leaves it to the pilot. The length does not matter. While the bow is held with a 1 at 160110, a small ship
does not turn to avoid a collision either.

A weapon that has a target still aims by itself. If it cannot hit that target, because the ship is in the way or it is
too far away, it does what the pilot wants, just as with 0. A target comes before missiles, so use 0 when the guns
have to shoot those down. Weapons that only fire at missiles have no other targets, but can hold their fire, and a
lance only fires at a ship that shows it a wall. When a weapon breaks, those after it move up in the table.

The contacts are the ships that the pilot knows of, friends included. An order to attack anything but an enemy
among them is ignored, and the pilot chooses as usual.

A program can also make a mistake, such as writing to a table. Then it stops, and its last orders stand. After 3
seconds it is loaded again and starts from the beginning. The end of the run says how often this happened:

    Computers: 6 failures, first that of boid 1 after 0.0 s: ...

`closest.s` does the same as a pilot without orders, except that it measures the distance to large ships
between the hulls, and not between their keels.

### Damage to computers

A computer can be hit like any other part. The more damage it has, the slower it is, and the more of its tables is
gone. They are in lines of 32 bytes, from 100000 to 117777. That is a line for each contact, missile and weapon. With
75% of its health left, about a quarter of the lines have only zeros, and those never recover. The program itself,
its variables, its orders and the memory at 140000 are safe.

So a contact can be missing from the table, although the program counts it. Its number and flags are zero, which
means that it is no enemy. Look at the flags before the distance, because that is zero too. Other zeros can be a
surprise as well, such as a top speed of zero. A program that divides by one stops. It is loaded again after 3 seconds,
but the line is still gone.

Several [copies of the tables](#copies-of-the-tables) make this less likely.

The watchdog that does this only sees programs that stop. One that goes round in circles is not loaded again.

When all computers of a ship are broken, nobody flies it. It drifts on with the same speed and heading, and does not
fire. Others leave it alone, and it counts as lost when they decide whether the battle is over. A ship that never had
a computer is flown by its pilot, and so is one whose computer has no power.

Sensors that are damaged, but not broken, mislead a program without telling it. For a second at a time a ship can be
missing from the tables, or be where it was a second ago. At half health that happens to half of the ships, and to
each in its own time. The pilot is not misled: an order to attack a ship that the tables leave out is fine.

### Copies of the tables

A computer can keep several copies of its tables, with a line such as `copies 3` in the design. A line of the tables is
only gone when damage has destroyed it in all of them. But the copies share the time, so with three copies the program
gets a third of the instructions:

| Computer | Instructions in a step | Lines gone at 75% health | At 50% health |
|---|---|---|---|
| speed 20 | about 400 | 25% | 50% |
| speed 20, 2 copies | about 200 | 6% | 25% |
| speed 20, 3 copies | about 133 | 2% | 13% |
| speed 60, 3 copies, which needs 3 of power | about 400 | 2% | 13% |

Damage makes the computer slower as well. Copies do not help against that, or when it breaks. A second
[computer](#several-computers) does.

### Messages

The computers of a team can talk to each other. What a program writes at 160020 reaches the others of its team
in the next step, wherever they are, and stands until the program changes it. They find it in the table of
messages: the number of the ship that it came from, and then the 7 words. What these mean is up to you: there is
room for a vector and a number. If they are all zero, there is no message. Directions of your ship mean
nothing to another one, so convert them to those of the world first. This tells the others what we attack, and
then attacks what the first of them does:

    tables: mov @#100010, @#160020
            tst @#100104
            beq alone
            mov @#114002, @#160000
    alone:  rti

Programs that say different things need different channels. What a program writes at 160036 is the number of its
channel, for what it says and for what it hears: it only gets the messages of ships that use the same one. Without a
choice it is 0. `line.s` uses 1 and `volley.s` uses 2.

There are no instructions to turn floats into integers. If a message needs more than three floats, send only the
second word of each, which has the sign, the exponent and the first 7 bits. Put 100000 in the place of the other
one, and the number is right to within half a percent. `line.s` does that.

### Several computers

A ship can have up to 8 computers, each with a program of its own: one for the guns, for example, and one for
everything else. Add a `computer` part for each. This is how to use `volley.s` and `gunner.s` together:

    computer
      mass      1
      size      0.6 0.4 0.6
      strength  10
      needs     1
      speed     20
      program   volley.bin

    computer
      mass      1
      size      0.6 0.4 0.6
      strength  10
      needs     1
      speed     20
      program   gunner.bin

They all get the same tables, and a slow program does not hold up the others. For each order, the first computer in
the design that gives one wins, and 0 leaves it to the next, or in the end to the pilot. The velocity and the seconds
at 160040 are one order, and so are the bow and the 1 that keeps it there. Each weapon has an order of its own.

If a computer breaks its orders are gone, and the others go on. The last orders of a program that has failed only
count where the others have none. So a second computer with the same program takes over when the first is hit.

They share the memory at 140000. It is all zero at the start. In each step they work one after the other, in the order
of the design, so each finds what those before it wrote in the same step. A program can be stopped halfway through
writing something, so write the word that says it is complete last.

On each [channel](#messages) a ship sends one message to its team: that of the first computer that has one. So
programs that talk to other ships work together if each has a channel of its own, and a spare computer uses that of
the program it stands in for. With `line.bin`, `volley.bin` and `gunner.bin`, in that order, ships of the wall keep a
line and attack together, without `--tactics=line` or `--concentrate=on`. Give the first a `speed` of 40,
which needs 2 of power.

### Programs in Ada

[minerva](https://github.com/blancolioni/minerva) compiles a part of Ada for the PDP-11. For now this needs its
branch `pdp11-ship-programs`, with the branch `pdp11-fixes` of [tagatha](https://github.com/blancolioni/tagatha).
Write a procedure with the name of its file, without `with` clauses, and build it:

    ships/build.sh ships/closest_ada.adb

This writes `ships/closest_ada.bin`, for the `program` line of a ship. The script looks for minerva and macro-11
in the folders next to this one. If they are elsewhere, set `MINERVA` and `MACRO11` to the two programs. On
Windows, use Git Bash.

The procedure is called in each step, with `ships/start.s` around it. Its variables are new each time. Use
aspects for the tables and the orders, with the addresses from above:

    procedure Dodge is
       Incoming : Integer with Address => 8#100074#;
       Retreat  : Integer with Address => 8#160012#;
    begin
       if Incoming > 0 then
          Retreat := 1;
       else
          Retreat := 0;
       end if;
    end Dodge;

`ships/closest_ada.adb` does the same as `closest.s`, and shows how to go through a table. There are records,
`if`, `while`, `Integer`, `Float`, `Boolean` and `Word`, but no arrays, `for` loops, functions like square root
or brackets in expressions yet. When there are no spare registers, split the expression.

A compiled program is slow. This one takes about 50 instructions for each contact, and `closest.s` takes 14. In a
battle of 10 against 10 it needs two or three steps for a decision. If that matters, give the computer more
`speed`.

## Senses

A boid aligns and groups only with teammates that it can see, and only with the
nearest few of those. In `tour`, `rock`, `hunt` and `battle`, boids see 270 degrees and follow 7
teammates; in other scenarios they see and follow everyone in range. Change this
with `--field-of-view=DEGREES` and `--neighbours=COUNT` (or `all`). Boids notice
obstacles, and other boids that come too close, all around.

## Environment

- Gravity: every obstacle with a non-zero `mu` attracts boids.
- Atmosphere: air gets thinner with altitude, moves with its obstacle, and
  slows boids down. Drag is not limited by a boid's maximum thrust.
- Obstacles move at constant velocity and do not affect each other.
- A boid that hits an obstacle is lost, and is removed from the simulation.
- Boids that touch each other are counted as a contact, but are unaffected. A ship
  counts as a sphere that just holds it.

## Output

One JSON document, with one frame per line:

    {"format": "flock-2", "units": "SI", "time_step": ...,
     "teams": [{"team", "ship"}],
     "designs": [{"ship", "parts": [{"kind", "position", "extent"}]}],
     "obstacles": [{"id", "radius", "mu",
                    "atmosphere": {"surface_density", "scale_height",
                                   "height"} or null}],
     "frames": [
       {"step", "time", "lost", "caught", "destroyed", "arrived", "escaped", "aboard",
        "missiles": [{"id", "team", "position", "velocity"}],
        "blasts": [{"kind", "time", "position", "radius", "missile",
                    "stopped_by", "ship", "pod"}],
        "contacts",
        "obstacles": [{"id", "position", "velocity"}],
        "goals": [{"team", "position", "radius", "reached", "haven"}],
        "boids": [{"id", "team", "position", "velocity",
                   "radius", "engine", "engine_limit", "forward", "up", "alarm",
                   "ship", "inert", "returning",
                   "energy", "fuel", "missiles", "target", "shot": {"end", "hit", "shielded", "lance", "from"},
                   "more_shots": [{"end", "hit", "shielded", "lance", "from"}],
                   "shields": [front, back], "walls": [left, right],
                   "hiding", "pods", "parts": [...],
                   "computers": [...], "ordered"}]}
     ]}

Positions and velocities are `[x, y, z]` arrays. `mu` is the gravitational
parameter (G times mass) in m^3/s^2. `lost` and `contacts` are running totals.
Lost boids no longer appear in `boids`. `goals` has the waypoint that each team
with a route is heading for, and how many it has reached so far. `haven` is only there if
its boids are safe when they get to it. `forward` and
`up` are unit vectors that say which way a ship points, and `radius` is that of
the sphere that just holds it. Boids that do not fly a ship do not have them.
`engine` is the acceleration from the main engine, and `engine_limit` the most that it can give now, for Newtonian flight only.
`caught` lists the ids of the prey caught so far, if there are hunters. `alarm`
is from 0 to 1, and is left out for calm boids.

`arrived` lists those of the traders that have arrived, in a convoy. `escaped` lists the ships that have got away from
a battle, and is only there with `--break-off`.

Only a battle or convoy has `teams`, with the ship of each team, `destroyed`, with the ids
of the ships destroyed so far, and these fields of a boid: `energy`, as a share
of its maximum, `fuel`, as a share of what its tanks can hold and left out if they are full or it needs none,
`missiles`, how many it still has, `target`, the id of the ship that it attacks, and `shot`, if it
has fired since the previous frame. `end` is where that shot ended, and `hit` the
id of the ship that it hit, if any. A ship that has fired several weapons has the
others in `more_shots`. `from` is where the weapon is on a ship made from parts, as
`[forward, up, right]` from its centre. `shields` is how full they are, from 0 to 1, for
ships that have them, and `shielded` is true for a shot that one of them, a wall or a band stopped.
`lance` is true for a shot that empties a wall.
`walls` is how full the walls of a [ship of the wall](#ships-of-the-wall) are. It is left out when
its bands do not work. `hiding` is true while its pilot rolls to put one in the way. `pods` has the
numbers of the missile pods that it still tows, from 1. `parts` has the condition of each part of a damaged ship, from 0
for a broken one to 1, in the same order as in `designs`. `computers` says whether each computer
`runs`, has `stopped` or is `broken`, and `ordered` is the id of the target that they order. A thargon also has `ship`, because it differs
from that of its team. `inert` is true for one that has gone dead, and for a ship that has lost all its computers. Thargons
appear in `boids` when they are launched, with new ids. So do the fighters of a carrier,
which have `ship` too, and `returning` when they are on their way back. `aboard` lists those
that have landed. They are not in `boids` until they go out again, with the same id.

`designs` has the ships made from parts, if there are any. Each part is a box:
`position` is its centre and `extent` how far it goes from there each way, in metres,
both as `[forward, up, right]`. `cockpit` has the components in each place, `eyes` the
position of the pilot, and `frame` what is around the windows, if the design says so.

`missiles` has those in flight, with the id of their `target`, and `blasts` what happened since the previous
frame: an `explosion` next to a ship, a `puff` for a missile that was destroyed or
gave up, an `ecm` pulse, or a `pod` that was destroyed while a ship towed it. `ship` and `pod` say which
one that was. `missile` is the id of the missile that it was, and
`stopped_by` that of the ship whose band or wall it exploded on, if any. Both are left out until the first launch.

## Viewer

A web page that animates the JSON output. It needs Node.js 18 or later.

    cd viewer
    npm install
    npm run dev

Open the address it prints, and drag a JSON file onto the page. The camera
starts on the maximum z side, looking at everything; drag to turn it and scroll
to zoom. Click on a ship, or on its name in the panel, to follow it. Ships are named after their class, such as
Trader 1 and Light fighter 1, and boids without a ship are Boid 1 and so on. Hold the mouse over a
name to see its id in the file. Next to the time is the step of the
simulator, to point at an exact moment.

### Cockpit

While you follow a ship, choose Cockpit in the panel to see what its pilot sees. You can look ahead,
left, right and back, and click on another ship to change to its cockpit. The keys are
`C` for in and out, and `1` to `4` for the way to look. The arrow points to a
target that is out of view. The scanner picks its range from how far away the target is, or
the nearest enemy, and its two lines show what is in view. It shows every ship in
range, also those that the pilot has not seen, but only up to 50 metres when all sensors are broken.
Missiles are only marked in recordings made since the viewer got its cockpit. A design can have
[a cockpit of its own](#your-own-designs).

### Ships

Team 1 flies the Cobra Mark III, team 2 the Fer-de-Lance, team 3 the Viper and
team 4 the Thargoid, unless the file says otherwise. Further teams start again
with the Cobra. Each ship has its own team colour, unless two teams fly the same
one. Ships are drawn
at their real size, except that distant ones are enlarged so that you can see
them. Each ship's edges are lit in its team's colour, which
turns to red when it is alarmed. In a battle, lasers fire bolts in the colour of the
team. A shield that stops one lights up as a blue bubble, or around the hit on a large ship, and a hit on the ship itself is an
orange spark. A recording has at most one shot of each weapon per
frame; record with `--frame-every=1` to see them all. The panel shows the energy of each ship, or
the hull of those made from parts. Energy comes back, and a hull does not. Thargons go dark
when they go dead. The ships are from [Oolite](https://oolite.space),
used under the GPL. See [the credits](viewer/src/assets/oolite/README.md). Ships made
from parts are drawn from the parts in the file. Damaged parts get darker, and broken ones
are black. The panel lists what the ship that you follow has lost, and shows its shields
or walls. Bands are drawn as grey sheets above and below a ship, and walls as blue ones that get
fainter as they get weaker. Lasers and missiles that they stop hit them there, with a blue ring that
spreads over the sheet. In files from before missiles exploded there, they fly on to the hull.
Fighters that are back in their carrier are listed as aboard. Waypoints are only shown if nobody
fights. In a convoy you see where the traders are going.
Engines glow when a ship gains speed or, with Newtonian flight, when they fire. For boids that do not fly a ship, they glow
with thrust, which the viewer works out from the change in velocity that gravity
does not explain.

## Licence

GNU General Public License, version 3 or later. See [LICENSE](LICENSE).
