// MapLibre draws the map in a web worker, a separate file the bundler does not
// copy. Put the installed version's worker in public/ so the map can load it
// from /maplibre-gl-worker.mjs (see components/events/event-map.tsx).
// Runs before `dev` and `build`.
import { copyFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";

const require = createRequire(import.meta.url);
const dist = dirname(require.resolve("maplibre-gl/package.json"));
copyFileSync(join(dist, "dist", "maplibre-gl-worker.mjs"), new URL("../public/maplibre-gl-worker.mjs", import.meta.url));
