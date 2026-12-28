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
  a force. A scenario chooses its behaviours and their weights.
- Gravity and drag act on boids whatever they decide, and are not limited by
  their thrust.
- Obstacles move at constant velocity. A boid that hits one is lost.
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

### 4. Thrusters

The result of the flocking step becomes a goal, and each boid does its best to
meet it with the thrusters it has. At present that result is a force, which is
applied directly: a boid can push equally hard in any direction, at once.

- Behaviours decide what a boid wants: a change in velocity. They do not need
  to know how it will be achieved.
- A boid has a heading, and a set of thrusters, each with a direction and a
  maximum thrust. A typical ship has a strong main engine at the back and weak
  manoeuvring thrusters. Turning takes time.
- A separate flight controller chooses the heading and the thrust of each
  thruster to get as close to the goal as it can. It may have to turn around
  to brake.
- The output includes the heading and thrust, so that the viewer can show them
  instead of working them out from the velocity.

The tests should measure how closely boids meet their goals, and whether
flocks still hold together and avoid obstacles. Avoidance will probably have to
look further ahead, to allow for the time it takes to turn.

### 5. Teams that differ

Each team has its own behaviours and limits. At present all boids share one
list of behaviours, and teams differ only in their route and in whom they
align and group with.

### 6. Predators and prey

One team hunts and another flees, and alarm spreads through the flock. This
needs milestone 5.

### 7. Limited fuel

Thrust uses up fuel, so boids have to coast, use gravity, or slow down in an
atmosphere. This works best after milestone 4, when each thruster can use fuel
at its own rate.

## Also worth doing

- A faster neighbour search. Every boid looks at every other boid, which
  limits runs to a few hundred boids.
