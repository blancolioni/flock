# flock

A 3D flocking simulator for boids in space, with gravity and obstacles.
All quantities are in SI units.

    alr build
    bin/flock-driver --output=flock.json
    bin/flock-driver --boids=200 --teams=2 --seed=42
    bin/flock-driver --cruise-speed=5
    bin/flock-driver --scenario=tour --teams=2
    bin/flock-driver --scenario=rock --field-of-view=200 --neighbours=5
    bin/flock-driver --scenario=tour --teams=4 --teams-alike
    bin/flock-driver --scenario=tour --teams=4 --flight=free
    bin/flock-driver --scenario=hunt --boids=60 --hunters=3
    bin/flock-driver --scenario=planet
    bin/flock-driver --scenario=planet --flight=newtonian
    bin/flock-driver --scenario=orbit
    bin/flock-driver --help

Run the tests with `cd tests && alr run`. To run only some of them, name the
sections: `tests/bin/flock_tests senses routes`. See [ROADMAP.md](ROADMAP.md) for
what is planned.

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

- Avoidance: steer around obstacles on the present course
- Gravity compensation: thrust against gravity
- Goals: fly to the next waypoint on the team's route. The team moves on when
  its centre arrives.
- Cruising: keep a steady speed, in any direction
- Hunting: chase the nearest prey in sight, aiming ahead of it
- Fleeing: fly away from the hunter that the boid is alarmed about

## Flight

In `flock`, `tour`, `rock` and `hunt`, boids fly ships as in classic Elite. A ship always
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

## Senses

A boid aligns and groups only with teammates that it can see, and only with the
nearest few of those. In `tour`, `rock` and `hunt`, boids see 270 degrees and follow 7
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
     "obstacles": [{"id", "radius", "mu",
                    "atmosphere": {"surface_density", "scale_height",
                                   "height"} or null}],
     "frames": [
       {"step", "time", "lost", "caught", "contacts",
        "obstacles": [{"id", "position", "velocity"}],
        "goals": [{"team", "position", "radius", "reached"}],
        "boids": [{"id", "team", "position", "velocity",
                   "radius", "engine", "forward", "up", "alarm"}]}
     ]}

Positions and velocities are `[x, y, z]` arrays. `mu` is the gravitational
parameter (G times mass) in m^3/s^2. `lost` and `contacts` are running totals.
Lost boids no longer appear in `boids`. `goals` has the waypoint that each team
with a route is heading for, and how many it has reached so far. `forward` and
`up` are unit vectors that say which way a ship points, and `radius` is that of
the sphere that just holds it. Boids that do not fly a ship do not have them.
`engine` is the acceleration from the main engine, for Newtonian flight only.
`caught` lists the ids of the prey caught so far, if there are hunters. `alarm`
is from 0 to 1, and is left out for calm boids.

## Viewer

A web page that animates the JSON output. It needs Node.js 18 or later.

    cd viewer
    npm install
    npm run dev

Open the address it prints, and drag a JSON file onto the page. The camera
starts on the maximum z side, looking at everything; drag to turn it and scroll
to zoom. Choose a boid in the panel to follow it.

Team 1 flies the Cobra Mark III, team 2 the Fer-de-Lance, team 3 the Viper and
team 4 the Thargoid. Further teams start again with the Cobra. Ships are drawn
at their real size, except that distant ones are enlarged so that you can see
them. Each ship's edges are lit in its team's colour, which
turns to red when it is alarmed. The ships are from [Oolite](https://oolite.space),
used under the GPL. See [the credits](viewer/src/assets/oolite/README.md).
Engines glow when a ship gains speed or, with Newtonian flight, when they fire. For boids that do not fly a ship, they glow
with thrust, which the viewer works out from the change in velocity that gravity
does not explain.

## Licence

GNU General Public License, version 3 or later. See [LICENSE](LICENSE).
