// What to call ships. Does not depend on React or three.js.

// The file calls a design light_fighter, and people call it Light fighter.
export const designName = (id) => (id[0].toUpperCase() + id.slice(1)).replaceAll('_', ' ');

const className = (id) => {
  if (id === undefined || id === 'none') return 'Boid'; // it does not fly a ship
  return id === 'fer_de_lance' ? 'Fer-de-Lance' : designName(id);
};

// A name for each of these classes, in order: Viper 1, Viper 2, Trader 1. Teams with the
// same class share its numbers, so that no two ships have the same name.
export function nameShips(classes) {
  const counts = new Map();
  return classes.map((id) => {
    const name = className(id);
    counts.set(name, (counts.get(name) ?? 0) + 1);
    return `${name} ${counts.get(name)}`;
  });
}
