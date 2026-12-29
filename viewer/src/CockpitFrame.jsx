// What holds the windows of a cockpit, for each way to look. Everything is drawn on a square
// from 0 to 100 that is stretched over the view, so these are percentages of its size. The
// first shape of each is the panel that the instruments are on.
const CANOPY_SIDE = [
  'M0 100V84Q50 79 100 84V100Z', // the sill
  'M66.4 85L58 0H61L70.2 85Z',
  'M0 0H100V3Q50 7 0 3Z',
];
const FRAMES = {
  canopy: {
    ahead: [
      'M0 100V80Q18 79 27 75Q50 68 73 75Q82 79 100 80V100Z',
      'M17 80L35 0H37.5L20.5 79Z',
      'M83 80L65 0H62.5L79.5 79Z',
      'M34 0H66L65 4Q50 7 35 4Z',
    ],
    left: CANOPY_SIDE,
    right: CANOPY_SIDE, // turned around
    back: [
      'M0 100V84H34Q36 74 42 74H58Q64 74 66 84H100V100Z', // with the top of the seat
      'M22 84L38 0H40L25 84Z',
      'M78 84L62 0H60L75 84Z',
      'M38 0H62V3Q50 5 38 3Z',
    ],
  },
  bridge: {
    ahead: [
      'M0 100V82L14 77H86L100 82V100Z',
      'M0 0H100V7L86 9H14L0 7Z',
      'M22 78L25 8H26.4L23.8 78Z',
      'M78 78L75 8H73.6L76.2 78Z',
      'M0 5L3 8V81L0 83Z',
      'M100 5L97 8V81L100 83Z',
    ],
    left: [
      'M0 100V80H100V100Z',
      'M0 0H100V8H0Z',
      'M32.5 80V8H34V80Z',
      'M66 80V8H67.5V80Z',
    ],
    back: [
      'M0 100V78H100V100Z',
      'M0 0H100V12H0Z',
      'M0 10H18V80H0Z', // a small window in the wall
      'M82 10H100V80H82Z',
      'M49.3 80V10H50.7V80Z',
    ],
  },
};
FRAMES.bridge.right = FRAMES.bridge.left;

export function CockpitFrame({ frame, look }) {
  const shapes = FRAMES[frame]?.[look];
  return shapes && (
    <svg
      className={`frame ${frame}`} viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"
      style={look === 'right' ? { scale: '-1 1' } : undefined}
    >
      <defs>
        <linearGradient id="panel" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#27303b" />
          <stop offset="0.25" stopColor="#161c24" />
          <stop offset="1" stopColor="#0d1117" />
        </linearGradient>
      </defs>
      {[...shapes].reverse().map((shape) => (
        <path key={shape} d={shape} fill={shape === shapes[0] ? 'url(#panel)' : undefined} />
      ))}
    </svg>
  );
}
