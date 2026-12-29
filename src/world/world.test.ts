import test from 'node:test';
import assert from 'node:assert/strict';
import {
  FLORA_REGISTRY,
  MICRO_DETAIL_REGISTRY,
  STONE_REGISTRY,
} from './biomeRegistry';
import {
  CAVE_CENTER_X,
  CAVE_CENTER_Z,
  LAKE_CENTER_X,
  LAKE_CENTER_Z,
  PLAYER_HEIGHT_M,
  WATER_LEVEL,
  classifyBiome,
  distanceToRiver,
  riverCenterX,
  sampleHeight,
  sampleNormal,
} from './terrain';
import { computeAtmosphere, formatGameClock } from './weather';

test('procedural registries meet 100+ flora, stone, and minor detail requirements', () => {
  assert.ok(FLORA_REGISTRY.length >= 100, `Expected >=100 flora species, got ${FLORA_REGISTRY.length}`);
  assert.ok(STONE_REGISTRY.length >= 100, `Expected >=100 stone types, got ${STONE_REGISTRY.length}`);
  assert.ok(MICRO_DETAIL_REGISTRY.length >= 100, `Expected >=100 minor details, got ${MICRO_DETAIL_REGISTRY.length}`);

  const treeIds = new Set(FLORA_REGISTRY.filter((f) => f.category === 'tree').map((f) => f.id));
  assert.ok(treeIds.size >= 30, 'Should include diverse tree species');
});

test('terrain mountains are massive relative to 1.8m human player', () => {
  const valleyY = sampleHeight(10, 44);
  const peakA = sampleHeight(74, -188);
  const peakB = sampleHeight(-92, -198);
  const maxRelief = Math.max(peakA, peakB) - valleyY;

  assert.ok(valleyY > WATER_LEVEL, 'Spawn valley must sit above water level');
  assert.ok(maxRelief > PLAYER_HEIGHT_M * 45, `Mountains should dwarf player (${maxRelief.toFixed(1)}m relief)`);
});

test('river erosion carves below surrounding valley banks and lake basin stays submerged', () => {
  const z = 25;
  const rx = riverCenterX(z);
  const bedY = sampleHeight(rx, z);
  const bankY = sampleHeight(rx + 28, z);

  assert.ok(bedY < bankY, `Riverbed (${bedY}) should erode lower than banks (${bankY})`);
  assert.ok(distanceToRiver(rx, z) < 0.001);

  const lakeCenterY = sampleHeight(LAKE_CENTER_X, LAKE_CENTER_Z);
  assert.ok(lakeCenterY < WATER_LEVEL, `Lake bed (${lakeCenterY}) must be below water level (${WATER_LEVEL})`);
});

test('biome classifier distinguishes snow peaks, cave mouth, and valley meadow', () => {
  assert.equal(classifyBiome(CAVE_CENTER_X, CAVE_CENTER_Z), 'cave_mouth');
  assert.equal(classifyBiome(74, -188), 'snow_peak');
  assert.equal(classifyBiome(10, 44), 'meadow_valley');
  const norm = sampleNormal(10, 44);
  assert.ok(norm.ny > 0.8, 'Spawn meadow should be gentle walkable terrain');
});

test('day-night atmosphere transitions realistically across dawn, noon, night, and storm', () => {
  const night = computeAtmosphere(1.0, 'clear');
  const noon = computeAtmosphere(12.5, 'clear');
  const storm = computeAtmosphere(12.5, 'storm');
  const snow = computeAtmosphere(14.0, 'snow');

  assert.ok(noon.dayFactor > night.dayFactor);
  assert.ok(noon.sunIntensity > night.sunIntensity);
  assert.ok(storm.fogDensity > noon.fogDensity);
  assert.equal(storm.precipitation, 'rain');
  assert.equal(snow.precipitation, 'snow');
  assert.equal(formatGameClock(6.5), '06:30');
});
