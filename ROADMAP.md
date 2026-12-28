# Roadmap

The aim of flock is to explore ways to enhance flocking, in a setting where
physics matters: space, with gravity, atmospheres and limited thrust.

The original specification was lost. This one was reconstructed from the code
in December 2026, and the milestones are new.

## Specification

- The simulation is three-dimensional, in SI units, with a fixed time step.
- A run is repeatable: the same options and seed always give the same result.
- A boid has a mass, a radius, a team and a maximum thrust.
- A boid decides what to do from the present state of the world only. All
  boids decide before any of them moves.
- Each behaviour is a separate package that turns the state of the world into
  a force. A scenario chooses the behaviours of each team and their weights.
- Gravity and drag act on boids whatever they decide, and are not limited by
  their thrust. They do not affect ships with classic flight.
- Obstacles move at constant velocity. A boid that hits one is lost.
- Alarm is part of the state of a boid, and changes after all boids have moved.
- The simulator writes JSON. The viewer only reads that file, and does not
  simulate anything itself.

Each milestone adds a scenario or option to watch in the viewer, and tests
that measure whether the flock does what it should.

## Done

- Flocking: separation, alignment and cohesion (`flock`, `orbit`)
- Environment: moving obstacles, atmospheres, collisions, avoidance and
  gravity compensation (`planet`)
- Web viewer
- Milestone 1, goals (`tour`, `--cruise-speed`)
- Milestone 2, more realistic perception (`rock`, `--field-of-view`,
  `--neighbours`)
- Milestone 3, priorities (`--no-priorities` turns them off)
- Milestone 4, classic flight (`--flight=free` turns it off)
- Milestone 5, teams that differ (`--teams-alike` turns it off)
- Milestone 6, predators and prey (`hunt`, `--hunters`, `--no-alarm`)
- Milestone 7, Newtonian flight (`--flight=newtonian`)

## Milestones

### 1. Goals (done)

A flock used to form and then drift. Teams can now follow a route of
waypoints, and boids without a goal can keep a cruising speed.

### 2. More realistic perception (done)

Boids have a limited field of view, and follow their nearest few teammates
instead of everyone within a fixed distance. Starlings appear to track about
seven neighbours. What we found:

- With a goal, a flock splits around an obstacle and joins up again, and loses
  far fewer boids than an all-seeing one.
- Without a goal, groups that lose sight of each other never meet again. That
  is why `flock` and `planet` still use all-seeing boids.
- Separation has to work all around. When boids did not notice others close
  behind them, slow flocks lost their common direction.

### 3. Priorities (done)

Safety comes first. All forces used to be added up and then cut to the maximum
thrust, so cohesion could weaken avoidance just when it mattered. Now avoidance
gets the thrust it asks for, and other behaviours share what is left. What we
found:

- No boids are lost in `rock` any more, with natural or all-seeing senses.
- Limited thrust was not the main problem. Reserving thrust for avoidance made
  no difference while the flock could still push the other way. Leaving out the
  part of later forces that opposes avoidance is what saves boids.

### 4. Classic flight (done)

The result of the flocking step is a goal, and each boid does its best to meet
it with the ship it has. Ships fly as in classic Elite: they always move the way
they point, and control only speed, roll and pitch, each with a maximum rate and
acceleration. The limits are those of the Oolite ships that the viewer shows,
with speeds and accelerations divided by 25 to suit the size of our flocks. What
we found:

- Flocks fly almost as well in ships as with free thrust. They still split
  around the rock and join up again, without losses, and reach nearly as many
  waypoints on the tour.
- Avoidance did not need to look further ahead. At flocking speeds, a ship turns
  within a few seconds, and it slows down while it turns.
- Ships must ignore tiny sideways corrections. Otherwise a settled flock never
  stops rolling. If they ignore too much, the flock loses its common direction.

### 5. Teams that differ (done)

Each team has its own list of behaviours, as well as its own ship. Ships are now
their actual size, on the same scale of 1 to 25 as their speeds. What we found:

- Teams spread out along the tour: in the time that Cobras reach 8 waypoints,
  Thargoids reach 11.
- Size matters. Ships that keep a distance between their centres are too close
  together, so they now keep it between their hulls.
- Keeping a distance is not enough when large ships meet at speed. Teams flew
  right through each other until ships looked ahead for collisions with other
  ships, as they do for obstacles.

### 6. Predators and prey (done)

One team hunts and the others flee, and alarm spreads through the flock. A hunter
chases the nearest prey that it sees, and rests after each catch. Prey that see
a hunter become alarmed and flee. They warn the teammates that follow them, who
warn others in turn, and pass on where the hunter is. What we found:

- Warnings save about a quarter of a single flock: three hunters catch about 26
  of 60 prey, instead of 35.
- They only matter if prey do not see far. Prey that see 80 m nearly all round
  hardly gain from them.
- Alarm has a price. A flock that spreads it gets less far along its route.
- Alarm has to end, not just fade. Fleeing comes before goals, so a trace of
  alarm was enough to keep prey from ever going back to their route.

### 7. Newtonian flight (done)

A second way to fly a ship, with real physics. The velocity does not depend on
where the ship points, and nothing slows it down. A strong main engine pushes
forwards, and manoeuvring thrusters turn the ship on three axes. The pilot turns
the nose to where it wants to go, by pitch and yaw together, and coasts when it
wants very little. It does not need to roll. What we found:

- The behaviours did not have to change. Flocks still form, split around the rock
  and fly the tour, only a little slower than with classic flight.
- Ships have to allow for the time it takes to turn. Without that, ships of
  different teams often touch where they meet.
- As with classic flight, ships must ignore small corrections, or they never stop
  turning. The limit is higher here, because every correction means pointing the
  whole ship somewhere else.
- At the planet, ships get past safely, but the flock comes out in a few groups.

### 8. Attack

Armed teams fight each other. Unlike a hunter, which only has to get close, an
attacker has to point its ship at a target and hold it there, while other ships
may be doing the same to it.

- Ships have a laser that fires forwards, with a limited range and rate of fire.
  They also have energy, which hits use up and which recovers slowly. A ship
  without energy is destroyed.
- An attack behaviour picks a target, flies to where it can fire, and breaks off
  before it collides. A ship under fire evades.
- Aiming becomes part of flying. So far the pilot is only told where to
  accelerate, but a Newtonian ship can point one way while it moves another.
- A ship does not fire when a teammate is in the way.
- A new scenario, `battle`, has two or more teams that fight. The file records
  shots, hits and energy, and the viewer shows laser beams and explosions.

Questions to answer: does a flock fight better than the same ships on their own?
Does it help to attack the same target together? Which flight model wins?

### 9. Limited fuel

Thrust uses up fuel, so boids have to coast, use gravity, or slow down in an
atmosphere. With Newtonian flight, the main engine and the thrusters can use
fuel at their own rates.

## Also worth doing

- A faster neighbour search. Every boid looks at every other boid, which
  limits runs to a few hundred boids.
