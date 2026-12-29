import { BiomeId } from './biomeRegistry';
import { clamp, fbm2D, ridgedFbm2D, smoothstep } from './noise';

export const WORLD_HALF_SIZE = 280; // 560m playable preview valley framed by towering distant peaks
export const WATER_LEVEL = 12.0;
export const LAKE_CENTER_X = -18;
export const LAKE_CENTER_Z = -18;
export const LAKE_RADIUS = 38;

// Waterfall cliff & cave coordinates (aligned to carved river notch above alpine lake)
export const WATERFALL_Z = -62;
export const WATERFALL_X = riverCenterX(WATERFALL_Z);
export const WATERFALL_TOP_Y = 44;
export const WATERFALL_BOTTOM_Y = WATER_LEVEL;

export const CAVE_CENTER_X = -62;
export const CAVE_CENTER_Z = -84;
export const CAVE_FLOOR_Y = 17.5;
export const CAVE_RADIUS = 7.5;

// Player real-world human height scale (1.8 m tall)
export const PLAYER_HEIGHT_M = 1.8;

// Godot full-map reference scale (comparable to GTA San Andreas: 6km x 6km = 36 km²)
export const GODOT_MAP_SIZE_KM = 6.0;
export const GODOT_PEAK_ELEVATION_M = 1420;

export function riverCenterX(z: number): number {
  return (
    Math.sin(z * 0.017) * 26 +
    Math.cos(z * 0.039 + 0.8) * 11 +
    (z < -18 ? (z + 18) * -0.45 : (z + 18) * 0.18)
  );
}

export function riverHalfWidth(z: number): number {
  const downstream = smoothstep(-140, 140, z);
  return 5.5 + downstream * 6.5;
}

export function distanceToRiver(x: number, z: number): number {
  return Math.abs(x - riverCenterX(z));
}

export function distanceToLake(x: number, z: number): number {
  const dx = (x - LAKE_CENTER_X) / 1.15;
  const dz = (z - LAKE_CENTER_Z) / 0.92;
  return Math.hypot(dx, dz);
}

export function distanceToCaveMouth(x: number, z: number): number {
  return Math.hypot(x - CAVE_CENTER_X, z - CAVE_CENTER_Z);
}

/**
 * Computes RDR-scale sculpted mountain terrain with hydraulic river valley erosion,
 * alpine lake basin, dramatic northern peak massif, waterfall terrace, and cave apron.
 * Pure deterministic function shared by Three.js geometry, vegetation placement, and player physics.
 */
export function sampleHeight(x: number, z: number): number {
  // 1. Broad rolling valley base + forested foothills
  const broad = fbm2D(x * 0.0042, z * 0.0042, 4, 2.02, 0.48, 101);
  const medium = fbm2D(x * 0.012, z * 0.012, 4, 2.08, 0.5, 223);
  const fine = fbm2D(x * 0.036, z * 0.036, 3, 2.1, 0.45, 577);

  // 2. Massive RDR-style mountain ring soaring behind the valley (north/west/east)
  const northFactor = smoothstep(30, -230, z);
  const ringDist = Math.hypot(x * 0.95, (z - 12) * 1.0);
  const ringWall = smoothstep(105, 285, ringDist);

  const ridged = ridgedFbm2D(x * 0.0072, z * 0.0072, 5, 2.12, 0.52, 811);
  const crag = ridgedFbm2D(x * 0.019, z * 0.019, 3, 2.1, 0.48, 947);

  let h = 16.5 + broad * 14 + medium * 5.2 + fine * 1.25;

  // Dramatic northern snow-capped massif (reaches ~118 m+ in preview — 65x player height!)
  const massif = Math.pow(northFactor, 1.45) * (28 + ridged * 82 + crag * 18);
  const outerPeaks = Math.pow(ringWall, 1.3) * (22 + ridged * 58 + crag * 12);
  h += massif + outerPeaks;

  // Iconic twin high peaks flanking the waterfall horizon vista
  const peakA = Math.exp(-((x - 74) * (x - 74) + (z + 188) * (z + 188)) / 5600) * 84;
  const peakB = Math.exp(-((x + 92) * (x + 92) + (z + 198) * (z + 198)) / 6200) * 92;
  h += peakA + peakB;

  // Secondary western ridge behind the cave mouth
  const caveCliff = Math.exp(-((x - CAVE_CENTER_X) * (x - CAVE_CENTER_X) + (z - (CAVE_CENTER_Z - 26)) * (z - (CAVE_CENTER_Z - 26))) / 1550) * 44;
  h += caveCliff;

  // Waterfall cliff terrace: elevated headwater plateau feeding the vertical drop
  const dxWf = x - WATERFALL_X;
  const dzWf = z - WATERFALL_Z;
  const aboveCliff = smoothstep(-WATERFALL_Z - 6, -WATERFALL_Z + 18, -z);
  const nearWaterfallBand = Math.exp(-(dxWf * dxWf) / 2800);
  if (z < WATERFALL_Z + 14) {
    const ledgeTarget = WATERFALL_TOP_Y + 4 + medium * 4 + fine * 1.2;
    h = Math.max(h, ledgeTarget * nearWaterfallBand * aboveCliff + h * (1 - nearWaterfallBand * aboveCliff));
  }

  // Hydraulic erosion channel carving along the river spline
  const rDist = distanceToRiver(x, z);
  const rWidth = riverHalfWidth(z);
  const canyonInfluence = smoothstep(rWidth * 3.8, rWidth * 0.4, rDist);
  const channelCore = smoothstep(rWidth * 1.15, 0, rDist);
  const erosionRipples = fbm2D(x * 0.08, z * 0.08, 2, 2.0, 0.5, 1301) * 0.4;

  // Keep elevated bed behind waterfall, carve gorge below it
  const riverBedTarget = z < WATERFALL_Z ? WATERFALL_TOP_Y - 1.2 : WATER_LEVEL - 3.0 + erosionRipples;
  const riverStrength = z < WATERFALL_Z ? 0.55 : 1.0;
  h = h * (1 - canyonInfluence * 0.58 * riverStrength) + (riverBedTarget + 7.2) * (canyonInfluence * 0.58 * riverStrength);
  h = h * (1 - channelCore * 0.85 * riverStrength) + riverBedTarget * (channelCore * 0.85 * riverStrength);

  // Alpine lake basin depression
  const lDist = distanceToLake(x, z);
  const lakeCarve = smoothstep(LAKE_RADIUS * 1.55, LAKE_RADIUS * 0.45, lDist);
  const lakeBed = WATER_LEVEL - 4.4 + fine * 0.4;
  h = h * (1 - lakeCarve) + lakeBed * lakeCarve;

  // Gently terrace the spawn overlook trail so player starts on a crisp open vista above the lake
  const spawnDist = Math.hypot(x - 10, z - 44);
  const spawnFlatten = smoothstep(18, 4, spawnDist);
  h = h * (1 - spawnFlatten) + 18.2 * spawnFlatten;

  // Flatten cave entrance apron so player can walk comfortably up to the cave arch
  const caveApron = smoothstep(18, 7, Math.hypot(x - CAVE_CENTER_X, z - (CAVE_CENTER_Z + 9)));
  h = h * (1 - caveApron * 0.85) + CAVE_FLOOR_Y * (caveApron * 0.85);

  return Math.max(WATER_LEVEL - 5.2, h);
}

export function sampleNormal(x: number, z: number, step = 1.2): { nx: number; ny: number; nz: number; slopeDeg: number } {
  const hL = sampleHeight(x - step, z);
  const hR = sampleHeight(x + step, z);
  const hD = sampleHeight(x, z - step);
  const hU = sampleHeight(x, z + step);

  let nx = hL - hR;
  let ny = 2 * step;
  let nz = hD - hU;
  const len = Math.hypot(nx, ny, nz) || 1;
  nx /= len;
  ny /= len;
  nz /= len;

  const slopeDeg = (Math.acos(clamp(ny, -1, 1)) * 180) / Math.PI;
  return { nx, ny, nz, slopeDeg };
}

export function classifyBiome(x: number, z: number, height?: number, slopeDeg?: number): BiomeId {
  const h = height ?? sampleHeight(x, z);
  const s = slopeDeg ?? sampleNormal(x, z).slopeDeg;
  const rDist = distanceToRiver(x, z);
  const lDist = distanceToLake(x, z);
  const cDist = distanceToCaveMouth(x, z);

  if (cDist < 12) return 'cave_mouth';
  if (h < WATER_LEVEL + 0.9 && lDist < LAKE_RADIUS * 1.15) return 'lake_shore';
  if (rDist < riverHalfWidth(z) * 1.45 && h < WATER_LEVEL + 4.0) return 'riverbed';
  if (h >= 90 || (h >= 70 && s < 64)) return 'snow_peak';
  if (h >= 54 || s >= 38) return 'alpine_cliff';
  if (h >= 34) return 'subalpine_conifer';
  if (h >= 21.5) return 'temperate_forest';
  return 'meadow_valley';
}

export function getElevationScaleLabel(worldY: number): number {
  // Maps preview meters (~12..155) to RDR-scale real alpine elevation (~1,240m..3,480m ASL)
  return Math.round(1240 + Math.max(0, worldY - WATER_LEVEL) * 15.8);
}

export function getCompassHeading(yawRad: number): string {
  // Forward in world space is (sin(yaw), cos(yaw)); -Z (yaw = PI) is North (0°)
  const deg = (((Math.PI - yawRad) * 180) / Math.PI + 360) % 360;
  const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  return dirs[Math.round(deg / 45) % 8];
}
