import {
  COCKPIT_FOV, distanceText, frameOf, layoutOf, LOOKS, project, readings,
} from './cockpit.js';
import { CockpitFrame } from './CockpitFrame.jsx';

// The display of a cockpit, drawn over the view of the scene.
export function Cockpit({ recording, boid, time, look, eyes, colours }) {
  const now = readings(recording, boid, time);
  const layout = layoutOf(recording, boid);
  return (
    <div className="cockpit">
      <CockpitFrame frame={frameOf(recording, boid)} look={look} />
      {Object.entries(layout).map(([place, names]) => {
        const shown = now.gone ? names.filter((name) => name === 'warnings') : names;
        return (
          <div className={`place ${place}`} key={place}>
            {shown.map((name) => {
              const Component = COMPONENTS[name];
              return Component && (
                <Component key={name} now={now} look={look} eyes={eyes} colours={colours} />
              );
            })}
          </div>
        );
      })}
    </div>
  );
}

const COMPONENTS = {
  crosshair: ({ look }) => look === 'ahead' && (
    <svg className="crosshair" viewBox="-20 -20 40 40" aria-hidden="true">
      <path d="M-18 0H-6M18 0H6M0 -18V-6M0 18V6" />
    </svg>
  ),
  markers: Markers,
  target: ({ now: { target }, colours }) => target && (
    <Instrument name="Target">
      <strong style={{ color: colours[target.boid.team] }}>{target.boid.name}</strong>
      <span>
        {distanceText(target.distance)}
        {Math.abs(target.closing) >= 0.5 && (
          <small> {target.closing > 0 ? 'closing' : 'opening'} {Math.abs(target.closing).toFixed(0)} m/s</small>
        )}
      </span>
      {target.strength !== undefined && <Bar kind="hull" name="Its strength" value={target.strength} />}
    </Instrument>
  ),
  scanner: Scanner,
  speed: ({ now: { speed } }) => (
    <Instrument name="Speed"><strong>{speed.toFixed(1)} m/s</strong></Instrument>
  ),
  engine: ({ now: { engine } }) => (
    <Instrument name="Engine"><Bar kind="engine" name="Engine" value={engine.share} /></Instrument>
  ),
  hull: ({ now: { hull } }) => hull && (
    <Instrument name={hull.name}><Bar kind={hull.name.toLowerCase()} name={hull.name} value={hull.value} /></Instrument>
  ),
  shields: ({ now: { shields } }) => shields && (
    <Instrument name="Shields">
      <Bar kind="front" name="Front shield" label="F" value={shields[0]} />
      <Bar kind="back" name="Back shield" label="B" value={shields[1]} />
    </Instrument>
  ),
  walls: ({ now: { walls } }) => walls && (
    <Instrument name="Walls">
      <Bar kind="left" name="Left wall" label="L" value={walls[0]} />
      <Bar kind="right" name="Right wall" label="R" value={walls[1]} />
    </Instrument>
  ),
  damage: ({ now: { damage } }) => damage.length > 0 && (
    <Instrument name="Lost">
      {countEach(damage).map(([part, count]) => (
        <span className="bad" key={part}>{part}{count > 1 && ` × ${count}`}</span>
      ))}
    </Instrument>
  ),
  warnings: ({ now: { warnings } }) => warnings.map(({ text, urgent }) => (
    <p className={urgent ? 'warning urgent' : 'warning'} key={text}>{text}</p>
  )),
};

const countEach = (names) => {
  const counts = new Map();
  for (const name of names) counts.set(name, (counts.get(name) ?? 0) + 1);
  return [...counts];
};

function Instrument({ name, children }) {
  return <div className="instrument"><h3>{name}</h3>{children}</div>;
}

function Bar({ kind, name, label, value }) {
  return (
    <span className={`strength ${kind}`}>
      {label}<meter aria-label={name} value={value} />
    </span>
  );
}

// Brackets around the target, or an arrow towards it, and a diamond around each missile.
function Markers({ now: { target, missiles }, look, eyes, colours }) {
  const aspect = 3; // further out than this is never in view
  const inView = ({ x, y, ahead }) => ahead && Math.abs(x) < aspect && Math.abs(y) < 0.97;
  const at = ({ x, y }) => ({ left: `calc(50% + ${50 * x}cqh)`, top: `calc(50% - ${50 * y}cqh)` });
  const spot = target?.place && project(target.place, eyes, look);
  const colour = target && colours[target.boid.team];
  const away = spot && Math.hypot(spot.x, spot.y);
  return (
    <>
      {spot && inView(spot) && (
        <div className="marker target-marker" style={{ ...at(spot), color: colour }}>
          <span>{distanceText(target.distance)}</span>
        </div>
      )}
      {spot && !inView(spot) && away > 0 && (
        <div
          className="marker arrow"
          style={{
            ...at({ x: (0.7 * spot.x) / away, y: (0.7 * spot.y) / away }),
            color: colour,
            rotate: `${Math.atan2(spot.x, spot.y)}rad`,
          }}
        />
      )}
      {missiles.map(({ id, place }) => {
        const missile = place && project(place, eyes, look);
        return missile && inView(missile)
          && <div className="marker missile-marker" key={id} style={at(missile)} />;
      })}
    </>
  );
}

// The ships around this one on a disc, seen from behind and above. Each has a line from the disc
// to where it is. The sector in front is what the pilot sees now.
function Scanner({ now: { contacts, missiles, range }, look, colours }) {
  const FLAT = 0.42;
  const at = ([ahead, above, beside]) => {
    const x = (100 * beside) / range;
    const base = (-100 * FLAT * ahead) / range;
    return { x, base, y: base - (100 * FLAT * above) / range };
  };
  const { towards, right } = LOOKS[look];
  const edge = (side) => {
    const angle = (side * COCKPIT_FOV * Math.PI) / 360;
    const [ahead, , beside] = towards.map(
      (value, i) => value * Math.cos(angle) + right[i] * Math.sin(angle),
    );
    return `${100 * beside} ${-100 * FLAT * ahead}`;
  };
  return (
    <figure className="scanner">
      <svg viewBox="-104 -72 208 144" role="img" aria-label={`Scanner, ${distanceText(range)}`}>
        <ellipse className="disc" rx="100" ry={100 * FLAT} />
        <ellipse rx="50" ry={50 * FLAT} />
        <path d={`M${edge(-1)}L0 0L${edge(1)}`} />
        {contacts.map(({ boid, place, isTarget }) => {
          if (!place) return null;
          const { x, base, y } = at(place);
          return (
            <g key={boid.id} style={{ stroke: colours[boid.team], fill: colours[boid.team] }}>
              <line x1={x} y1={base} x2={x} y2={y} />
              <circle cx={x} cy={y} r={isTarget ? 3.6 : 2.4} className={isTarget ? 'chosen' : undefined} />
            </g>
          );
        })}
        {missiles.map(({ id, place, distance }) => {
          if (!place || distance > range) return null;
          const { x, y } = at(place);
          return <rect className="missile" key={id} x={x - 1.3} y={y - 1.3} width="2.6" height="2.6" />;
        })}
      </svg>
      <figcaption>{distanceText(range)}</figcaption>
    </figure>
  );
}
