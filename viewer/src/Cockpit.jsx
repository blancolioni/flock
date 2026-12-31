import {
  COCKPIT_FOV, distanceText, frameOf, gaugeColour, layoutOf, LOOKS, project, readings,
} from './cockpit.js';
import { CockpitFrame } from './CockpitFrame.jsx';
import { drawShip, inFront } from './diagram.js';

// The display of a cockpit, drawn over the view of the scene.
export function Cockpit({ recording, boid, time, look, eyes, colours }) {
  const now = readings(recording, boid, time);
  const layout = layoutOf(recording, boid);
  return (
    <div className="cockpit">
      <CockpitFrame frame={frameOf(recording, boid)} look={look} />
      {Object.entries(layout).map(([place, names]) => {
        const shown = now.gone ? names.filter((name) => LAST_WORDS.includes(name)) : names;
        return (
          <div className={`place ${place}`} key={place}>
            {shown.map((name) => {
              const Component = COMPONENTS[name];
              return Component && (
                <Component key={name} now={now} time={time} look={look} eyes={eyes} colours={colours} />
              );
            })}
          </div>
        );
      })}
    </div>
  );
}

// What to show around a ship that the camera follows from outside.
export function FollowDisplay({ recording, boid, time }) {
  const now = readings(recording, boid, time);
  return (
    <div className="cockpit">
      <div className="place bottom_left"><COMPONENTS.report now={now} time={time} /></div>
      <div className="place top_right">
        <COMPONENTS.damage now={now} />
        <COMPONENTS.diagram now={now} />
      </div>
    </div>
  );
}

const LAST_WORDS = ['warnings', 'report']; // of a ship that is gone
const FRESH = 4; // seconds that a message stays bright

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
  computer: ({ now: { computer }, colours }) => computer && (
    <Instrument name={computer.states.length > 1 ? 'Computers' : 'Computer'}>
      <span className="computers">
        {computer.states.map((state, i) => <b className={state} key={i}>{state}</b>)}
      </span>
      {computer.ordered && (
        <small>
          Orders: attack <span style={{ color: colours[computer.ordered.team] }}>{computer.ordered.name}</span>
        </small>
      )}
    </Instrument>
  ),
  scanner: Scanner,
  speed: ({ now: { speed } }) => (
    <Instrument name="Speed"><strong>{speed.toFixed(1)} m/s</strong></Instrument>
  ),
  engine: ({ now: { engine } }) => (
    <Instrument name="Engine"><Bar kind="engine" name="Engine" value={engine.share} lost={engine.lost} /></Instrument>
  ),
  fuel: ({ now: { fuel } }) => fuel !== null && (
    <Instrument name="Fuel"><Bar kind="fuel" name="Fuel" value={fuel} /></Instrument>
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
  missiles: ({ now: { stock } }) => stock && (
    <Instrument name="Missiles">
      <Bar kind="stock" name="Missiles left" label={stock.left} value={stock.left / stock.most} />
    </Instrument>
  ),
  pods: ({ now: { pods } }) => pods && (
    <Instrument name="Pods">
      <span className="pods" role="img" aria-label={podsText(pods)}>
        {pods.map((state, i) => <i className={state} key={i} />)}
      </span>
    </Instrument>
  ),
  damage: ({ now: { damage } }) => damage.length > 0 && (
    <Instrument name="Damage">
      <dl className="parts">
        {damage.map(({ kind, conditions }) => (
          <div key={kind}>
            <dt>{kind}</dt>
            <dd
              role="img"
              aria-label={conditions.map((c) => `${Math.round(100 * c)}%`).join(', ')}
              style={{ gridTemplateColumns: `repeat(${Math.min(conditions.length, 6)}, 1fr)` }}
            >
              {conditions.map((c, i) => (
                <i className={c > 0 ? gaugeColour(c) : 'red broken-part'} key={i}>
                  <b style={{ width: `${100 * c}%` }} />
                </i>
              ))}
            </dd>
          </div>
        ))}
      </dl>
    </Instrument>
  ),
  diagram: ({ now: { diagram } }) => diagram && <Diagram {...diagram} />,
  report: ({ now: { report }, time }) => report.length > 0 && (
    <Instrument name="Damage report">
      <ol className="report" role="log">
        {report.map(({ index, text, level, time: said }) => (
          <li className={time - said > FRESH ? `${level} old` : level} key={index}>{text}</li>
        ))}
      </ol>
    </Instrument>
  ),
  warnings: ({ now: { warnings } }) => warnings.map(({ text, urgent }) => (
    <p className={urgent ? 'warning urgent' : 'warning'} key={text}>{text}</p>
  )),
};

// Where each part is, in the colour of its gauge. A broken part is an empty red box with a cross.
function Diagram({ design, conditions }) {
  const { width, height, views } = drawShip(design);
  const colour = (index) => (conditions[index] > 0 ? gaugeColour(conditions[index]) : 'red broken-part');
  const caption = 12;
  return (
    <Instrument name="Layout">
      <svg
        className="parts diagram"
        viewBox={`-2 -2 ${width + 4} ${height + caption + 4}`}
        width={width + 4}
        height={height + caption + 4}
        role="img"
        aria-label="Where the parts are, from above and from the side"
      >
        {views.map(({ name, middle, parts }) => (
          <g key={name}>
            {inFront(parts, conditions).map(({ index, kind, x, y, width: w, height: h, label }) => (
              <g className={`${kind} ${colour(index)}`} key={index}>
                <rect x={x} y={y} width={w} height={h} />
                {conditions[index] === 0 && kind !== 'hull' && kind !== 'armour' && (
                  <path d={`M${x} ${y}l${w} ${h}M${x + w} ${y}l${-w} ${h}`} />
                )}
                {label && <text x={x + w / 2} y={y + h / 2}>{label}</text>}
              </g>
            ))}
            <text className="caption" x={middle} y={height + caption - 2}>{name}</text>
          </g>
        ))}
      </svg>
    </Instrument>
  );
}

const podsText = (pods) => ['towed', 'launched', 'destroyed']
  .map((state) => `${pods.filter((pod) => pod === state).length} ${state}`).join(', ');

function Instrument({ name, children }) {
  return <div className="instrument"><h3>{name}</h3>{children}</div>;
}

// What is lost for good is a red piece at the end, and the rest of the bar gets shorter.
function Bar({ kind, name, label, value, lost = 0 }) {
  return (
    <span className={`strength ${kind}`}>
      {label}
      {lost < 1 && <meter aria-label={name} value={value} style={lost > 0 ? { flexGrow: 1 - lost, minWidth: 0 } : undefined} />}
      {lost > 0 && (
        <i className="gone" role="img" aria-label={`${Math.round(100 * lost)}% lost`} style={{ flexGrow: lost }} />
      )}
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
