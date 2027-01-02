import { memo, useEffect, useMemo, useRef, useState } from 'react';
import { Cockpit, FollowDisplay } from './Cockpit.jsx';
import { LOOKS } from './cockpit.js';
import { teamColours } from './colours.js';
import { brokenParts, frameAt, stepAt, strengthName, teamDesigns } from './recording.js';
import { FlockScene } from './scene.js';
import { shipName } from './ships.js';

const SPEEDS = [0.25, 0.5, 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000];

// `sides` can give teams, by number, a name and a colour to start with: { 1: { name, colour } }.
export default function Player({ recording, name, sides = {} }) {
  const { times, teams, boids, bounds } = recording;
  const container = useRef(null);
  const scene = useRef(null);
  const [time, setTime] = useState(times[0]);
  const [playing, setPlaying] = useState(true);
  const [speed, setSpeed] = useState(1);
  const [attached, setAttached] = useState(null);
  const [look, setLook] = useState(null); // out of the cockpit, or null to see the ship
  const [colours, setColours] = useState(() => ({
    ...teamColours(teams, recording.ships),
    ...Object.fromEntries(Object.entries(sides).map(([team, { colour }]) => [team, colour])),
  }));

  useEffect(() => {
    scene.current = new FlockScene(
      container.current, recording, setTime, () => setPlaying(false), setAttached,
    );
    return () => scene.current.dispose();
  }, [recording]);
  useEffect(() => scene.current.setTeamColours(colours), [recording, colours]);
  useEffect(() => scene.current.setPlaying(playing), [recording, playing]);
  useEffect(() => { scene.current.speed = speed; }, [recording, speed]);
  useEffect(() => scene.current.attach(attached), [recording, attached]);
  useEffect(
    () => scene.current.setLook(attached === null ? null : look), [recording, attached, look],
  );
  useEffect(() => {
    const onKey = (event) => {
      if (attached === null || event.ctrlKey || event.altKey || event.metaKey
        || event.target.matches?.('select')) return;
      if (event.key.toLowerCase() === 'c') setLook(look ? null : 'ahead');
      const chosen = Object.keys(LOOKS)[Number(event.key) - 1];
      if (chosen) setLook(chosen);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [attached, look]);

  const frame = frameAt(times, time);
  const caught = recording.caught[frame];
  const destroyed = recording.destroyed[frame];
  const arrived = recording.arrived[frame];
  const escaped = recording.escaped[frame];
  const aboard = recording.aboard[frame];
  const present = boids.filter(
    (b) => frame >= b.first && frame <= b.last && !aboard.includes(b.id),
  );
  const left = (team, launched, design) => // of all designs if there is none
    present.filter((b) => b.team === team && b.launched === launched && !isDead(b, frame)
      && (design === undefined || (b.ship ?? recording.ships.get(team)) === design)).length;
  const designs = useMemo(
    () => new Map(teams.map((team) => [team, teamDesigns(recording, team)])), [recording, teams],
  );
  const followed = attached === null ? null : boids[attached];
  const broken = followed && present.includes(followed)
    ? brokenParts(recording, followed, frame) : [];
  const goals = new Map(recording.goals[frame].map((g) => [g.team, g.reached]));
  return (
    <div className="player">
      <div className="view" ref={container}>
        {followed && look && scene.current && (
          <Cockpit
            recording={recording}
            boid={followed}
            time={time}
            look={look}
            eyes={scene.current.eyes.get(followed)[look]}
            colours={colours}
          />
        )}
        {followed && !look && <FollowDisplay recording={recording} boid={followed} time={time} />}
      </div>

      <aside className="panel">
        <h1 title={name}>{name}</h1>
        <dl>
          <dt>Boids</dt><dd>{present.length}</dd>
          <dt>Crashed</dt><dd>{recording.lost[frame]}</dd>
          {caught && <><dt>Caught</dt><dd>{caught.length}</dd></>}
          {destroyed && <><dt>Destroyed</dt><dd>{destroyed.length}</dd></>}
          {arrived && <><dt>Arrived</dt><dd>{arrived.length}</dd></>}
          {escaped && <><dt>Escaped</dt><dd>{escaped.length}</dd></>}
          <dt>Contacts</dt><dd>{recording.contacts[frame]}</dd>
          {['x', 'y', 'z'].map((axis, i) => (
            <Range key={axis} axis={axis} min={bounds.min[i]} max={bounds.max[i]} />
          ))}
        </dl>

        <h2>Teams</h2>
        {teams.map((team) => (
          <label className="team" key={team}>
            <input
              type="color"
              value={colours[team]}
              onChange={(e) => setColours({ ...colours, [team]: e.target.value })}
            />
            <span>
              {sides[team]?.name ?? `Team ${team}`}
              {designs.get(team).flown.map((ship) => (
                <small key={ship ?? 'none'}>
                  {shipName(team, ship)}
                  {destroyed && designs.get(team).flown.length > 1 && `: ${left(team, false, ship)}`}
                </small>
              ))}
            </span>
            {destroyed ? (
              <span className="reached">
                {left(team, false)} left
                {designs.get(team).launched.map((ship) => (
                  <small key={ship}>
                    + {left(team, true, ship)} {ship.replaceAll('_', ' ')}s
                  </small>
                ))}
              </span>
            ) : goals.has(team) && (
              <span className="reached">{goals.get(team)} reached</span>
            )}
          </label>
        ))}

        <h2>Camera</h2>
        <button
          className="choice"
          aria-pressed={attached === null}
          onClick={() => {
            if (attached === null) scene.current.resetView();
            setAttached(null);
          }}
        >
          Overview
        </button>
        {followed && (
          <>
            <div className="looks">
              <button aria-pressed={!look} title="C" onClick={() => setLook(null)}>Follow</button>
              <button aria-pressed={!!look} title="C" onClick={() => setLook(look ?? 'ahead')}>Cockpit</button>
            </div>
            {look && (
              <div className="looks">
                {Object.keys(LOOKS).map((name, i) => (
                  <button key={name} aria-pressed={look === name} title={`${i + 1}`} onClick={() => setLook(name)}>
                    {name[0].toUpperCase() + name.slice(1)}
                  </button>
                ))}
              </div>
            )}
          </>
        )}
        {followed?.shields && present.includes(followed) && (
          <p className="shields">
            Shields
            <Strength name="Front" value={followed.shields[frame * 2]} />
            <Strength name="Back" value={followed.shields[frame * 2 + 1]} />
          </p>
        )}
        {followed?.walls && present.includes(followed) && (
          Number.isNaN(followed.walls[frame * 2]) ? (
            <p className="broken">{followed.name} has no bands</p>
          ) : (
            <p className="shields">
              {followed.hiding?.has(frame) ? 'Behind a band' : 'Walls'}
              <Strength name="Left" value={followed.walls[frame * 2]} />
              <Strength name="Right" value={followed.walls[frame * 2 + 1]} />
            </p>
          )
        )}
        {broken.length > 0 && (
          <p className="broken">{followed.name} has lost: {broken.join(', ')}</p>
        )}
        <BoidList
          recording={recording}
          boids={boids}
          frame={frame}
          aboard={recording.aboard[frame]}
          caught={recording.caught.at(-1)}
          destroyed={recording.destroyed.at(-1)}
          arrived={recording.arrived.at(-1)}
          escaped={recording.escaped.at(-1)}
          colours={colours}
          attached={attached}
          onAttach={setAttached}
        />
      </aside>

      <footer className="controls">
        <button onClick={() => setPlaying(!playing)}>
          {playing ? 'Pause' : 'Play'}
        </button>
        <input
          type="range"
          aria-label="Time"
          min={times[0]}
          max={times[times.length - 1]}
          step="any"
          value={time}
          onChange={(e) => scene.current.setTime(Number(e.target.value))}
        />
        <output>
          {time.toFixed(1)} / {times[times.length - 1].toFixed(1)} s
          <small>step {stepAt(recording, time)}</small>
        </output>
        <select
          aria-label="Speed"
          value={speed}
          onChange={(e) => setSpeed(Number(e.target.value))}
        >
          {SPEEDS.map((s) => <option key={s} value={s}>{s}×</option>)}
        </select>
      </footer>
    </div>
  );
}

// Whether nobody flies this ship any more.
const isDead = (boid, frame) => frame >= (boid.deadFrom ?? Infinity);

function Range({ axis, min, max }) {
  return (
    <>
      <dt>{axis}</dt>
      <dd>{min.toFixed(1)} to {max.toFixed(1)} m</dd>
    </>
  );
}

function Strength({ name, value }) {
  return (
    <span className={`strength ${name.toLowerCase()}`}>
      {name}
      <meter aria-label={name} value={value} />
    </span>
  );
}

// Memoised, because the player renders again on every animation frame.
const BoidList = memo(function BoidList({ recording, boids, frame, aboard, caught, destroyed, arrived, escaped, colours, attached, onAttach }) {
  const list = useRef(null);
  useEffect(() => { // it may have been chosen in the view
    if (attached !== null) list.current.children[attached].scrollIntoView({ block: 'nearest' });
  }, [attached]);
  return (
    <div className="boids" ref={list}>
      {boids.map((boid, index) => (
        <button
          key={boid.id}
          className="choice"
          title={`Id ${boid.id} in the file`}
          aria-pressed={attached === index}
          onClick={() => onAttach(index)}
        >
          <span className="dot" style={{ background: colours[boid.team] }} />
          {boid.name}
          {frame < boid.first ? (
            <span className="lost">not launched</span>
          ) : aboard.includes(boid.id) ? (
            <span className="arrived">aboard</span>
          ) : frame <= boid.last && isDead(boid, frame) ? (
            <span className="lost">adrift</span>
          ) : frame > boid.last ? (
            <span className={arrived?.includes(boid.id) || escaped?.includes(boid.id) ? 'arrived' : 'lost'}>
              {arrived?.includes(boid.id) ? 'arrived'
                : escaped?.includes(boid.id) ? 'escaped'
                : caught?.includes(boid.id) ? 'caught'
                : destroyed?.includes(boid.id) ? 'destroyed' : 'crashed'}
            </span>
          ) : boid.energies && (
            <Strength name={strengthName(recording, boid)} value={boid.energies[frame]} />
          )}
        </button>
      ))}
    </div>
  );
});
