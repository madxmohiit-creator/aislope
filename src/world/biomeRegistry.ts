export type BiomeId =
  | 'riverbed'
  | 'lake_shore'
  | 'meadow_valley'
  | 'temperate_forest'
  | 'subalpine_conifer'
  | 'alpine_cliff'
  | 'snow_peak'
  | 'cave_mouth';

export type FloraCategory = 'tree' | 'shrub' | 'grass' | 'wildflower' | 'fern';
export type StoneCategory = 'pebble' | 'cobble' | 'river_stone' | 'boulder' | 'slab' | 'basalt' | 'monolith';
export type DetailCategory =
  | 'fallen_log'
  | 'stump'
  | 'mushroom'
  | 'reed'
  | 'pinecone'
  | 'driftwood'
  | 'twig_cluster'
  | 'lichen'
  | 'scree_pile'
  | 'moss_patch'
  | 'puddle_edge'
  | 'trail_marker';

export interface FloraSpecies {
  id: string;
  name: string;
  category: FloraCategory;
  biomes: BiomeId[];
  heightMinM: number;
  heightMaxM: number;
  crownSpreadM: number;
  colorHex: string;
  maxSlopeDeg: number;
  moistureMin: number;
  densityWeight: number;
  archetype: 'conifer' | 'broadleaf' | 'birch' | 'deadwood' | 'tuft' | 'bush';
}

export interface StoneArchetype {
  id: string;
  name: string;
  category: StoneCategory;
  biomes: BiomeId[];
  scaleMinM: number;
  scaleMaxM: number;
  roughness: number;
  colorHex: string;
  mossAffinity: number;
  maxSlopeDeg: number;
  archetype: 'rounded' | 'angular' | 'column' | 'flat_slab';
}

export interface MicroDetailSpec {
  id: string;
  name: string;
  category: DetailCategory;
  biomes: BiomeId[];
  scaleM: number;
  clusterRadiusM: number;
  colorHex: string;
}

const TREE_GENERA: Array<{
  genus: string;
  family: string;
  biomes: BiomeId[];
  hMin: number;
  hMax: number;
  spread: number;
  colors: string[];
  slope: number;
  moisture: number;
  archetype: 'conifer' | 'broadleaf' | 'birch' | 'deadwood';
}> = [
  { genus: 'Douglas Fir', family: 'Pseudotsuga', biomes: ['temperate_forest', 'subalpine_conifer'], hMin: 22, hMax: 42, spread: 8.5, colors: ['#26412f', '#2b4a34', '#213829', '#315239'], slope: 36, moisture: 0.35, archetype: 'conifer' },
  { genus: 'Sitka Spruce', family: 'Picea', biomes: ['subalpine_conifer', 'temperate_forest'], hMin: 20, hMax: 38, spread: 7.5, colors: ['#243f35', '#2a4a3d', '#1f362d', '#315244'], slope: 38, moisture: 0.45, archetype: 'conifer' },
  { genus: 'Alpine Larch', family: 'Larix', biomes: ['subalpine_conifer', 'alpine_cliff'], hMin: 11, hMax: 21, spread: 5.5, colors: ['#5b6f38', '#6b7e3e', '#827c36', '#4a5f31'], slope: 42, moisture: 0.25, archetype: 'conifer' },
  { genus: 'Red Cedar', family: 'Thuja', biomes: ['temperate_forest', 'lake_shore'], hMin: 18, hMax: 34, spread: 8.0, colors: ['#2c4a32', '#26422c', '#335436', '#3d5832'], slope: 32, moisture: 0.5, archetype: 'conifer' },
  { genus: 'Mountain Pine', family: 'Pinus', biomes: ['subalpine_conifer', 'alpine_cliff'], hMin: 9, hMax: 18, spread: 6.2, colors: ['#2d4633', '#365038', '#253b2b', '#415a3f'], slope: 46, moisture: 0.2, archetype: 'conifer' },
  { genus: 'Valley Oak', family: 'Quercus', biomes: ['meadow_valley', 'temperate_forest'], hMin: 14, hMax: 26, spread: 13.0, colors: ['#4a6b32', '#577838', '#3f5f2b', '#698039'], slope: 24, moisture: 0.3, archetype: 'broadleaf' },
  { genus: 'Silver Birch', family: 'Betula', biomes: ['meadow_valley', 'lake_shore', 'temperate_forest'], hMin: 10, hMax: 19, spread: 6.5, colors: ['#62833c', '#749141', '#8ba046', '#567537'], slope: 26, moisture: 0.4, archetype: 'birch' },
  { genus: 'River Alder', family: 'Alnus', biomes: ['riverbed', 'lake_shore'], hMin: 8, hMax: 16, spread: 6.0, colors: ['#446936', '#4f753d', '#3b5c2f', '#5a8042'], slope: 20, moisture: 0.6, archetype: 'broadleaf' },
  { genus: 'Quaking Aspen', family: 'Populus', biomes: ['meadow_valley', 'subalpine_conifer'], hMin: 11, hMax: 22, spread: 6.8, colors: ['#7b933f', '#8d9e44', '#a89f43', '#67823a'], slope: 28, moisture: 0.35, archetype: 'birch' },
  { genus: 'Snag Deadwood', family: 'Pinus-Relict', biomes: ['subalpine_conifer', 'alpine_cliff', 'cave_mouth'], hMin: 7, hMax: 16, spread: 3.4, colors: ['#5b5248', '#4e463d', '#695e52', '#443d36'], slope: 44, moisture: 0.1, archetype: 'deadwood' },
];

const TREE_MODIFIERS = ['Ancient', 'Highland', 'Wind-Bent', 'Moss-Laden'];

const GRASS_BASES: Array<{ name: string; color: string; hMin: number; hMax: number; biomes: BiomeId[]; category: FloraCategory; archetype: 'tuft' | 'bush' }> = [
  { name: 'Alpine Fescue', color: '#5c7c3d', hMin: 0.25, hMax: 0.55, biomes: ['meadow_valley', 'subalpine_conifer'], category: 'grass', archetype: 'tuft' },
  { name: 'Meadow Timothy', color: '#6b8a42', hMin: 0.35, hMax: 0.85, biomes: ['meadow_valley'], category: 'grass', archetype: 'tuft' },
  { name: 'Tufted Hairgrass', color: '#527337', hMin: 0.3, hMax: 0.7, biomes: ['meadow_valley', 'lake_shore'], category: 'grass', archetype: 'tuft' },
  { name: 'Canyon Rye', color: '#838b47', hMin: 0.4, hMax: 0.9, biomes: ['meadow_valley', 'alpine_cliff'], category: 'grass', archetype: 'tuft' },
  { name: 'River Sedge', color: '#456b38', hMin: 0.45, hMax: 1.05, biomes: ['riverbed', 'lake_shore'], category: 'grass', archetype: 'tuft' },
  { name: 'Frost Bentgrass', color: '#6a7d56', hMin: 0.15, hMax: 0.38, biomes: ['subalpine_conifer', 'alpine_cliff'], category: 'grass', archetype: 'tuft' },
  { name: 'Sword Fern', color: '#39612f', hMin: 0.45, hMax: 1.15, biomes: ['temperate_forest', 'cave_mouth'], category: 'fern', archetype: 'bush' },
  { name: 'Bracken Frond', color: '#486c31', hMin: 0.55, hMax: 1.25, biomes: ['temperate_forest', 'meadow_valley'], category: 'fern', archetype: 'bush' },
  { name: 'Huckleberry Shrub', color: '#3f5f30', hMin: 0.65, hMax: 1.4, biomes: ['temperate_forest', 'subalpine_conifer'], category: 'shrub', archetype: 'bush' },
  { name: 'Mountain Juniper', color: '#345238', hMin: 0.45, hMax: 1.2, biomes: ['subalpine_conifer', 'alpine_cliff'], category: 'shrub', archetype: 'bush' },
  { name: 'Silver Sagebrush', color: '#6c7b67', hMin: 0.55, hMax: 1.35, biomes: ['meadow_valley', 'alpine_cliff'], category: 'shrub', archetype: 'bush' },
  { name: 'Wild Lupine', color: '#6f6ca8', hMin: 0.3, hMax: 0.65, biomes: ['meadow_valley', 'lake_shore'], category: 'wildflower', archetype: 'tuft' },
  { name: 'Golden Arnica', color: '#c49d3b', hMin: 0.2, hMax: 0.5, biomes: ['meadow_valley', 'subalpine_conifer'], category: 'wildflower', archetype: 'tuft' },
  { name: 'Snow Buttercup', color: '#d0b84b', hMin: 0.15, hMax: 0.35, biomes: ['subalpine_conifer', 'snow_peak'], category: 'wildflower', archetype: 'tuft' },
  { name: 'Stream Reed', color: '#586d3e', hMin: 0.9, hMax: 1.85, biomes: ['riverbed', 'lake_shore'], category: 'grass', archetype: 'tuft' },
  { name: 'Red Osier Twig', color: '#6c4936', hMin: 0.8, hMax: 1.65, biomes: ['riverbed', 'lake_shore'], category: 'shrub', archetype: 'bush' },
  { name: 'Subalpine Heather', color: '#596342', hMin: 0.22, hMax: 0.5, biomes: ['subalpine_conifer', 'alpine_cliff'], category: 'shrub', archetype: 'bush' },
  { name: 'Indian Paintbrush', color: '#b45a40', hMin: 0.28, hMax: 0.6, biomes: ['meadow_valley', 'subalpine_conifer'], category: 'wildflower', archetype: 'tuft' },
  { name: 'Creek Moss Turf', color: '#466a35', hMin: 0.08, hMax: 0.24, biomes: ['riverbed', 'cave_mouth'], category: 'grass', archetype: 'tuft' },
  { name: 'Golden Oatgrass', color: '#9c924b', hMin: 0.45, hMax: 0.95, biomes: ['meadow_valley'], category: 'grass', archetype: 'tuft' },
];

const FLORA_VARIANTS = ['Dwarf', 'Mature', 'Dry-Tipped', 'Sun-Bleached'];

const STONE_FAMILIES: Array<{
  base: string;
  cat: StoneCategory;
  biomes: BiomeId[];
  sMin: number;
  sMax: number;
  rough: number;
  colors: string[];
  moss: number;
  slope: number;
  archetype: 'rounded' | 'angular' | 'column' | 'flat_slab';
}> = [
  { base: 'Granite Boulder', cat: 'boulder', biomes: ['subalpine_conifer', 'alpine_cliff', 'meadow_valley'], sMin: 1.8, sMax: 8.5, rough: 0.88, colors: ['#6f7478', '#7d8286', '#5e6367', '#898b88'], moss: 0.45, slope: 45, archetype: 'angular' },
  { base: 'River Cobble', cat: 'river_stone', biomes: ['riverbed', 'lake_shore'], sMin: 0.12, sMax: 0.65, rough: 0.42, colors: ['#5c6165', '#6b6862', '#4f5459', '#77716a'], moss: 0.35, slope: 28, archetype: 'rounded' },
  { base: 'Basalt Column', cat: 'basalt', biomes: ['alpine_cliff', 'cave_mouth', 'subalpine_conifer'], sMin: 1.5, sMax: 7.2, rough: 0.78, colors: ['#3e4347', '#484d52', '#34393e', '#52575c'], moss: 0.25, slope: 70, archetype: 'column' },
  { base: 'Glacial Erratic', cat: 'monolith', biomes: ['meadow_valley', 'subalpine_conifer'], sMin: 3.5, sMax: 12.0, rough: 0.84, colors: ['#787c7e', '#696e71', '#858886', '#5e6366'], moss: 0.5, slope: 32, archetype: 'angular' },
  { base: 'Shale Slab', cat: 'slab', biomes: ['riverbed', 'cave_mouth', 'alpine_cliff'], sMin: 0.9, sMax: 4.5, rough: 0.82, colors: ['#57595a', '#64625d', '#4c4f51', '#706c64'], moss: 0.4, slope: 40, archetype: 'flat_slab' },
  { base: 'Quartz Pebble', cat: 'pebble', biomes: ['riverbed', 'lake_shore', 'meadow_valley'], sMin: 0.05, sMax: 0.22, rough: 0.48, colors: ['#9ea09b', '#8e8d87', '#aea99f', '#7d7f7d'], moss: 0.1, slope: 30, archetype: 'rounded' },
  { base: 'Alpine Scree Block', cat: 'cobble', biomes: ['alpine_cliff', 'snow_peak'], sMin: 0.35, sMax: 1.9, rough: 0.92, colors: ['#666c73', '#757b82', '#595e64', '#868c93'], moss: 0.08, slope: 58, archetype: 'angular' },
];

const STONE_FINISHES = ['Weathered', 'Fractured', 'Iron-Stained', 'Lichen-Capped'];

const DETAIL_TEMPLATES: Array<{ base: string; cat: DetailCategory; biomes: BiomeId[]; scale: number; radius: number; colors: string[] }> = [
  { base: 'Fallen Timber Log', cat: 'fallen_log', biomes: ['temperate_forest', 'subalpine_conifer'], scale: 4.2, radius: 1.5, colors: ['#4a3b2e', '#594737', '#3f3429'] },
  { base: 'Hollow Cedar Stump', cat: 'stump', biomes: ['temperate_forest', 'meadow_valley'], scale: 1.15, radius: 0.9, colors: ['#4f4033', '#5c4b3c', '#45382c'] },
  { base: 'Bracket Fungus Cluster', cat: 'mushroom', biomes: ['temperate_forest', 'cave_mouth'], scale: 0.28, radius: 0.4, colors: ['#b08a62', '#8f5a3f', '#c7a47b'] },
  { base: 'Lakeside Cattail', cat: 'reed', biomes: ['lake_shore', 'riverbed'], scale: 1.45, radius: 0.8, colors: ['#4d5f34', '#5c432e', '#65723c'] },
  { base: 'Conifer Cone Scatter', cat: 'pinecone', biomes: ['temperate_forest', 'subalpine_conifer'], scale: 0.14, radius: 0.6, colors: ['#5b3f2b', '#4e3523', '#6b4d35'] },
  { base: 'Bleached Driftwood', cat: 'driftwood', biomes: ['riverbed', 'lake_shore'], scale: 2.8, radius: 1.1, colors: ['#8a8275', '#7b7367', '#989082'] },
  { base: 'Dead Twig Bundle', cat: 'twig_cluster', biomes: ['temperate_forest', 'meadow_valley'], scale: 0.75, radius: 0.8, colors: ['#544638', '#473c30', '#615242'] },
  { base: 'Map Lichen Patch', cat: 'lichen', biomes: ['alpine_cliff', 'subalpine_conifer'], scale: 0.6, radius: 0.5, colors: ['#8a944a', '#7c8958', '#9ea157'] },
  { base: 'Talus Scree Fan', cat: 'scree_pile', biomes: ['alpine_cliff', 'snow_peak'], scale: 2.1, radius: 2.2, colors: ['#686d72', '#787c80', '#5a5f64'] },
  { base: 'Velvet Moss Mat', cat: 'moss_patch', biomes: ['temperate_forest', 'riverbed', 'cave_mouth'], scale: 1.25, radius: 1.1, colors: ['#3e612d', '#496e35', '#345327'] },
  { base: 'Rain Puddle Basin', cat: 'puddle_edge', biomes: ['meadow_valley', 'temperate_forest', 'riverbed'], scale: 1.9, radius: 1.6, colors: ['#3f5561', '#485d68', '#384c57'] },
  { base: 'Stacked Trail Cairn', cat: 'trail_marker', biomes: ['alpine_cliff', 'meadow_valley', 'subalpine_conifer'], scale: 0.95, radius: 0.6, colors: ['#7d7c77', '#6c6d6a', '#8c8a83'] },
];

const DETAIL_VARIANTS = ['Fresh', 'Aged', 'Damp'];

export function buildFloraRegistry(): FloraSpecies[] {
  const result: FloraSpecies[] = [];
  let idx = 1;

  // 40 distinct tree variants across 10 genera x 4 modifiers
  for (const g of TREE_GENERA) {
    for (let m = 0; m < TREE_MODIFIERS.length; m++) {
      const mod = TREE_MODIFIERS[m];
      const scaleMod = 0.85 + m * 0.1;
      result.push({
        id: `flora_${String(idx++).padStart(3, '0')}`,
        name: `${mod} ${g.genus}`,
        category: 'tree',
        biomes: g.biomes,
        heightMinM: Number((g.hMin * scaleMod).toFixed(1)),
        heightMaxM: Number((g.hMax * scaleMod).toFixed(1)),
        crownSpreadM: Number((g.spread * (0.9 + m * 0.06)).toFixed(1)),
        colorHex: g.colors[m % g.colors.length],
        maxSlopeDeg: g.slope,
        moistureMin: g.moisture,
        densityWeight: Number((0.6 + (m % 3) * 0.2).toFixed(2)),
        archetype: g.archetype,
      });
    }
  }

  // 80 distinct grass, shrub, fern, and wildflower variants (20 bases x 4 modifiers)
  for (const b of GRASS_BASES) {
    for (let v = 0; v < FLORA_VARIANTS.length; v++) {
      const variant = FLORA_VARIANTS[v];
      const factor = 0.78 + v * 0.14;
      result.push({
        id: `flora_${String(idx++).padStart(3, '0')}`,
        name: `${variant} ${b.name}`,
        category: b.category,
        biomes: b.biomes,
        heightMinM: Number((b.hMin * factor).toFixed(2)),
        heightMaxM: Number((b.hMax * factor).toFixed(2)),
        crownSpreadM: Number((b.hMax * 0.85 * factor).toFixed(2)),
        colorHex: b.color,
        maxSlopeDeg: b.category === 'shrub' ? 40 : 34,
        moistureMin: b.biomes.includes('riverbed') ? 0.5 : 0.15,
        densityWeight: Number((0.5 + ((v + idx) % 5) * 0.15).toFixed(2)),
        archetype: b.archetype,
      });
    }
  }

  return result;
}

export function buildStoneRegistry(): StoneArchetype[] {
  const result: StoneArchetype[] = [];
  let idx = 1;

  // 7 stone families x 4 finishes x 4 strata tiers = 112 distinct stone types
  const tiers = [
    { label: 'Fine', mul: 0.55 },
    { label: 'Standard', mul: 1.0 },
    { label: 'Heavy', mul: 1.45 },
    { label: 'Colossal', mul: 2.0 },
  ];

  for (const f of STONE_FAMILIES) {
    for (let fin = 0; fin < STONE_FINISHES.length; fin++) {
      for (let t = 0; t < tiers.length; t++) {
        const tier = tiers[t];
        result.push({
          id: `stone_${String(idx++).padStart(3, '0')}`,
          name: `${tier.label} ${STONE_FINISHES[fin]} ${f.base}`,
          category: f.cat,
          biomes: f.biomes,
          scaleMinM: Number((f.sMin * tier.mul).toFixed(2)),
          scaleMaxM: Number((f.sMax * tier.mul).toFixed(2)),
          roughness: Number(Math.min(0.98, Math.max(0.25, f.rough + (fin - 1.5) * 0.06)).toFixed(2)),
          colorHex: f.colors[fin % f.colors.length],
          mossAffinity: Number(Math.min(1, f.moss + (fin === 3 ? 0.25 : 0)).toFixed(2)),
          maxSlopeDeg: f.slope,
          archetype: f.archetype,
        });
      }
    }
  }

  return result;
}

export function buildMicroDetailRegistry(): MicroDetailSpec[] {
  const result: MicroDetailSpec[] = [];
  let idx = 1;

  // 12 templates x 3 states x 3 size grades = 108 distinct environmental micro-details
  const grades = [
    { label: 'Minor', mul: 0.7 },
    { label: 'Mid', mul: 1.0 },
    { label: 'Clustered', mul: 1.4 },
  ];

  for (const tpl of DETAIL_TEMPLATES) {
    for (let v = 0; v < DETAIL_VARIANTS.length; v++) {
      for (let g = 0; g < grades.length; g++) {
        result.push({
          id: `detail_${String(idx++).padStart(3, '0')}`,
          name: `${grades[g].label} ${DETAIL_VARIANTS[v]} ${tpl.base}`,
          category: tpl.cat,
          biomes: tpl.biomes,
          scaleM: Number((tpl.scale * grades[g].mul).toFixed(2)),
          clusterRadiusM: Number((tpl.radius * grades[g].mul).toFixed(2)),
          colorHex: tpl.colors[v % tpl.colors.length],
        });
      }
    }
  }

  return result;
}

export const FLORA_REGISTRY = buildFloraRegistry(); // 120 species
export const STONE_REGISTRY = buildStoneRegistry(); // 112 stone types
export const MICRO_DETAIL_REGISTRY = buildMicroDetailRegistry(); // 108 micro-details

export const BIOME_LABELS: Record<BiomeId, string> = {
  riverbed: 'Eroded Riverbed',
  lake_shore: 'Alpine Lake Shore',
  meadow_valley: 'Valley Meadow',
  temperate_forest: 'Dense Conifer Forest',
  subalpine_conifer: 'Subalpine Timberline',
  alpine_cliff: 'Granite Crags',
  snow_peak: 'Glacial Snow Peak',
  cave_mouth: 'Cliff Cavern Mouth',
};
