# flock

A 3D flocking simulator for boids in space, with gravity and obstacles.
All quantities are in SI units.

    alr build
    bin/flock-driver --output=flock.json
    bin/flock-driver --boids=200 --teams=2 --seed=42
    bin/flock-driver --scenario=orbit
    bin/flock-driver --help

Run the tests with `cd tests && alr run`.

## Scenarios

- `flock` (default): boids start with random positions and velocities in empty
  space, and form a flock. The same seed always gives the same run.
- `orbit`: a single boid in a circular orbit around an asteroid.

## Behaviours

Each boid adds up the weighted forces from a list of behaviours, limited to
its maximum thrust. To add a behaviour, implement
`Flock.Behaviours.Behaviour_Interface` and append it to the list.

- Separation: move away from nearby boids of any team
- Alignment: match the velocity of nearby teammates
- Cohesion: move towards the centre of nearby teammates

Obstacles attract boids, but boids do not avoid or collide with them yet.

## Output

One JSON document, with one frame per line:

    {"format": "flock-1", "units": "SI", "time_step": ...,
     "obstacles": [{"id", "position", "radius", "mu"}],
     "frames": [
       {"step", "time", "boids": [{"id", "team", "position", "velocity"}]}
     ]}

Positions and velocities are `[x, y, z]` arrays. `mu` is the gravitational
parameter (G times mass) in m^3/s^2.
