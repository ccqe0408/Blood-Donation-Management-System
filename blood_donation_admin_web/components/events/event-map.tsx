"use client";
import { useEffect, useRef } from "react";
import { AttributionControl, GeolocateControl, MapLibreMap, Marker, NavigationControl, setWorkerUrl } from "maplibre-gl";
import type { StyleSpecification } from "maplibre-gl";
import "maplibre-gl/dist/maplibre-gl.css";
import { cn } from "@/lib/utils/cn";

// The map draws in a web worker the bundler does not copy; `predev` and
// `prebuild` put it in public/ (scripts/copy-maplibre-worker.mjs).
setWorkerUrl("/maplibre-gl-worker.mjs");

// OpenFreeMap's "Liberty" style: free vector tiles from OpenStreetMap data, no
// key or account. It looks much like Google Maps (soft colours, clear labels).
const MAP_STYLE = "https://tiles.openfreemap.org/styles/liberty";

// If OpenFreeMap cannot be reached, fall back to the plain OpenStreetMap tiles
// so staff can still place the pin.
const FALLBACK_STYLE: StyleSpecification = {
  version: 8,
  sources: {
    osm: {
      type: "raster",
      tiles: ["https://tile.openstreetmap.org/{z}/{x}/{y}.png"],
      tileSize: 256,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
    },
  },
  layers: [{ id: "osm", type: "raster", source: "osm" }],
};

type Point = { lat: number; lng: number };

interface EventMapProps {
  center: Point;
  marker: Point | null;
  /** Omit for a map that only shows the pin (event detail page). */
  onPick?: (point: Point) => void;
  /** Overrides the default 320 px height and frame. */
  className?: string;
}

/** A red map pin like Google Maps', with its tip on the picked point. */
function pinElement(): HTMLElement {
  const el = document.createElement("div");
  el.innerHTML =
    '<svg width="30" height="42" viewBox="0 0 30 42" aria-hidden="true">' +
    '<path d="M15 0C6.7 0 0 6.6 0 14.8 0 25.9 15 42 15 42s15-16.1 15-27.2C30 6.6 23.3 0 15 0z" fill="#dc2626" stroke="#991b1b" stroke-width="1"/>' +
    '<circle cx="15" cy="15" r="5.5" fill="#fff"/></svg>';
  el.style.filter = "drop-shadow(0 2px 2px rgba(0,0,0,.35))";
  return el;
}

export function EventMap({ center, marker, onPick, className }: EventMapProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const mapRef = useRef<MapLibreMap | null>(null);
  const pinRef = useRef<Marker | null>(null);
  const onPickRef = useRef(onPick);
  useEffect(() => {
    onPickRef.current = onPick;
  }, [onPick]);
  // Read once when the map opens: whether a point was already picked.
  const startedWithMarker = useRef(marker !== null);
  const pickable = useRef(onPick !== undefined);

  useEffect(() => {
    if (!containerRef.current) return;
    const start = marker ?? center;
    const map = new MapLibreMap({
      container: containerRef.current,
      style: MAP_STYLE,
      center: [start.lng, start.lat],
      zoom: marker ? 15 : 12,
      attributionControl: false,
    });
    mapRef.current = map;

    map.addControl(new AttributionControl({ compact: true }), "bottom-left");
    map.addControl(new NavigationControl({ showCompass: false }), "bottom-right");
    if (pickable.current) {
      map.addControl(
        new GeolocateControl({ positionOptions: { enableHighAccuracy: false }, showAccuracyCircle: false }),
        "bottom-right",
      );
    }

    let fellBack = false;
    map.on("error", () => {
      if (!fellBack && !map.isStyleLoaded()) {
        fellBack = true;
        map.setStyle(FALLBACK_STYLE);
      }
    });

    // Flat buildings, as on Google Maps: the 3D blocks hide the street the pin is on.
    // The compact attribution opens expanded on wide maps and covers the pin's surroundings; start it folded to its (i) button.
    map.once("load", () => {
      containerRef.current?.querySelector(".maplibregl-ctrl-attrib")?.classList.remove("maplibregl-compact-show");
    });

    map.on("style.load", () => {
      if (map.getLayer("building-3d")) map.removeLayer("building-3d");
    });

    if (pickable.current) {
      map.on("click", (e) => onPickRef.current?.({ lat: e.lngLat.lat, lng: e.lngLat.lng }));
      map.getCanvas().style.cursor = "crosshair";
    }

    // Move to where this computer is when the map opens without a point picked,
    // so staff start near their own blood bank. The browser locates the device
    // (by Wi-Fi or IP on a desktop) and asks the user first; if it is refused
    // or fails, the map stays on [center].
    let active = true;
    if (pickable.current && !startedWithMarker.current && typeof navigator !== "undefined" && navigator.geolocation) {
      navigator.geolocation.getCurrentPosition(
        (pos) => {
          if (active && !pinRef.current) map.jumpTo({ center: [pos.coords.longitude, pos.coords.latitude] });
        },
        () => {},
        { enableHighAccuracy: false, timeout: 10000, maximumAge: 10 * 60 * 1000 },
      );
    }

    return () => {
      active = false;
      pinRef.current = null;
      map.remove();
      mapRef.current = null;
    };
    // The map is built once; later changes to the pin are handled below.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    if (!marker) {
      pinRef.current?.remove();
      pinRef.current = null;
      return;
    }
    const at: [number, number] = [marker.lng, marker.lat];
    if (pinRef.current) pinRef.current.setLngLat(at);
    else pinRef.current = new Marker({ element: pinElement(), anchor: "bottom" }).setLngLat(at).addTo(map);
    map.easeTo({ center: at, zoom: Math.max(map.getZoom(), 15) });
  }, [marker]);

  return (
    <div className={cn("h-[320px] rounded-xl overflow-hidden border border-border", className)}>
      <div ref={containerRef} style={{ height: "100%", width: "100%" }} />
    </div>
  );
}
