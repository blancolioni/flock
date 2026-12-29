const PALETTE = [
  '#4cc9f0', '#f9844a', '#90be6d', '#f15bb5',
  '#f9c74f', '#9b7bff', '#ff5d5d', '#2ec4b6',
];
const SHIPS = ['cobra', 'fer_de_lance', 'viper', 'thargoid']; // as in the palette

// The colour of each team to start with. A ship has the same colour in every
// file that names it. A team whose colour is taken gets the next free one.
export function teamColours(teams, ships) {
  const taken = new Set();
  return Object.fromEntries(teams.map((team) => {
    const ship = SHIPS.indexOf(ships.get(team));
    const first = ship < 0 ? team - 1 : ship;
    let i = 0;
    while (i < PALETTE.length && taken.has((first + i) % PALETTE.length)) i++;
    const colour = (first + i) % PALETTE.length;
    taken.add(colour);
    return [team, PALETTE[colour]];
  }));
}
