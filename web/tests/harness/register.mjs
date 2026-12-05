// Point node at the .tsx hooks once, before any component is imported.
import { register } from 'node:module';

register('./tsx-hooks.mjs', import.meta.url);
