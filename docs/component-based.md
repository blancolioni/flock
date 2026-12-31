create a separate alire ada project for component-based ships that fight using the flock crate
- A component has a mass, a volume, and other properties based on its type.  Depending on the component type, the mass could be either chosen or preset.  Generally the other properties of the component will vary based on the mass (bigger = more).
- a ship is based around hull components.  A hull has a chosen mass, which defines the available volume.
- 