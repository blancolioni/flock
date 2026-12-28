# flock

A 3D flocking simulator for boids in space, with gravity and obstacles.
All quantities are in SI units.

    alr build
    bin/flock-driver --output=flock.json
    bin/flock-driver --boids=200 --teams=2 --seed=42
    bin/flock-driver --scenario=planet
    bin/flock-driver --scenario=orbit
    bin/flock-driver --help

Run the tests with `cd tests && alr run`.

## Scenarios

- `flock` (default): boids start with random positions and velocities in empty
  space, and form a flock. The same seed always gives the same run.
- `planet`: a flock flies through moving rocks, straight at a miniature planet
  with an atmosphere. Add `--no-avoidance` to see what happens when boids do
  not steer around obstacles.
- `orbit`: a single boid in a circular orbit around an asteroid.

## Behaviours

Each boid adds up the weighted forces from a list of behaviours, limited to
its maximum thrust. To add a behaviour, implement
`Flock.Behaviours.Behaviour_Interface` and append it to the list.

- Separation: move away from nearby boids of any team
- Alignment: match the velocity of nearby teammates
- Cohesion: move towards the centre of nearby teammates

- Avoidance: steer around obstacles on the present course
- Gravity compensation: thrust against gravity

## Environment

- Gravity: every obstacle with a non-zero `mu` attracts boids.
- Atmosphere: air gets thinner with altitude, moves with its obstacle, and
  slows boids down. Drag is not limited by a boid's maximum thrust.
- Obstacles move at constant velocity and do not affect each other.
- A boid that hits an obstacle is lost, and is removed from the simulation.
- Boids that touch each other are counted as a contact, but are unaffected.

## Output

One JSON document, with one frame per line:

    {"format": "flock-2", "units": "SI", "time_step": ...,
     "obstacles": [{"id", "radius", "mu",
                    "atmosphere": {"surface_density", "scale_height",
                                   "height"} or null}],
     "frames": [
       {"step", "time", "lost", "contacts",
        "obstacles": [{"id", "position", "velocity"}],
        "boids": [{"id", "team", "position", "velocity"}]}
     ]}

Positions and velocities are `[x, y, z]` arrays. `mu` is the gravitational
parameter (G times mass) in m^3/s^2. `lost` and `contacts` are running totals.
Lost boids no longer appear in `boids`.

## Viewer

A web page that animates the JSON output. It needs Node.js 18 or later.

    cd viewer
    npm install
    npm run dev

Open the address it prints, and drag a JSON file onto the page. The camera
starts on the maximum z side, looking at everything; drag to turn it and scroll
to zoom. Choose a boid in the panel to follow it.
