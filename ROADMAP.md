# Roadmap

The aim of flock is to explore ways to enhance flocking, in a setting where
physics matters: space, with gravity, atmospheres and limited thrust.

The original specification was lost. This one was reconstructed from the code
in December 2026, and the milestones are new.

## Specification

- The simulation is three-dimensional, in SI units, with a fixed time step.
- A run is repeatable: the same options and seed always give the same result.
- A boid has a mass, a radius, a team and a maximum thrust.
- A ship has a build, which is what it is made of, and a performance, which is
  what it can do as a whole. Behaviours and flight code only see the performance
  and the overall condition. Only the world has the builds.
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
- Milestone 8, attack (`battle`, `--tactics`, `--same-ships`, `--ships`,
  `--planet`)
- Milestone 9, thargons (`--no-thargons`, `--thargons-flock`,
  `--tactics=motherships`)
- Milestone 10, missiles (`--missiles`, `--no-missiles`, `--ecm`)
- Milestone 11, builds (no options: nothing looks different yet)
- Milestone 12, behaviours that know their ship (no options)
- Milestone 13, ships made from parts (`--ships=light-fighter,scout,trader`)
- Milestone 14, damage to parts (no options)
- Milestone 15, convoys (`convoy`, `--fuel`, `--tactics=fight`)
- Milestone 16, pilots who know their best side (`--best-side`)
- Milestone 17, shields (`--shields`)
- Milestone 18, designs in a file (`--ships=ships/gunboat.ship`, `--describe`)
- Milestone 19, capital ships and carriers (`--ships=ships/cruiser.ship`,
  `--ships=ships/carrier.ship`)
- Milestone 20, ships of the wall (`--ships=ships/ship-of-the-wall.ship`,
  `--tactics=line`, `--roll-away`)
- Milestone 22, saving fuel (`delivery`, `--save-fuel`)
- Milestone 25, fuel, missiles and pods in the cockpit (no options)
- Milestone 26, rolling with the waves (`--roll-away`, `--ships=ships/missile-ship.ship`)
- Milestone 28, walls that bend beams (no options)
- Milestone 29, large ships near a planet (`--planet`)
- Milestone 30, turning a side to the waves (`--roll-away`)
- Milestone 31, closing to gun range (`--close-in`)
- Milestone 32, concentrated fire (`--concentrate`)
- Milestone 33, waves from two sides (`--tactics=pincer`)
- Milestone 34, missile pods (`--pods`)
- Milestone 35, a weapon against walls (`--ships=ships/light-cruiser.ship`)
- Milestone 36, breaking off (`--break-off`)
- Milestone 37, guarding against lances (`--guard-walls`)
- Milestone 38, pods that can be destroyed (`--pods`)
- Milestone 39, turning in time to avoid a rock (no options)
- Milestone 40, damage gauges in the cockpit (no options)
- Milestone 41, ship computers (`--ships=ships/computer-scout.ship`)
- Milestone 42, more orders for ship computers (no options, see `ships/keep-away.s`)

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

### 8. Attack (done)

Armed teams fight each other. Ships have a laser that fires forwards, and energy
that hits use up and that recovers slowly. Pilots pick a target, fly to where
they can fire, evade when hit, and retreat when they are weak. Aiming is now
part of flying: a ship can be told where to point as well as where to
accelerate. Energy and lasers are those of Oolite. What we found, mostly from
fights between equal teams of 20 Cobras:

- Attacking the same target together is a bad idea: teams that do so lose about
  8 in 10 fights. Teams that slightly prefer targets that nobody else
  attacks win about 7 in 10 fights with classic flight, and 9 in 10 with
  Newtonian. Going further for a separate target loses again.
- Flocking does not help in a fight. With classic flight, ships that fight alone
  win about 8 in 10 against a flock, though they collide more often. With
  Newtonian flight it makes no difference.
- Newtonian ships beat classic ones every time, because they can keep pointing
  at a target while they drift.
- That depends on the pilot more than on the ship. Our first Newtonian pilot
  turned away for every small correction, hardly ever fired, and lost every
  time.
- A different ship can win with each flight model. Fers-de-Lance beat Cobras
  with classic flight, and lose to them with Newtonian flight. Thargoids
  usually beat everyone.

### 9. Thargons (done)

Thargoids launch thargons: small robot ships that attack on their own. As in
Oolite, each Thargoid carries five and can launch one every 1.5 seconds. When a
team has no Thargoids left, its thargons go dead and drift. This was the first time
that ships joined the world during a run, and that one team flew two kinds of
ship. What we found, from 40 battles of each kind with 5 Thargoids:

- Thargons turn the battle around. Without them, 20 Vipers always win and lose
  about one ship. With them, the Thargoids win about 9 in 10. It takes about 25
  Vipers to make it an even match.
- It pays to go for the motherships first. With classic flight, 20 Vipers then win
  every battle, instead of none. With Newtonian flight they win about 9 in 10, or 8
  in 10 around a planet.
- It makes no difference whether thargons flock or fight each for itself.

### 10. Missiles (done)

Ships carry a few missiles, which chase their target and explode near it. As in
Oolite, a Viper has one, a Fer-de-Lance two and a Cobra three. The blast hurts
everyone close by. Pilots shoot missiles down or run from them, and ECM is an
option. What we found, from 60 fights between equal teams of 20 Cobras unless noted:

- Missiles decide battles. A team with them beats one without them every time with
  classic flight, and about 9 in 10 times with Newtonian flight. Classic ships are hit
  by two in three missiles, and Newtonian ones by a bit more than one in four.
- It is best to fire them early. Saving them for ships that flee is no better than
  having none, because they rarely catch those.
- A tight formation does not suffer more. With classic flight, ships that fight alone
  still beat a flock, but only 6 in 10 times instead of 8 in 10.
- They are of little use against Thargoids, whose turrets shoot nearly all of them
  down.
- ECM can cancel them out. In 40 battles of each kind, Vipers beat Fers-de-Lance in 30
  without missiles and 2 with them, and in 19 if both also have ECM. An energy cost
  for ECM, and pilots who try their laser first, make them use it on fewer missiles,
  but do not change who wins.

### 11. Builds (done)

Different kinds of ship can now be plugged in. The aim is to have ships that are
built from parts, as in Traveller, next to the ones from Elite. A build works out
the performance of its ship, takes the damage, and decides when the ship is
destroyed. The build of Elite ships is a single store of energy, and their
performance never changes. All runs that we compared are exactly as they were
before.

### 12. Behaviours that know their ship (done)

All ships used to attack at 12 m/s and flee at 14 m/s, whatever they could do. Now
they use a share of their own top speed and acceleration, so fast ships use their
speed, and a ship whose engine is damaged asks for less. Newtonian ships have no top
speed, so for them it is the speed from which they can stop within 15 m. The shares
keep a Cobra as it was. What we found, from 24 battles of each kind:

- The time that a Newtonian ship needs to react is that of a quarter turn, because
  it has to push sideways. For a Cobra that is 2.07 seconds. We had already settled on
  2 seconds by trying. A Viper only needs 1.37.
- Thargoids gain the most, as they are the fastest. 20 Vipers that go for the
  motherships first still win most battles against 5 of them with Newtonian flight, but
  18 instead of 23.
- Between other ships, little changes. Where a team won most battles before, it still
  does, except that Fers-de-Lance and Cobras are now about even with classic flight.
- Newtonian hunters catch fewer prey: in 4 hunts, about 18 of 60 instead of 28. Their engines are not
  strong enough for the speed that we had given them.

Numbers in earlier milestones are from before this change.

### 13. Ships made from parts (done)

A second kind of build, inspired by Traveller: a hull with drives, thrusters, a power
plant, fuel, weapons, sensors and armour. Each part has a mass and a place, and the
performance of the ship follows from them. A heavy ship accelerates slowly, one with its
mass far from its centre turns slowly, and one with too little power does everything
slowly. Drives burn fuel, so a ship gets lighter and quicker as it flies. There are three
designs: a light fighter, a scout and a trader. The viewer draws them from their parts.

A ship can now have up to four weapons, or none, or a drive that does not work.
Behaviours still see only the performance. Hits only wear down the hull for now. Limited
fuel used to be a milestone of its own, but how much a ship carries is up to the scenario.
What we found, from 16 battles of each kind with Newtonian flight:

- The behaviours fly the new ships without knowing about parts. The only new rule is
  that a ship with nothing to fight with flees.
- Light fighters need numbers. 15 of them lose every battle against 15 Vipers, but 20 win
  14 times. They do not stand a chance against Thargoids: 20 lost every battle against 5
  around a planet.
- Turrets make up for a slow ship. 10 traders beat 10 Vipers every time, though they
  accelerate less than half as fast.
- One or two ships can decide a battle between unequal teams. 8 scouts beat 15 light
  fighters 4 times, and 10 scouts 13 times.
- Fuel does not matter in a battle. A light fighter can fire its engine for ten minutes,
  and most battles are decided within one.
- Some battles are never decided, because a hull does not recover, and a ship that is
  badly damaged flees for good.

These numbers are from before parts could be damaged.

### 14. Damage to parts (done)

A shot damages the parts that it meets on its way through the ship, so it matters from
which side it comes. Each part takes half of what is left of the shot, and the hull takes
the rest. Armour only helps if the shot meets it before the hull, so the armour of our
ships, which is at the front, does nothing against an attack from behind. A blast damages
what faces it. Drives, thrusters, power plants and armour get weaker, and other parts work
until they break. The viewer shows what is broken.

Turrets no longer fire through their own ship. One on top covers the upper half of the
sky and one below the lower half, each with 10 degrees to spare. If a turret cannot fire at
what the pilot attacks, it fires at the nearest enemy that it can hit. If no turret can,
the pilot turns the ship. What we found, from 24 battles of each kind with Newtonian
flight unless noted:

- Blind spots alone are a disaster for ships with turrets, and gunners who choose their own
  targets more than make up for them:

  | | No blind spots | Blind spots | And gunners who choose |
  |---|---|---|---|
  | 6 traders beat 12 light fighters | 12 | 2 | 21 |
  | 8 scouts beat 15 light fighters | 8 | 0 | 11 |
  | 5 traders beat 10 Vipers | 2 | 0 | 8 |
  | 10 scouts beat 15 Vipers | 18 | 6 | 22 |

- Parts protect the hull, so ships made from parts last longer than before. 15 light
  fighters now win 6 of 16 battles against 15 Vipers, instead of none.
- Fuel tanks and thrusters are what a ship loses most, and a trader or scout has only one
  tank. When it breaks, the ship drifts, but its turrets still fire. Of the traders that
  were destroyed, about 4 in 10 had lost each of their turrets.
- A turret was almost never hit at first. It took larger turrets, and shots that miss the
  hull and do all their damage to what sticks out of it.
- Around a planet, light fighters now crash: about one in each battle of 20 against 5
  Thargoids. None did before.

### 15. Convoys (done)

A scenario with a purpose: traders have to reach a destination, and fighters try to stop
them. Every battle so far is a fight to the death, which gives a slow trader no reason to
run. The result is how many traders arrive, and the question is whether it helps them to
flock, or to have an escort.

Teams can now be on the same side, protect another team, and have a place where they are
safe. Traders fly on and leave the shooting to their turrets, unless they are told to fight.
The scenario also says how much fuel there is. What we found, from 32 convoys of each kind,
with 6 traders against 12 light fighters:

- An escort helps most. Without one, flocking is the worst that traders can do:

  | Traders that arrive, of 6 | No escort | 4 scouts |
  |---|---|---|
  | Fly as a flock | 0.4 | 3.1 |
  | Fly alone | 2.1 | 3.5 |
  | Turn to fight | 0.8 | 3.7 |

  The averages are accurate to about 0.3 without an escort and 0.15 with one, so with an
  escort the difference between flying alone and fighting may be chance.
- Traders in a flock are close together, so a raider that has finished with one has the next
  in front of it. Raiders in reach fire 59% of the time at a flock and 39% at traders that
  fly alone.
- 6 light fighters are about as good an escort as 4 scouts: 2.7 of 6 traders arrive.
- Fuel hardly matters unless there is very little, because the trip takes less than 1% of a
  trader's tank. With 1% in every tank, 0.8 of 6 traders that fly alone arrive instead
  of 2.1.

### 16. Pilots who know about blind spots and armour (done)

Attackers come from where no turret covers them, or from behind, where there is no armour.
Ships with turrets roll to bring both of them to bear, or turn their armour or an
undamaged side to the enemy. Behaviours only see the performance of a ship, so that has to
say from which sides it is weak. The same goes for shields, which can be down on one side
only.

Defenders do this now. They roll to use all their turrets, and turn the end that can take
more to the enemy. Attackers do not look for weak sides, because everything we tried made
them worse.

We also found a mistake from milestone 14: the armour of our ships started just behind the
front of the hull, so that it did next to nothing against shots from straight ahead. It now
sits in front. This helps light fighters most, because they always face their target. The
numbers of milestones 14, 15 and 17 are from before that. What we found since, from 24
battles of each kind and 32 convoys:

- Knowing your best side decides a battle between equals. 10 scouts or 8 traders who do win
  all 24 battles against as many who do not.
- It also helps against other ships:

  | | Best side off | On |
  |---|---|---|
  | 6 traders beat 12 light fighters | 18 | 23 |
  | 8 scouts beat 15 light fighters | 5 | 15 |
  | 10 scouts beat 15 Vipers | 22 | 24 |

- Traders in a convoy can roll without leaving their course. Without an escort it helps most
  to stay and fight or to fly alone:

  | Traders that arrive, of 6 | No escort | 4 scouts |
  |---|---|---|
  | Fly as a flock | 0.6 | 3.1 |
  | Fly alone | 2.5 | 3.6 |
  | Turn to fight | 2.3 | 3.8 |

- It does not pay to turn a trader for its thin armour. The 10% that it stops is less than
  what is lost by not steering freely, so pilots only turn for a difference of 15%.
- Attackers who circle to the weaker end of their target lose shots on the way. 12 light
  fighters that do so never beat 6 traders, and shielded Vipers lose all 24 battles against
  Vipers who fly straight in. If only those that the target is not fighting go around, it
  still does not help.
- It does not help either to choose targets by the side that they show, or to turn a tougher
  front to the enemy while fleeing.
- Shields still win between equals: 21 of 24 battles for scouts, and all for traders. Light
  fighters are still better off without, with 4 of 24.

### 17. Shields (done)

Shields take damage before the ship does, and come back slowly if they have power. The
ships from Elite have them in Oolite, and we left them out. For ships made from parts, a
shield generator is one more part that needs power and can break. Shields could cover the
front and back separately, as in Elite, so that it helps to turn the other side to the
enemy.

Both are done, for the ships and teams that ask for them. The viewer lights up a shield that
is hit. What we found, from 24 battles of each kind and 32 convoys:

- With the same ships on both sides and shields on one, that side wins every battle between
  20 Vipers, 10 scouts or 8 traders each.
- Light fighters are better off without: 15 of them with shields win 6 of 24 battles against
  15 without. The generator takes 9% of the power, so they fire and accelerate more slowly,
  and that costs more than the shields give. With one that weighs nothing and needs no power
  they win 22.
- If everyone has shields, battles take longer. Vipers against Fers-de-Lance take 96 seconds
  instead of 59, and 4 of 24 are not decided in time. Ships that flee come back later,
  because their energy goes to their shields first.
- 20 Vipers still do badly against 5 Thargoids, but they last longer: 15 of 24 battles are
  decided in time, instead of all of them.
- Shields help traders less than an escort does. In a flock, 1.4 of 6 arrive instead of 0.4,
  and with an escort 3.7 instead of 3.1.

Milestone 16 lets pilots turn the stronger side to the enemy.

### 18. Designs in a file (done)

Read the parts of a ship from a file, so that a new design does not need a new build of
the simulator. A mistake in a design gives a clear message.

Our three designs are now also files, to start from, and give exactly the same runs as the
built-in ones. The gunboat is the first design that only exists as a file. It is a small ship
with thick front armour, two turrets and shields. What we found, from 24 battles of each kind
with Newtonian flight:

- 10 gunboats win all battles against 15 Vipers, 15 light fighters or 8 traders, and 20 against
  10 scouts, though one has less than two thirds of the mass of a scout.
- The shields make the difference against scouts: without their generator, gunboats win 5.
- Nothing limits a design yet, so the best one is simply the one with the largest numbers. A
  price or a maximum mass would make designs comparable.

### 19. Capital ships and carriers (done)

Ships that are much larger than those we have. A capital ship is slow and tough, and has
many turrets that each choose their own target. A carrier launches fighters, as a Thargoid
does with thargons, but with pilots who can come back to land, refuel and rearm.

The first capital ship is a cruiser. A ship used to count as a sphere
that just holds it, and small ones still do. A large ship is built around a line from bow to
stern, for collisions as well as for shots, and pilots attack the part that is nearest. A ship can
have up to 16 weapons instead of four. What we found, from 24 battles of each kind with
Newtonian flight, and 32 convoys:

- One cruiser destroys 20 light fighters every time, and 25 in 19 of 24 battles. Against 30 it
  still destroys them 9 times and is destroyed twice, and 13 battles are not decided in time: one to
  three fighters are left by then, far away, and more than half of those are fleeing. 35 are too
  many: it is destroyed 10 times and wins 5.
- It beats 25 Vipers every time, and 12 traders and 15 scouts 21 times each. 5 Thargoids never beat
  it, but in 16 battles some of their ships are left at the end.
- An escort has to be in front. Raiders attack what they meet first, so a cruiser that flies 60 m
  ahead of the traders takes all the fire, and can. In the middle of the convoy it hardly helped
  against many raiders:

  | Traders that arrive, of 6 | 12 raiders | 24 raiders |
  |---|---|---|
  | Scouts as escort, 4 or 8 | 3.1 | 0.6 |
  | A cruiser among the traders | 4.3 | 1.6 |
  | A cruiser in front | 6.0 | 5.9 |

- It makes no difference that each turret chooses its own target. If they all prefer the target of the
  pilot, battles against light fighters end the same, because turrets that cannot reach it already
  chose another.
- Missiles do not get through. Of the 23 that 25 Vipers launch at a cruiser, its turrets shoot down 21,
  and it makes no difference whether they come one by one or six at a time.
- A large ship has to think ahead. At first cruisers kept closing in until they touched their target,
  bumped into each other, and hit rocks because the pilot would not stop aiming. Now they stop at a
  distance, look 15 seconds ahead, and turn away in time. They still hit a rock if they have lost their
  thrusters.
- It does not pay to chase small ships. A cruiser that tried to match the speed of each fighter was
  busy turning: against 25 Vipers it won 14 of 24 battles and lost 2, instead of winning all.

The first carrier has 8 turrets instead of 12, and 16 light fighters. Its fighters have a pilot
who can land, and a new part, the hangar, says which fighters a ship carries. What we found, from
32 battles of each kind with Newtonian flight, and 32 convoys:

- It is much better than a cruiser against many small ships. It destroys 30 light fighters every
  time, and nearly all of its own survive. Against 40 it wins 20 battles and is destroyed 6 times. A
  cruiser wins none of those, and is destroyed 24 times. 25 Vipers never win either.
- It is worse against a large ship: a cruiser destroys it in 25 battles, and never loses.
- Fighters have to gather before they fight. They leave on the side of the carrier that is
  furthest from the enemy, where its hull covers them. When they left towards the enemy, they were
  destroyed one by one: with 35 light fighters against it, the carrier won 7 battles instead of 29.
- For the same reason it does not help to launch early, as soon as the sensors see someone: against
  40 light fighters, the carrier then wins 2 battles.
- Fighters stay within 200 m of their carrier. With 100 m they have too little room, and the
  carrier wins 7 of those battles. From 150 m on it hardly matters.
- Fighters rarely come back because of damage. One that gets hit is usually destroyed within a
  second or two, and it hardly matters at what damage they turn back. They do come back when there is
  nobody left to fight nearby, and then go out again.
- In a convoy with a carrier in front, 5.9 of 6 traders arrive against 24 raiders, as with a
  cruiser. Against 32 it is 4.3, and 5.9 with a cruiser: an escort has to take fire, and a cruiser
  can take more.
- Landing takes care. Pilots who braked as late as their engine allows forgot the time that it takes
  to turn around, and hit the carrier. Now they slow down early. Fighters still bump into each
  other when all of them are out, about 7 times in a battle.
- Two carriers that meet do not decide it within three minutes. They keep their distance, and send
  their fighters out again and again.

A carrier cannot repair itself, and carries only one kind of fighter. Its supplies never run out.

### 20. Ships of the wall (done)

Capital ships in the style of the Honorverse, with a drive that is also their best defence.
The hull is long: thick in the middle, tapering to a narrow neck towards each end, and wider
again at the very ends, like a hammerhead. Two bands of bent space, above and below the
ship, come with the drive:

- Nothing gets through the top and bottom, in either direction, as long as the drive works.
- Sidewalls protect the left and right. They are strong, but enough hits get through or
  wear them down.
- The front and back are open. A shot straight down the length of the ship does the most
  damage.

Most of the missile launchers and beam weapons are along both sides and fire in broadsides,
with only a few at each end. So a ship has to show its side to fight, and can roll to hide
behind a band when it wants to survive. It cannot fire that way either. Missiles come in
waves, to swamp the defences.

What we wanted to see is whether a line of battle forms by itself, whether crossing in front
of an enemy pays off, and when a pilot should roll away. Unless it says otherwise, these are battles
of four against four, for up to five minutes. Each comparison is 64 battles, 32 from each side. The
numbers were measured again after [milestone 28](#28-walls-that-bend-beams-done):

- No line forms by itself. The headings of a team are as different as if they were random. Each
  pilot matches the velocity of its own target, so the battle falls apart into duels that drift
  away.
- Following the ship ahead does not make a line either. When the leader turns its side to the
  enemy, the place of everyone behind it swings away. What works is a line that is square to the
  enemy, which moves as one, and where each ship has a place (`--tactics=line`).
- Such a line is worth it. If nobody rolls away, it wins 44 battles against ships without one, and
  loses 15. It is still a loose line: the ships are beside each other, but often turn away from
  it to get back to their place.
- Crossing in front of an enemy pays off. In a test with two ships that cannot turn, one that has
  its bow to the side of the other is gone after 30 seconds, and the other has no damage to its hull.
  Side by side, both have 81% of their hulls left by then. So the enemy goes down sooner,
  and it hardly hits back. If it can turn, it does so slowly: shots through the bow
  damage its thrusters.
- Staying behind a band until the walls recover makes little difference. Pilots who do it when both
  walls are below 5%, until one is at 20%, win 31 battles against those who never do, and lose 24,
  which may be luck. They cannot fire meanwhile. What does pay off is to roll just before a wave arrives, which is
  milestone 26.
- If both teams stay behind their bands like that, 5 of 32 battles are undecided after five minutes.
  If nobody rolls, 3 of 32 are.
- Defences stop about half of the missiles. A wave is eight, and five turrets on that side can
  each stop one or two. Of the others, more explode on a band or wall than reach a hull.
- One ship of the wall beats a cruiser in 29 of 32 battles, 15 scouts in all 32, and two cruisers in
  24. Three of them, which together weigh about as much, destroy it in 16, and lose 9. They attack
  from several sides. Against 25 light fighters it wins 15 and loses 5.
- A lone ship gains little by staying behind a band. With `--roll-away=walls` it survives 29 of 32
  battles against two cruisers, instead of 27, and 19 against three, instead of 16.

The bands of one ship do not protect the ships behind it. A ship that flees shows its stern, where it
has no wall. The line knows where all enemies are, however far away.

### 21. A faster neighbour search (done)

Every boid looked at every other boid, which limited runs to a few hundred boids. The results
are exactly the same as before: 27 runs of all kinds gave the same files, byte for byte.

- Most of the time did not go to finding neighbours, but to reading and copying whole boids, which
  are several kilobytes each. The world now keeps a small list with only the position, number
  and team of each boid, and looks at the boid itself when it is near enough.
- With 400 boids a step takes about 20 to 50 ms, instead of 40 to 100. With 1200 it takes about
  200 ms. An optimised build, `alr build --release`, is about twice as fast again and gave the same
  files in those 27 runs.
- Moving boids apart at the start took 9 seconds with 1200 boids, and now takes less than one.
- There is no grid. Boids start close together and look 50 m or more around them, so most of them
  are in range of each other. Going through the small list is only a few percent of the time.

### 22. Saving fuel (done)

The second half of milestone 15. With `--save-fuel=on`, pilots with little fuel coast, use gravity,
slow down in an atmosphere, and turn back in time. [The README](README.md#saving-fuel) says how.

- What counts is not how full a tank is, but by how much the ship can still change its speed. For a
  trader that is about 50 m/s for each percent. A pilot starts to save when it has less than three
  times what its trip usually takes.
- Coasting, gravity and air are not three habits but one. The pilot predicts the path of its ship
  with the engine off, and looks for the smallest burn that makes it end at the port. The
  predictions know about gravity and air, so the pilots use both without being told to.
- The new scenario `delivery` has two teams with the same trip around the planet. With 4 seeds and 12
  ships in each team, this many arrived, and this is what those had left of their fuel:

  | Fuel | Saving | Left | Not saving | Left |
  |---|---|---|---|---|
  | 0.3% | 40 of 48 | 10% | 0 of 48 | |
  | 0.4% | 48 of 48 | 31% | 0 of 48 | |
  | 0.8% | 48 of 48 | 64% | 0 of 48 | |
  | 1.0% | 48 of 48 | 70% | 28 of 48 | 4% |
  | 1.5% | 48 of 48 | 79% | 48 of 48 | 31% |

- Those that save fuel also get there sooner: after about 60 s, and not 97. They fall most of the
  way, and reach 14 m/s where the others fly at 8. They have their engine off for about 80% of
  the time.
- Without air the same kind of trip takes half as much fuel again, 21 m/s and not 14.
- The first version always chose the way that took the least fuel. That is the slowest way there is,
  and in a convoy the raiders had more time. Now a pilot weighs time against the share of its
  fuel that it would use.
- Fighters with small tanks used to go back to their carrier almost as soon as they were out,
  because a fifth of a small tank is nothing. In 3 battles of a carrier with 2% fuel against two
  cruisers they flew 150 sorties, and came back from all of them. With `--save-fuel=on` they flew
  60, and stayed with the enemy. That did not win any of these battles. None of them ran out of fuel on
  the way home, except when a shot broke their tanks.
- In a convoy there is little to save. With 0.1% fuel and one raider, 17 of 18 traders
  arrived and not 12. With more fuel there is no difference.
- Pilots without a haven or a carrier still fly until their tanks are empty, because they have
  nowhere to go. A pilot that has a rock straight ahead, and no gravity to bend its path, flies as
  usual until it is past it.

### 23. A cockpit view (done)

The viewer can look out of the cockpit of the ship that it follows: ahead, left, right and back. It
turns and rolls with the ship. Over the view is a display with a crosshair, a scanner and
instruments. There is one layout for all ships, and a design in a file can have its own: a
`cockpit` with the position of the pilot, and the names of the components in each of nine
places. [The README](README.md#your-own-designs) lists them. Small ships have a canopy around the
view and large ones a bridge, unless the design says otherwise.

- The ship itself is drawn too, so the default position is on top, high enough to see over it. To
  look back, the pilot sits further back. The viewer works this out from the shape, and
  does not use the places from Oolite.
- The driver adds the target of each missile to the file. The simulator does the same as before.
- The scanner shows all ships in range, and not only those that the pilot has seen, because the
  file does not say which. It does not have fuel or the number of missiles left either, so
  there are no instruments for those.

### 24. Missiles that explode at the bands (done)

A missile explodes where it meets a band or a wall that works, and only reaches the hull through
the open ends or an empty wall. Before, it flew on through them and exploded next to the hull, and
the viewer hid this by drawing the explosion further out.

- The bands and walls are flat sheets, in the simulator too now, where the viewer draws them. Each
  blast in the file has its missile and the ship that stopped it, so the viewer does not have to
  guess any more.
- A wall that is not empty stops a whole missile, however weak it is, and the next one gets
  through. What is left of the blast is too far from the hull to matter.
- Nearly all missiles that reach a hull come in through an open end. More than half of those fly at over
  30 degrees from straight ahead or behind, past the edge of a wall, where it would stop a laser.
- About 70% of the missiles were lost before they got there, as before. We thought that was all the
  work of point defence, until [milestone 26](#26-rolling-with-the-waves-done).

### 25. Fuel, missiles and pods in the cockpit (done)

Three more components for the [cockpit](#23-a-cockpit-view-done): `fuel`, for ships that need
it, `missiles`, for how many are left, and `pods`, with a light for each [missile pod](#34-missile-pods-done).
There are also warnings for little fuel and for no missiles. The file now has the fuel and missiles of each
ship. This goes well with milestone 22, to see why a pilot turns back.

The engine gauge shows how hard the engine pushes compared with what it can do now, and what damage took away.
Before, a crippled ship at full power seemed to be at half.

### 26. Rolling with the waves (done)

In the Honorverse, rolling is a standard tactic, and in our battles it did not work. That was because of
when our pilots did it. They now roll just before a wave of missiles arrives, meet it with a
band, and roll back to fire. A second design, `ships/missile-ship.ship`, fights with
missiles from 200 m. What we found, in battles of four against four in a line:

- Rolling works. Ships of the wall that do it win 76 of 128 battles against those that never do, and
  lose 36. Missile ships win 55 of 64, and lose 4. So it is the default.
- It is cheap. A ship can roll far enough in about a second, and spends 2 to 4% of the battle on it.
  Starting 1 second before the wave arrives is too late: it does not help a ship of the wall, and a
  missile ship much less. From 1.5 to 2.5 seconds it makes little difference.
- Guns are the reason that it matters less to a ship of the wall. They do not come in waves, so there is
  no moment to roll away from them.
- Large waves did not swamp any defences at first. The first missile to explode destroyed the ones next
  to it: with 16 in a wave, most of them. That also made point defence look better than it is. Now
  the missiles of waves from the same team spare each other, and about half get past the defences of a
  ship of the wall, instead of 30%.
- If nobody rolls, missile ships beat ships of the wall in 41 of 64 battles, and lose 13. If both
  do, that is 33 and 24.
- It makes no difference to a lone ship of the wall against cruisers or light fighters, because those
  have no missiles.

### 27. Waves that catch a ship rolling back (tried, not built)

The idea was a counter to [rolling](#26-rolling-with-the-waves-done): ships of a team agree on when to
launch, or send their waves in from several sides. We tried this in a copy of the simulator, with
four missile ships against four, all of which roll. Only one team used the tactic. None of them works,
so there is no option for it:

| Tactic | Battles | Won | Lost |
|---|---|---|---|
| Waves at least 1.5 seconds apart | 64 | 22 | 23 |
| The same, and teammates prefer the same target | 160 | 68 | 56 |
| Only prefer the same target | 160 | 56 | 58 |
| All ships with the same target launch at once | 64 | 18 | 26 |
| The same, and teammates prefer the same target | 64 | 10 | 35 |
| Half a wave, twice as often | 64 | 15 | 31 |
| Two missiles at a time, eight times as often, also at a band | 32 | 8 | 15 |
| Half of each wave comes in from above, half from below | 32 | 3 | 21 |
| Half swings out towards the bow, half towards the stern | 32 | 10 | 15 |

- A second wave does not catch a ship that is rolling back. Its pilot sees every missile that is
  1.5 seconds away, and just stays behind the band for longer.
- Launching together is the worst timing against a ship that rolls: one roll is enough for all of the
  waves. Ships also lose fire while they wait for each other.
- Missiles from above and below mostly meet the bands. Those that swing out along the ship have further
  to fly, and do not get into the open ends often enough to make up for it.
- 68 against 56 may be luck. It would take many more battles to tell.

We also tried pilots who do not see everything. Nothing gets through a band, so we let it block the view
too: a pilot behind one does not see the next wave until the ship has rolled back.

- Rolling still pays off as much: missile ships that do it win 54 of 64 battles, and lose 6.
- Waves that are 0.7, 1 or 1.4 seconds apart still do not help. They win 22, 24 and 21 of 64, and
  lose 25, 22 and 26.
- Nor does a ship that launches half a wave, and the other half 0.6 to 2 seconds later. It wins 7 to 12 of
  48 battles, and loses 20 to 23. About as many of its missiles meet a band as before.
- Damaged sensors do not matter. Those of a missile ship are on top, between the bands, and never broke
  in six battles.

### 28. Walls that bend beams (done)

Guns were too strong between ships of the wall. A wall now bends beams away, so they do only a third of
their damage to it. Missiles still do all of theirs. Beams are as strong as before against ships
without walls, and through an open end or an empty wall. The numbers of
[milestone 26](#26-rolling-with-the-waves-done) and
[27](#27-waves-that-catch-a-ship-rolling-back-tried-not-built) are from before this:

| Battle | Battles | Won before | Lost before | Won now | Lost now |
|---|---|---|---|---|---|
| Ships of the wall that roll, against those that do not | 128 | 76 | 36 | 83 | 33 |
| Missile ships that roll, against those that do not | 64 | 55 | 4 | 56 | 6 |
| Missile ships against ships of the wall, nobody rolls | 64 | 41 | 13 | 49 | 8 |
| The same, both roll | 64 | 33 | 24 | 43 | 11 |
| One ship of the wall against two cruisers | 32 | | 22 | 24 | 5 |

- Missiles matter more between ships with walls. That shows most when missile ships meet ships of the
  wall that also roll: they used to win a few more than they lost, and now four times as many.
- Rolling pays off about as much as before for ships of the wall. 40 battles in a first test
  promised much more, 31 against 8, but that was mostly luck.
- A lone ship of the wall is much stronger against cruisers, which have only guns.
- Making the guns of the ship of the wall weaker instead did not work. With half the damage, it won
  only 8 of 16 battles against one cruiser, and none against two.

### 29. Large ships near a planet (done)

With `--planet`, about two thirds of the ships of the wall and missile ships crashed, and 40% of the
cruisers. None of the small ships did. A missile ship can accelerate at 0.8 m/s^2, and gravity is
0.74 where its hull touches the ground.

- Pilots kept a side to the enemy, even if the engine then pointed the wrong way to stay up. Now a large
  ship only aims if it can stay up meanwhile. With bands, it turns the bow up, which shows a side to
  everyone around it.
- Holding height came last, together with attacking. For ships that have less than twice the
  acceleration they need at the surface, it now comes first. They stay above the height where gravity
  takes half of their thrust, and never sink faster than they can stop.
- Then nobody crashed, but nobody fought either. The two lines hung on opposite sides of the planet,
  because each headed straight for the other. Now there is no line while a planet is in between, and its
  ships go to the meeting point like all others.
- Some ships started low, bow down and falling, and could not turn around in time. Large ships no longer
  start out falling.
- In 24 battles of ten minutes, 4 of 192 ships still crashed. The engines of all four had been shot away.

The approach takes about three minutes, and most battles are undecided after five.

### 30. Turning a side to the waves (done)

A ship with its stern to the enemy let a whole wave fly in through the open end. Its pilot saw the wave
coming for six seconds, and then only rolled, which does not help against missiles from straight
behind. Pilots now turn a side to a wave 6 seconds before it arrives, before anything else except
staying up near a planet, and then [roll](#26-rolling-with-the-waves-done) as before.

Four against four in a line, for up to five minutes, where both teams roll. Each row is 32 battles, or 16 if
both teams turn or neither does:

| Who turns | Missile ships | Ships of the wall |
|---|---|---|
| One team | wins 26, loses 0, 6 undecided | wins 26, loses 2, 4 undecided |
| Both | 16 of 16 undecided | 7 of 16 undecided |
| Neither | 7 of 16 undecided | none undecided |

- This is the strongest tactic so far. Turning 3 or 4 seconds before, or only when the wave comes from
  nearly ahead or behind, works less well or no better.
- It is too good between missile ships. When both teams do it, only 3% of the missiles hit a hull. After
  20 minutes, 8 of 12 battles were still undecided. They stay 200 m apart, where their guns do nothing.
- Missile ships no longer beat ships of the wall: 1 win, 8 losses and 23 undecided in 32 battles.
- The numbers of milestones 20, 26, 27 and 28 are from before this. The waves of
  [milestone 27](#27-waves-that-catch-a-ship-rolling-back-tried-not-built) that come from two sides may
  be worth another try, because a ship can only turn its side to one of them at a time.

### 31. Closing to gun range (done)

Missile ships that all meet the waves hardly hurt each other from 200 m. With `--close-in=on`, a team whose
missiles hit less than about one time in ten comes within reach of its guns, which do not arrive in
waves. It does not go back. In battles of four missile ships against four, for up to ten minutes:

| Who closes in | Battles | Result |
|---|---|---|
| Nobody | 16 | 1 decided |
| Both teams | 24 | 10 decided |
| One team, to 100 m | 48 | it wins 6 and loses 18 |
| One team, to 80 m | 48 | it wins 6 and loses 17 |
| One team, to 150 m | 48 | it wins 5 and loses 10 |

- It breaks some stalemates, but whoever does it alone usually loses. So it is off unless you ask for it. We
  have not found out why it loses.
- It is slow, because a missile ship has only two guns on each side. Against a wall they do 40 damage per
  second together, and it can take 1500.
- Against ships of the wall, which have twice the guns, it made no clear difference.

### 32. Concentrated fire (done)

With `--concentrate=on`, the whole line attacks one target, and its waves arrive together: the nearest ship
launches last. The ships wait until all of them are ready, but for 5 seconds at most. In
[milestone 27](#27-waves-that-catch-a-ship-rolling-back-tried-not-built) this did not help, or made things
worse, but that was before ships turned a side to the waves, and those ships launched at the same time
instead of arriving at the same time.

Battles of four against four in a line, for up to five minutes:

| Ships | Who concentrates | Battles | Won | Lost | Undecided |
|---|---|---|---|---|---|
| Ships of the wall | nobody | 96 | 21 | 22 | 53 |
| | one team | 192 | 65 | 31 | 96 |
| | both | 96 | 26 | 33 | 37 |
| | one team, but without timing its waves | 128 | 26 | 25 | 77 |
| Missile ships | nobody | 32 | 1 | 0 | 31 |
| | one team | 32 | 0 | 0 | 32 |
| | both | 32 | 0 | 1 | 31 |

- The timing is what matters. Only picking the same target makes no difference, so there is no option for that.
- It does not end the stalemate between missile ships. They still meet nearly every wave with a band or a wall.
- With eight ships of the wall on each side, 23 of 24 battles were undecided when one team did it.
- It may also help a pincer. Against a plain line it won 4 and lost 3 of 32 battles, and without
  concentrating 3 and 10. That is too few battles to be sure.
- Pods do not wait for the others. Ships launch them as soon as the target is in reach, as before.

### 33. Waves from two sides (done)

With `--tactics=pincer`, a team splits into two lines. They fly around the enemy in opposite directions, and
close in when they are at least 75 degrees apart, which takes less than a minute. Their ships keep a side to
the enemy on the way. It is good to watch, but it loses, and it is not the answer to
[turning a side to the waves](#30-turning-a-side-to-the-waves-done). Four against four for up to 400 seconds,
32 battles for each row:

| Pincer against a line | Won | Lost | Undecided |
|---|---|---|---|
| Missile ships | 0 | 1 | 31 |
| Ships of the wall | 5 | 16 | 11 |

- Of the missiles at missile ships that split up, 5.6% got through to the hull once they were in place. Of
  those at the line, 3.6% did. With ships of the wall it was 14% and 8%.
- A ship between two waves is not as helpless as we thought. It has two bands and two walls, so when it
  meets one wave with a band, another band or a wall usually faces the other.
- The angle does not last. In the battle that we followed it fell from 106 to about 45 degrees, because
  the ships were busy with the waves and the enemy moved too.
- Swinging around within reach of missiles is worse: 3 won and 17 lost. So they first stay 330 m away.
- With an earlier version we also let both halves attack one target and launch together, and let pilots
  put their bow square to both waves. Neither made a clear difference, so we left them out.

### 34. Missile pods (done)

With `--pods`, each ship with bands tows a few pods of ten missiles. It launches them all at once with its
first wave, which should be large enough to swamp the defences. After that, the battle goes on as before.

A large wave alone does not do that. When the missiles from pods flew straight at the target, nearly all of
them ended on the one band that it rolled towards them. So now they swing out in a ring and come in from all
around. Some then meet a band, some a wall, and some fly in through the open bow or stern.

Battles of up to five minutes, 40 for each row:

| Ships | Pods for each ship | Won | Lost | Undecided |
|---|---|---|---|---|
| 3 light cruisers against 1 ship of the wall | none | 5 | 17 | 18 |
| | 2 | 14 | 13 | 13 |
| | 4 | 38 | 0 | 2 |
| | 4, but flying straight | 7 | 13 | 20 |
| 4 ships of the wall against 4 | none | 11 | 10 | 19 |
| | 4 for one team | 20 | 6 | 14 |
| | 10 for one team | 36 | 0 | 4 |
| | 10 for both | 9 | 16 | 15 |
| 4 missile ships against 4 | none | 0 | 0 | 40 |
| | 4 for one team | 2 | 0 | 38 |
| | 10 for one team | 10 | 0 | 30 |
| | 10 for both | 1 | 2 | 37 |

- They decide battles for the team that has them, but when both teams do, they do not break the stalemate.
  More ships are lost then: with ten pods each, fewer than half are left on both sides, against about half or
  more without pods.
- They are most useful against a few large ships, because all the missiles then go for the same one.
- With ten pods each, about one missile in ten gives up, against one or two in a hundred without. We think that
  is because its target is already gone.
- Pods had no mass then, and could not be hit. [Milestone 38](#38-pods-that-can-be-destroyed-done) changes that,
  and these numbers are from before it.

### 35. A weapon against walls (done)

As the grav lance in "On Basilisk Station": it knocks out a wall at once, but only from very close by. That
gives a light ship a reason to get near a large one. `ships/light-cruiser.ship` has one on each side. It
weighs 4,000 t, against 20,000 t for a ship of the wall. Its lance and its guns reach 60 m, and the lance
fires every 20 seconds at most, at the nearest wall that is more than 20% full.

Light cruisers against one ship of the wall, for up to five minutes, with 40 battles for each row:

| Light cruisers | With lances: won, lost, undecided | Without: won, lost, undecided |
|---|---|---|
| 1 | 2, 38, 0 | not measured |
| 2 | 9, 26, 5 | 2, 33, 5 |
| 3 | 22, 14, 4 | 1, 28, 11 |
| 4 | 36, 2, 2 | 4, 17, 19 |

- The lance decides these battles, and it breaks stalemates. Four light cruisers with lances against four
  without won 34 of 40, and lost none.
- With guns that did 300 damage and everything reaching 70 m, two light cruisers won 15 of 16. That was too
  good for ships with 40% of the weight, so the guns are weaker now and reach less far.
- Pilots did not know about lances yet. The numbers are from before
  [milestone 37](#37-guarding-against-lances-done), or with `--guard-walls=off`.
- In a line of battle, eight light cruisers lost 78 of 80 battles against three ships of the wall, and won
  none. The line stays 120 m away, where their lances and guns do nothing.

### 36. Breaking off (done)

With `--break-off=on`, a team that is losing rolls behind its bands and leaves. The battle ends as a retreat, or as a draw
if both teams leave, instead of when the time is up. The [README](README.md#battles) says when a team gives up, and
when a ship has escaped. A program in a ship's computer can do it too, by ordering a retreat.

The same battles with and without it, where both teams may leave. Four ships of the wall or missile ships fight in a
line against four, three cruisers against three, two carriers against two, and ten Cobras against ten:

| Ships | Battles | Undecided without it | With it | Ships of the team that left still alive without it | With it |
|---|---|---|---|---|---|
| Ships of the wall, 300 s | 32 | 19 | 7 | 24 | 74 |
| Missile ships, 600 s | 24 | 23 | 5 | 48 | 72 |
| Cruisers, 300 s | 20 | 1 | 1 | 0 | 10 |
| Carriers, 300 s | 12 | 12 | 7 | 11 | 38 |
| Cobras, 300 s | 40 | 0 | 0 | 4 | 4 |

- It does more than we thought: most battles between ships with bands now end before the time is up.
- **Teams hardly ever give up too early.** Of the 118 teams that left alone, only 2, both of Cobras, would have won if they had stayed.
  With a limit of 50% instead of 70%, large ships left later and fewer of them got away.
- **The winner has to let them go.** At first the line followed at the same speed, 200 m behind a ship that it could not
  hurt, until the time was up. Now it stops, but only for ships with bands.
- **A ship has to flee from all enemies, not from the nearest,** and must not keep a speed from which it can brake.
  Before that, it went to and fro about 220 m from them.
- How far a ship with bands turns from straight away made no clear difference. It flies at 60 degrees, so that it can keep
  a band between itself and the enemy.
- Small ships cannot escape: the winners are as fast, and shoot them down. It only makes sense for large ones.
- It is off unless you ask for it. Runs without it are the same as before, byte for byte.

### 37. Guarding against lances (done)

The guns of a ship of the wall reach three times as far as a lance, and a band stops it. So pilots now do two
things, unless `--guard-walls=off`:

- They roll a band to an enemy whose lance reaches them and is loaded, or will be within a second.
- They back away when a lance is less than 40 m from reaching them.

Light cruisers against ships of the wall, for up to five minutes, with 80 battles for each row:

| Ships | Without guarding: won, lost, undecided | With guarding: won, lost, undecided |
|---|---|---|
| 2 against 1 | 11, 61, 8 | 1, 66, 13 |
| 3 against 1 | 43, 22, 15 | 4, 32, 44 |
| 4 against 1 | 68, 6, 6 | 15, 7, 58 |
| 5 against 1 | 75, 0, 5 | 26, 3, 51 |
| 8 against 3 | 7, 16, 57 | 1, 10, 69 |

- The two work best together. In shorter trials with four light cruisers against one, these won 36 of 40
  without guarding, 12 when it only rolled, 21 when it only backed away, and 6 when it did both.
- It costs decisions. Most battles against four or five light cruisers are now undecided after five minutes,
  because a ship of the wall cannot fire at a ship that it turns a band to.
- A ship with a lance of its own does not guard. When light cruisers did, none was lost on either side in
  40 battles of four against four. If only one team did, it lost more ships than the other.
- A ship whose lances are all broken does guard.
- We also let a ship keep an empty wall to the enemy while another lance was loaded, to save its good one.
  That made no clear difference, so we left it out.

### 38. Pods that can be destroyed (done)

Ships that have not launched their pods yet should be in a hurry. Making pods weak was not enough for that:
pilots launched all of them as soon as the target was in reach, and in 48 battles only one explosion came
within 15 m of a pod. So now:

- A ship launches one pod a second, so that ten take ten seconds.
- An explosion within 25 m of a pod destroys it, also when a band or wall stops the missile.
- A pod weighs 100 t. Four make a light cruiser about 9% slower, and ten a ship of the wall about 5%.

Battles of up to five minutes, 40 for each row:

| Ships | Pods for each ship | Won | Lost | Undecided |
|---|---|---|---|---|
| 3 light cruisers against 1 ship of the wall | none | 7 | 12 | 21 |
| | 2 for one team | 11 | 10 | 19 |
| | 4 for one team | 32 | 3 | 5 |
| | 4 for both | 18 | 15 | 7 |
| 4 ships of the wall against 4 | none | 13 | 6 | 21 |
| | 4 for one team | 14 | 6 | 20 |
| | 10 for one team | 28 | 1 | 11 |
| | 10 for both | 14 | 12 | 14 |
| 4 missile ships against 4 | 10 for one team | 3 | 0 | 37 |
| | 10 for both | 0 | 0 | 40 |

- When both teams have four pods each, about 4% are destroyed before they are launched. With ten each it is 17%
  for ships of the wall, and 22% for missile ships.
- Pods win fewer battles than in [milestone 34](#34-missile-pods-done), mostly because they no longer all launch
  at once. In 16 battles of each kind, making pods weak alone changed almost nothing.
- Two seconds between pods, or 40 m instead of 25 m, destroys a third to almost half of them.

### 39. Turning in time to avoid a rock (done)

A ship of the wall drifted into a rock with an engine that still worked. It was not the only one: about a quarter of
the missile ships that were lost had crashed. Pilots already added the time for a quarter turn when they looked
ahead, so that was not the reason. We found four:

- Missile waves and aiming came first, until it was too late.
- They only thought of the middle of the ship. When the bow turns away from a rock, 33 m of stern swings into it.
- They only pushed sideways. A slow ship can brake with much less effort.
- Between two rocks, they turned back and forth, or pushed away from one and into the other.

Pilots of large ships now work out how long they can wait before they have to brake, and before they have to push
sideways, with the thrust that they have left. They fight on until 4 seconds before the last moment of the two.
Then the rock comes first, even with a wave on its way. They still roll to meet that with a band. If another
rock is in the way, they brake.

| Battles of up to five minutes | Battles | Crashes before | Crashes now |
|---|---|---|---|
| 4 ships of the wall against 4, in a line | 144 | 28 | 0 |
| 4 missile ships against 4, in a line | 144 | 46 | 2 |
| 8 ships of the wall against 8, up to 200 seconds | 16 | 5 | 0 |
| 4 ships of the wall against 4, not in a line | 16 | 7 | 0 |
| 3 light cruisers against a ship of the wall | 48 | 1 | 0 |

- Missile ships survive a little more often: 7.1 of 8, and 6.8 before. Ships of the wall do not: 3.8 of 8, and 4.0
  before. Those that do not crash are shot instead.
- Cruisers, carriers and small ships did not crash in the battles that we measured, before or now.
- Planets are left out, because [milestone 29](#29-large-ships-near-a-planet-done) takes care of those.

### 40. Damage gauges in the cockpit (done)

The cockpit only listed the parts of the ship that are broken, so a part that was nearly broken went unnoticed.
Now the `damage` component has one bar for each part, in a row for each kind. A bar is green at 100%, yellow
down to 50%, orange down to 25%, and red below that. A broken part is an empty red box. Ships that are not made
from parts have no gauges. The panel next to the view still lists what is broken.

### 41. Ship computers (done)

Tactics are written in Ada, so a new one needs a new build of the simulator. A ship can instead have a computer
that runs a program: a PDP-11 with floating point, emulated by the
[pdp11](https://github.com/blancolioni/pdp11) crate. Each ship has its own. There are two explanations, and
both are true. Only simple computers survive the rigours of space, and starships are so complicated that the
most powerful computers of the future are PDP-11s in comparison.

**What a program decides.** It gives orders, and does not fly the ship. Steering, aiming and rolling stay in
Ada, and so do the rules: an order that the ship cannot follow is ignored. The first version only orders a
target.

**The computer is a part**, with one new kind and two new properties:

```
computer
  mass       2
  position   3 0 0
  size       0.6 0.6 0.6
  strength   30
  needs      1
  speed      20
  program    closest.bin
```

- `speed` is how many milliseconds of its own time it gets for tactics in each second. The rest goes to running
  the ship. With 20, a step of 0.1 s is 2 ms, or about 400 instructions.
- `program` is what macro-11 writes, from the same directory as the design. It is loaded at address 0.
- A ship without a computer is flown as before, and its runs must stay the same, byte for byte.

**Memory.** Addresses are octal, integers are 16-bit words, and floats are IEEE singles with the low word first.

| Address | What | Access |
|---|---|---|
| 000000 - 077777 | Vectors, program, data and stack | all |
| 100000 - 100777 | The ship itself | read |
| 101000 - 101777 | Its parts, up to 64 of 8 bytes | read |
| 102000 - 105777 | Contacts, up to 64 of 32 bytes, nearest first | read |
| 160000 - 160077 | Orders | all |

- The ship: the time, how many parts and contacts there are, its velocity, attitude, top speed, fuel,
  missiles, target and the distance at which it fights.
- A part: its kind, its health in percent, how full it is in percent, and tenths of a second until it is loaded.
  Only fuel tanks, shield generators and band drives can be full. Missiles are counted for the whole ship.
- A contact: its number (one word), flags (one word), the gap between the hulls (one float), and its position
  and velocity relative to the ship (three floats each). These are along the axes of the ship, as in a design:
  forward, up and right. They suit `ldv` as they are.
- The flags of a contact say whether it is an enemy, is large, is the present target, is attacked by a
  teammate, carries thargons, or shows a band.
- A program only sees what the pilot could: the same sight, and nothing that is behind an obstacle if that
  matters to the team. All programs see the world as it was before any ship changes its target.
- Orders start with the number of the target, or zero to leave the choice to the pilot. A number that is not
  that of an enemy among the contacts counts as zero.

**Running it.** New tables cause an interrupt at vector 100, once a step. A program does its work and waits for
the next one with `WAIT`. It keeps its memory between steps, so it can take several steps to think. The line
clock of the emulator is no use here: it counts the time of the computer, which is much slower than ours.

**In the code:**

- `Flock.Computers` has the machine, fills in the tables and reads the orders. It is the only package that
  knows about the emulator.
- The world has the computers, by the number of the boid, next to the builds. They cannot be in a build,
  because builds are copied and a machine is not.
- `Flock.Worlds.Advice` tells the computers what their pilots know, and ignores orders that make no sense. It runs
  them in `Choose_Targets`, before any pilot changes its target.
- A copy of a world has copies of its computers, which go on by themselves.
- A program that fails gives no more orders, and its pilot decides. The driver says why it failed. Since
  [milestone 43](#43-computers-that-break-done) it starts again.
- Everything stays repeatable: a program has no clock but the time in its tables, and no random numbers.

**First, outside flock:**

- macro-11 has `.word` and `. = 1000`, so a program can have both vectors and code. A byte's place in the
  output file is its address. A program must do `mtps #0` before its first `wait`, because the machine starts
  at priority 7, which blocks the interrupt.
- pdp11 is not in the Alire index, so flock pins it to `./pdp11`. Clone it there before building flock:
  `git clone https://github.com/blancolioni/pdp11.git`. Git ignores that directory.

**What we found:**

- Ships without a computer do the same as before. The output of twelve runs is the same byte for byte: seven
  battles, a convoy, and one each of flock, tour, rock and hunt.
- `closest.s` with a fast computer makes the same choices as `Choose_Targets`. Three battles of scouts and three of
  gunboats are the same from start to end, so rounding to single precision never changed a choice.
- Battles of large ships are not always the same. A pilot measures from keel to keel, and the table has the gap
  between the hulls, so "30% closer" is not the same distance. With the girth of both ships added to the gap, two
  battles of ships of the wall and two of cruisers are the same again.
- Thinking slowly costs nothing here. Scouts with `closest.s` fought scouts whose pilots decide, 10 against 10, in
  24 battles for each speed:

  | Speed | Computers win | Pilots win |
  |---|---|---|
  | 20 | 12 | 12 |
  | 5 | 11 | 13 |
  | 1 | 13 | 11 |

  The last order stands until there is a new one, and the pilot takes over when it makes no sense any more. A
  program that has to react to something quick may be different.
- A computer adds about 0.04 ms to a step, of which more than half is for filling in the tables. We expected 0.03.

### 42. More orders (done)

A program can now order the rest of what `--tactics` and its options choose for a whole team:

| Order | Instead of |
|---|---|
| Distance to keep | `fights-at`, `--close-in` |
| Launch missiles now, or not | `--missiles=early` or `save` |
| Roll away from waves, or not | `--roll-away` |
| Retreat, or not | losing most of the hull |
| Point at the target, or show it a side | `--best-side` |

Zero always means that the pilot decides, so a program only has to give the orders that it cares about. With
`--missiles=none` nobody launches, whatever a computer says.

There are new tables of the missiles that chase the ship, and of what the teammates in sight are doing. The
computers of a team can also send each other messages of 7 words, which arrive a step later, so that it does not
matter which computer runs first. The [README](README.md#ship-computers) describes all of this.

What we found:

- `ships/close-in.s` does the same as `--close-in=on`. Eight battles of four missile ships against four are the
  same in each frame. Without the program and the option, all eight go differently.
- `ships/keep-away.s` is something that we do not have in Ada. Scouts that stay 140 m from light fighters still
  reach them with their turrets, and lose fewer ships. In 48 battles for each row:

  | 10 scouts against | Who decides | Won | Lost | Not decided |
  |---|---|---|---|---|
  | 18 light fighters | the pilot | 34 | 13 | 1 |
  | 18 light fighters | keep-away.s | 45 | 3 | 0 |
  | 20 light fighters | the pilot | 15 | 33 | 0 |
  | 20 light fighters | keep-away.s | 25 | 15 | 8 |

- It is a bad idea against other scouts, which have the same turrets: it won 5 of 24 battles, and lost 19. A
  program that sees what it fights, and then decides, would need to know the kind of a contact.
- Other ideas for scouts did not help against scouts: to launch missiles later or not at all, to retreat from
  missiles, to stay away with a weak hull or when outnumbered, or to attack what is closest to the middle of the
  team. Nor did it help ships with bands to pull back until their walls are full again.
- A computer now adds about 0.05 ms to a step for each ship.
- Programs can also be in Ada: see [Programs in Ada](README.md#programs-in-ada). `ships/closest_ada.adb` fights the
  same as `closest.s` when its computer is fast enough. In four battles of 3 against 3, the usual speed is enough.
  With 10 against 10 it needs more than a step to decide, and the battles go differently.

### 43. Computers that break (done)

A computer is hit like any other part. What happens depends on what is damaged. The [README](README.md#damage-to-computers)
has the details.

- **The computer:** its speed goes down with its health, and more and more lines of 32 bytes in its tables have only
  zeros. The program is in ROM, more or less: damage does not change it, nor what it remembers.
- **The sensors:** broken sensors leave the few contacts that the pilot can see without them, as before. Damaged ones
  lose contacts now and then, or report where they were a second ago. The program is not told.
- **The program:** after a fault the last orders stand. After 3 seconds a watchdog loads the program again.
  If another computer of the ship works, its orders come first.
- **For good:** when all its computers are broken, nobody flies the ship, and it drifts. Ships that never had a
  computer are flown as before.

Which lines go comes from the same `Chance` as shots, so runs stay repeatable. The cockpit shows whether each computer
runs, has stopped or is broken, and the target that they order.

What we found:

- A battle is over when one side has only ships that drift, just as with dead thargons. Others do not fire at them.
- **The size of a computer matters most.** The scout first had one of 0.6 by 0.4 by 0.6 m, which breaks after a
  few hits. 10 of those lost all 32 battles against 10 scouts with a pilot, and 306 of the 320 ships drifted. Now it
  has one of 0.2 by 0.15 by 0.2 m.
- **Inside the hull is far better than outside, and behind another part is safest.** Each row is 96 battles of 10
  against 10 scouts, where the computers have a program that decides as a pilot does:

  | Small computers | Against | Won | Lost | Neither | Adrift, of 960 |
  |---|---|---|---|---|---|
  | One a little ahead of the middle | pilots | 43 | 53 | 0 | 41 |
  | One in the middle | pilots | 45 | 51 | 0 | 26 |
  | One in the power plant | pilots | 50 | 46 | 0 | 0 |
  | One outside the hull | pilots | 17 | 78 | 1 | 264 |
  | Two | pilots | 42 | 53 | 1 | 2 |
  | One twice as strong | pilots | 44 | 52 | 0 | 0 |
  | Two | one | 46 | 49 | 1 | 2, and 43 of theirs |
  | Three | one | 48 | 47 | 1 | 0, and 38 of theirs |

- **A second computer only pays if the first is easy to hit.** Of the large ones, two won 28 of 32 battles against one.
  With small ones few ships drift, and the difference in battles won is no more than chance. One that is twice as strong does as
  well as two.
- The table counts the ships that drift at the end. Those that were already destroyed are not in it.
- Ships of the wall are so large that a computer is hardly ever hit: at most one of 128 drifted, wide as those
  computers were.
- The first design flipped bits in the memory of the computer. That made programs do things that nobody would write,
  and some instructions that the emulator has no fault for, which stopped the simulator. Zeros in the tables are
  damage that a program can deal with. flock still takes any error of the emulator as a failed program.
- No program failed in 72 battles with `pilot.s`, `attack.s` or `closest.s`, although the first two divide.
- The watchdog only sees faults. It cannot tell a program that goes round in circles from a slow one, so that one keeps
  its last orders until the computer breaks.
- Runs without computers are the same as before, byte for byte, except that the cockpits of two designs list the new
  component.

### 44. Programs that steer (done)

A program can say how fast to fly, which way, and how soon. This takes the place of attacking, fleeing, dodging,
evading, escorting and the line of battle. Avoiding rocks, passing other ships, holding height and working against
gravity stay with the pilot, and still come first where they did. The [README](README.md#ship-computers) describes
the order.

An order is a velocity and not an acceleration, because that still makes sense when the program needs some steps
for the next one. It is in the directions of the ship, like the tables, and is converted to those of the world
once.

What we found:

- `ships/attack.s` chooses a target as `closest.s` does, and steers as the pilot of a small ship with Newtonian
  flight. In a battle of 6 against 6 scouts, the acceleration that it asks for is always within 0.001 m/s^2 of
  what the pilot's would be. Against a large target it flies to the middle and not to the nearest part.
- It leaves the steering to the pilot while the ship retreats or a missile chases it. It never evades after a hit,
  because the tables do not say that there was one. That is for [milestone 45](#45-a-whole-pilot-in-a-program-done).
- Whole battles go differently, but not better or worse. Computer scouts with `attack.s` fought the same ships
  with `closest.s`, in 48 battles for each row:

  | Ships | Won | Lost | Not decided |
  |---|---|---|---|
  | 3 against 3 | 25 | 21 | 2 |
  | 10 against 10 | 21 | 25 | 2 |

- Steering takes only 28 to 40 instructions. With 19 contacts, `attack.s` takes at most about 260 of the 400 in a
  step. A computer that is ten times as fast gives the same results in all of these battles.
- Runs without this order are the same as before, byte for byte: seven battles, a convoy, and one each of flock,
  tour, rock and hunt.

### 45. A whole pilot in a program (done)

`ships/pilot.s` does all that the pilot of a small ship with Newtonian flight does in a fight: it attacks, flees,
dodges missiles and evades fire. The pilot still avoids collisions, and patrols when there is no enemy. The tables
now have the weapons, with where each points and how far it can turn, and who hit the ship last, from where and
when. The [README](README.md#ship-computers) describes them.

A pilot adds up what several behaviours want, and the first ones get their thrust first. The program is simpler. It
dodges, or else it flees or attacks. Evading takes 78% of the thrust, and what is left at right angles goes to the
attack.

What we found:

- It is as good as the pilot. Ships with `pilot.s` fought the same ships with `closest.s`, which leaves the
  steering to the pilot, in 96 battles for each row:

  | Ships | Won | Lost | Not decided |
  |---|---|---|---|
  | 3 scouts against 3 | 48 | 48 | 0 |
  | 10 scouts against 10 | 48 | 46 | 2 |
  | 3 light fighters against 3 | 42 | 51 | 3 |
  | 10 light fighters against 10 | 48 | 45 | 3 |

- Light fighters should not evade fire. Their guns are fixed, so while they evade they do not aim. The same
  program without evading:

  | Ships | Won | Lost | Not decided |
  |---|---|---|---|
  | 3 scouts against 3 | 48 | 47 | 1 |
  | 10 scouts against 10 | 50 | 45 | 1 |
  | 3 light fighters against 3 | 63 | 31 | 2 |
  | 10 light fighters against 10 | 76 | 20 | 0 |

  `attack.s`, which never evades, does the same. We only tried this with Newtonian flight, and against ships of
  the same design. The pilots in Ada still evaded then: [milestone 48](#48-evading-fire-with-fixed-guns-done)
  changed them, and `pilot.s` too.
- With 19 contacts, it takes about 290 instructions to attack, and 390 to evade as well. Only when missiles come too
  does it need more than the 400 in a step, about 440. Then its orders are a step late. Scouts with a computer ten
  times as fast did no better, 10 against 10, so the program does not have to steer first and choose a target later.
- Runs without computers are the same as before, byte for byte.

### 46. Programs that point and roll the ship (done)

A program can order where to point the bow, and where the top of the ship should face. Both are vectors in the
directions of the ship, so that a program needs no arctangent. The ship still steers first when that is urgent, by
the same rule as for a pilot, unless the program says to hold the bow. New in the tables are how tough each end is,
how full each wall is, and which enemies have a lance that can hit the ship. The
[README](README.md#ship-computers) describes all of this. Each turret still aims and fires by itself.

- `ships/wall.s` does what the pilot of a ship of the wall does: it turns a side to the enemy or to a wave, shows
  the better wall, and rolls a band to waves and lances. It is not for ships in a line, or for those with a lance.
- `ships/best-side.s` does it for scouts: it rolls so that both turrets can fire, and shows the tougher end.

What we found:

- One against one, a ship with `wall.s` points and rolls within 0.00001 of what its pilot does, for 80 seconds in
  three of four battles. In the other one the enemy launched from 52 m. Missiles are launched just after the
  programs have looked, so a program sees them a step later than a pilot does.
- With more ships the two go apart once they choose another target, for the reason in
  [milestone 41](#41-ship-computers-done): the table has the gap between the hulls.
- The programs can take the place of `--best-side`. In these battles the other side has its usual pilots:

  | Ships | Who turns the ship | Won | Lost | Not decided |
  |---|---|---|---|---|
  | 10 scouts against 10 | nobody, with `--best-side=off` | 0 | 96 | 0 |
  | 10 scouts against 10 | `best-side.s`, also with it off | 39 | 57 | 0 |
  | 10 scouts against 10 | `best-side.s` | 44 | 50 | 2 |
  | 2 ships of the wall against 2 | nobody, with `--best-side=off` | 0 | 21 | 3 |
  | 2 ships of the wall against 2 | `wall.s`, also with it off | 1 | 2 | 21 |
  | 2 ships of the wall against 2 | `wall.s` | 2 | 2 | 20 |

- One ship of the wall against three light cruisers, which have lances, won 12 battles and lost none with `wall.s`,
  and won 6 and lost 2 with its pilot. The other 12 and 16 were not decided. That is too few to say that the
  program is better.
- `best-side.s` takes about 230 instructions with 19 contacts. `wall.s` takes about 290, and 480 to 550 when a wave
  is close, so in a large battle it can be a step late. It only looks at the nearest eight missiles of a wave.
- Runs without computers are the same as before, byte for byte.

### 47. Lines of battle by message (done)

Two programs for ships of the wall do what a line does in Ada, with nothing but what each ship sees and the messages
between computers. The [README](README.md#ship-computers) says how to use them.

- `ships/volley.s` attacks one target together, and times the waves of missiles so that they arrive together. The
  ship with the lowest number leads: it chooses the target, and says when the waves arrive. The others tell it when
  they can launch, and how long their missiles need. If it is destroyed or flees, the next one leads.
- `ships/line.s` keeps a line. Nobody leads. Each ship tells the others where it is, and where the middle of the
  enemies is that it sees. From that they all work out the same line, and each its own place in it.

What we found, from battles of four ships of the wall against four, for up to five minutes, half from each side:

| Team 1 | Team 2 | Battles | Won | Lost | Undecided | Ships left |
|---|---|---|---|---|---|---|
| line, with `volley.s` | line | 96 | 30 | 14 | 52 | 229 to 156 |
| line, with `--concentrate=on` | line | 96 | 38 | 11 | 47 | 226 to 117 |
| line | line | 96 | 24 | 24 | 48 | 173 to 173 |
| `line.s`, with a computer of speed 40 | no line | 352 | 58 | 44 | 250 | 795 to 623 |
| `line.s`, with speed 20 | no line | 352 | 44 | 51 | 257 | 787 to 667 |
| `--tactics=line` | no line | 160 | 37 | 21 | 102 | 360 to 270 |

- Timing waves by message works. In the first battle the ships choose the same targets as in Ada for a minute, and
  launch within a second of it. It wins about twice as many battles as it loses.
- `line.s` saves about as many ships as a line in Ada, but settles fewer battles. It does not clearly win more than
  it loses.
- What it lacks is sight. A line in Ada knows where every enemy is, and starts to form at once. A ship sees 250 m, so
  for the first half minute nobody sees any. In a copy of the simulator where all ships see 2 km, both lines have the
  same shape.
- The first version of `line.s` left the steering to the pilot until someone saw an enemy. That was too late, and it
  won 11 battles and lost 15. Now the ships guess that the enemy is ahead, and form the line on the way.
- `volley.s` takes about 300 instructions for the leader of four ships and 190 for the others, so it fits in the 400
  of a step. With eight ships against eight the leader needs about 410. `line.s` takes about 660, and 1000 with
  eight.
- So with a speed of 20, `line.s` takes two steps for each decision. The line has the same shape, but it seems to do a
  little worse in battle. At first it was worse still: it won 40 and lost 66, with 720 ships left to 724. The tables
  changed while it was busy, so that it mixed what it saw in one step with the next. Now they wait until the program
  has returned from its interrupt. Programs that finish within a step are not affected. The rest of the difference may
  be chance, or that orders come later.
- A computer runs only one program, so a ship cannot use both. In one program they would need 13 words for
  their messages, and there is room for 7. Milestones 52 and 53 changed that.

### 48. Evading fire with fixed guns (done)

A ship with fixed guns cannot aim while it evades fire. Its pilot now evades only while it flees or has no target.
Ships with turrets still evade whenever they are hit. `--evade` chooses for each team, and with `--evade=on` runs are
the same as before, byte for byte.

What we found, from 48 battles for each number, between equal teams of which one evades as before:

- With Newtonian flight, the new pilots win. With classic flight they win small fights, but in larger ones only
  Vipers clearly do:

  | Won, lost and not decided | Classic, 3 against 3 | Classic, 10 against 10 | Newtonian, 3 | Newtonian, 10 |
  |---|---|---|---|---|
  | Light fighters | 32, 13, 3 | 21, 18, 9 | 37, 11, 0 | 34, 11, 3 |
  | Vipers | 37, 11, 0 | 31, 17, 0 | 37, 11, 0 | 38, 10, 0 |
  | Cobras | 30, 17, 1 | 21, 26, 1 | 24, 21, 3 | 39, 9, 0 |

  In 120 more classic battles of 10 against 10, light fighters won 55 and lost 35, and Cobras won 62 and lost 58.
- It can turn a battle against other ships around. With Newtonian flight, 14 light fighters beat 8 scouts in 39 of
  48 battles instead of 10, and 8 Cobras beat 2 Thargoids in 38 instead of 17. In uneven battles it changes little.
- Scouts, which have turrets, do as well with evading as without: 126 against 114.
- Whether these ships evade while they flee or have no target makes no difference: 328 against 348.
- `pilot.s` does the same now, and is still as good as the pilot. In 96 battles for each, light fighters
  win 44 and lose 44 with 3 against 3, and 45 and 45 with 10 against 10. Scouts win 48 and lose 48, and 48 and 46.

Some results of earlier milestones, which were with pilots who always evaded, are different now. With Newtonian flight:

| | Before | Now |
|---|---|---|
| 20 Vipers against 5 Thargoids, won of 40 | 3 | 12 |
| The same, but they go for the motherships first | 28 | 38 |
| Traders that arrive of 6, without an escort | 0.6 | 0.1 |
| Traders that arrive of 6, with 4 scouts | 3.1 | 2.5 |
| Cobras that share targets, won of 120, without missiles | 19 | 49 |

The conclusions still hold, but light fighters are more dangerous to a convoy, and it costs less to attack the same
target together.

### 49. Faster or more reliable ship computers (done)

- **Speed costs power:** a computer needs at least 1 for each 20 of its speed. A design that says less is a mistake, and
  one that says nothing gets that. The price goes up evenly, so two slow computers cost as much as one that is twice as fast.
- **Copies cost speed:** a computer can keep up to 8 copies of its tables, which share its time. A line is gone when it
  is gone in all of them. See the [README](README.md#copies-of-the-tables).

The plan was that three copies of a program would vote and repair each other. That was for damage that flips bits, where
nobody knows which copy is right. Since [milestone 43](#43-computers-that-break-done) damage leaves zeros instead, so
one good copy is enough, and two copies already help. There is nothing to repair: the damage stays, and the copies hide it.

What we found, in battles of 10 against 10 scouts that differ only in their computers. Each has a speed of 20, one copy
and `pilot.s`, unless the table says otherwise. "Tough" ones are large and four times as strong, so that they
live on with damage:

| Computers | Against | Won | Lost | Neither |
|---|---|---|---|---|
| Tough, 2 copies | tough | 100 | 94 | 6 |
| Tough, 3 copies | tough | 113 | 86 | 1 |
| Tough, 3 copies that vote | tough | 102 | 96 | 2 |
| Speed 60 | speed 20 | 51 | 68 | 1 |
| Speed 60, with a larger power plant | speed 20 | 66 | 53 | 1 |
| `closest_ada`, speed 40 | the same, speed 20 | 52 | 68 | 0 |
| `closest_ada`, speed 40, with a larger power plant | the same, speed 20 | 67 | 52 | 1 |
| `closest_ada`, 3 copies | the same, 1 copy | 56 | 63 | 1 |

- **Speed is only worth it with power to spare.** The scout uses all that its plant gives. With a speed of 60 it has 4%
  too little, and all its parts get slower. That costs more than the faster program gains. The larger plant in
  the table has no more mass, so it shows what the speed itself is worth: a little, and maybe nothing.
- **Three copies may win a few more battles, when the program has time to spare.** Two copies, and a slow program with
  three, made no difference that is more than chance.
- A vote would let through more damage: at half health, half of the lines are gone with three copies, as with one. In battles the
  difference is no more than chance.
- **Switching from one copy to three when the first hit comes** did not do better than three from the start, in 192 battles
  of each kind. So a design has a fixed number, which is easier to understand.
- Runs of our own designs are the same as before, byte for byte.

### 50. A mission for ship computers (done)

Programs did not know what their ship was there for. Now the tables say where its team should go, whether it is safe
there, and whether the ship should keep its course. They also say which contacts to protect, and where the middle of
all of those is. The [README](README.md#ship-computers) describes them. The program of a trader can steer it now, too.

- `ships/trader.s` flies a trader to its destination, and dodges missiles that no turret can shoot down.
- `ships/escort.s` attacks the enemy that is closest to the traders and to itself, and otherwise stays with them.

What we found, from 60 convoys for each number, with 6 traders, 12 light fighters and 4 scouts:

| Traders that arrive, of 6 | They fly as a flock | They fly alone |
|---|---|---|
| Pilots | 2.6 | 3.4 |
| `trader.s` | 2.5 | 3.4 |
| `escort.s` | 2.6 | 3.4 |
| Both | 2.5 | 3.4 |

- The programs do as well as the pilots. The averages are accurate to about 0.1.
- `trader.s` takes about 25 instructions while there are no missiles. `escort.s` takes about 190 with one enemy in
  sight, but 1080 with 12 enemies and 6 traders, because it compares them all. Then it takes three steps to decide.
- Runs without computers are the same as before, byte for byte.

### 51. Orders for each weapon (done)

A program can use ECM or save it, launch pods or keep them, and give each weapon a target or let it hold its fire.
New tables say how much energy there is for ECM, and how many pods are left. See the
[README](README.md#ship-computers) and [issue 12](https://github.com/blancolioni/flock/issues/12).

Only Elite ships had ECM, and they cannot have a computer. So there is a new part, `ecm`, with its own store of
energy. No design in `ships` has it.

Is there a tactic with these orders that beats what the pilots do? Yes: `gunner.s`, if the team attacks one target.
With `--concentrate=on`, the pilots of large ships all choose the same target, but each turret still fires at the
enemy that is nearest to it. Four ships of the wall with 100 of energy for ECM, that gain 2 per second, fought four
that were the same but for the program, for 300 seconds, with `--tactics=line --concentrate=on --ecm`:

| Program | Won | Lost | Neither | Ships left | Theirs |
|---|---|---|---|---|---|
| `gunner.s` | 37 | 8 | 67 | 277 | 152 |
| Only its orders for the guns | 21 | 7 | 28 | 126 | 70 |
| Only its orders for ECM | 14 | 8 | 34 | 122 | 110 |

- Most of this comes from the guns. Without `--concentrate=on` there is no difference: 12 won and 13 lost.
- Ten scouts with ECM, against ten with pilots who decide for themselves, won 107 and lost 92 of 200. That may be
  luck.
- Pods are best launched at once, as the pilots do. Ships that kept them until the enemy was within 80 to 160 m won
  3 of 84 battles and lost 52.
- It does not help to give each gun a different target against many small ships, or to hold missiles back until
  ECM has been used.
- Runs without computers are the same as before, byte for byte.

### 52. Several computers on one ship (done)

A ship can have up to 8 computers, each with its own program. For each order the first one that gives it wins, and
they share some memory. If one breaks, the others go on. See the [README](README.md#several-computers) and
[issue 13](https://github.com/blancolioni/flock/issues/13).

Do two programs together fight better than one? Four ships of the wall fought four others with the same ECM, for 300
seconds. Those with `volley.s` or `gunner.s` used `--tactics=line`:

| Programs | Against | Won | Lost | Neither | Ships left | Theirs |
|---|---|---|---|---|---|---|
| `volley.s` and `gunner.s` | `gunner.s` | 13 | 5 | 30 | 117 | 73 |
| `volley.s` and `gunner.s` | `volley.s` | 18 | 16 | 70 | 215 | 198 |
| `line.s` and `gunner.s` | `line.s` | 13 | 8 | 83 | 292 | 276 |

- They work together without any change, but two are not clearly better than `volley.s` or `line.s` alone. With
  `--concentrate=on` instead of `volley.s`, `gunner.s` still makes a large difference: it won 16 more battles and
  lost 3. We do not know why it adds nothing to `volley.s`.
- Each computer takes about 20 microseconds in each step with `gunner.s`, and about 40 kB of memory. Eight on each of
  16 ships made a run 1.6 times as long.
- Only one program on a ship can send messages, so `line.s` and `volley.s` do not work together yet. Computers could
  have a channel each, but then a spare one would not hear what the first did.
- Runs with one computer or none are the same as before, byte for byte.

### 53. More than one message from a ship (done)

A program can choose a channel for its messages, and only gets those on the same one. On each channel a ship sends the
message of the first computer that has one, so a spare can still take over. `line.s` uses channel 1, and `volley.s`
channel 2. See the [README](README.md#messages) and [issue 14](https://github.com/blancolioni/flock/issues/14).

Now three programs can do all that a line of pilots does. Four ships of the wall with these programs fought four
others with the same ECM, for 300 seconds. The programs got no help from `--tactics` or `--concentrate`:

| Programs | Against | Won | Lost | Neither | Ships left | Theirs |
|---|---|---|---|---|---|---|
| `line.s` and `volley.s` | `--tactics=line --concentrate=on` | 17 | 10 | 73 | 221 | 194 |
| `line.s`, `volley.s` and `gunner.s` | the same | 14 | 8 | 78 | 225 | 183 |
| `line.s` and `volley.s` | `line.s` | 5 | 2 | 33 | 126 | 106 |

- They fight at least as well as the pilots. They may be a little better, but these numbers do not settle it.
- Programs that do not choose a channel use 0, and work as before. `line.s` and `volley.s` alone give the same runs as
  before, byte for byte.
