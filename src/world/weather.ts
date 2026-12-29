import { clamp } from './noise';

export type WeatherMode = 'clear' | 'overcast' | 'rain' | 'storm' | 'snow' | 'fog';

export interface AtmosphereState {
  hour: number;
  sunElevationRad: number;
  sunAzimuthRad: number;
  sunDir: [number, number, number];
  dayFactor: number; // 0 = full night, 1 = high noon
  goldenFactor: number; // peak at dawn & dusk
  skyTopHex: string;
  skyHorizonHex: string;
  fogHex: string;
  fogDensity: number;
  sunColorHex: string;
  sunIntensity: number;
  hemiSkyHex: string;
  hemiGroundHex: string;
  hemiIntensity: number;
  precipitation: 'none' | 'rain' | 'snow';
  precipitationIntensity: number;
  windStrength: number;
  wetness: number;
  cloudCover: number;
}

function mixHex(a: string, b: string, t: number): string {
  const f = clamp(t, 0, 1);
  const ar = parseInt(a.slice(1, 3), 16);
  const ag = parseInt(a.slice(3, 5), 16);
  const ab = parseInt(a.slice(5, 7), 16);
  const br = parseInt(b.slice(1, 3), 16);
  const bg = parseInt(b.slice(3, 5), 16);
  const bb = parseInt(b.slice(5, 7), 16);
  const r = Math.round(ar + (br - ar) * f);
  const g = Math.round(ag + (bg - ag) * f);
  const bl = Math.round(ab + (bb - ab) * f);
  return `#${r.toString(16).padStart(2, '0')}${g.toString(16).padStart(2, '0')}${bl.toString(16).padStart(2, '0')}`;
}

export function computeAtmosphere(hourInput: number, weather: WeatherMode): AtmosphereState {
  const hour = ((hourInput % 24) + 24) % 24;
  // Sunrise ~6:00, Noon ~12:30, Sunset ~19:00
  const phase = ((hour - 6) / 24) * Math.PI * 2;
  const sunElev = Math.sin(phase) * (Math.PI * 0.42);
  const sunAzim = 0.85 + Math.cos(phase) * 0.95;

  const sx = Math.cos(sunElev) * Math.sin(sunAzim);
  const sy = Math.sin(sunElev);
  const sz = Math.cos(sunElev) * Math.cos(sunAzim);

  const dayFactor = clamp((sy + 0.08) / 0.55, 0, 1);
  const goldenFactor = clamp(1 - Math.abs(sy - 0.14) / 0.24, 0, 1) * (sy > -0.18 ? 1 : 0);

  let skyTop = mixHex('#0e1726', '#2e6fa8', dayFactor);
  skyTop = mixHex(skyTop, '#565d7f', goldenFactor * 0.42);

  let skyHorizon = mixHex('#182436', '#c2daec', dayFactor);
  skyHorizon = mixHex(skyHorizon, '#e69f6b', goldenFactor * 0.68);

  let sunColor = mixHex('#9bb7db', '#fff3dc', dayFactor);
  sunColor = mixHex(sunColor, '#ffad63', goldenFactor * 0.78);

  let sunIntensity = 0.4 + dayFactor * 2.55;
  let hemiSky = mixHex('#2b3b54', '#a4cbed', dayFactor);
  let hemiGround = mixHex('#1a1f24', '#506146', dayFactor);
  let hemiIntensity = 0.48 + dayFactor * 0.85;
  let fogDensity = 0.00145;
  let precipitation: 'none' | 'rain' | 'snow' = 'none';
  let precipitationIntensity = 0;
  let windStrength = 0.35;
  let wetness = 0;
  let cloudCover = 0.2;

  if (weather === 'overcast') {
    skyTop = mixHex(skyTop, '#63717d', 0.55 * dayFactor + 0.2);
    skyHorizon = mixHex(skyHorizon, '#92a0ab', 0.6 * dayFactor + 0.2);
    sunIntensity *= 0.48;
    hemiIntensity *= 1.05;
    fogDensity = 0.0036;
    cloudCover = 0.82;
    windStrength = 0.55;
  } else if (weather === 'rain') {
    skyTop = mixHex(skyTop, '#3f4f5c', 0.68 * dayFactor + 0.25);
    skyHorizon = mixHex(skyHorizon, '#6d7e8c', 0.65 * dayFactor + 0.25);
    sunIntensity *= 0.34;
    hemiIntensity *= 0.92;
    fogDensity = 0.0048;
    precipitation = 'rain';
    precipitationIntensity = 0.72;
    windStrength = 0.75;
    wetness = 0.85;
    cloudCover = 0.94;
  } else if (weather === 'storm') {
    skyTop = mixHex(skyTop, '#242f3a', 0.8);
    skyHorizon = mixHex(skyHorizon, '#475563', 0.78);
    sunIntensity *= 0.22;
    hemiIntensity *= 0.78;
    fogDensity = 0.006;
    precipitation = 'rain';
    precipitationIntensity = 1.0;
    windStrength = 1.35;
    wetness = 1.0;
    cloudCover = 1.0;
  } else if (weather === 'snow') {
    skyTop = mixHex(skyTop, '#7d8fa0', 0.62 * dayFactor + 0.2);
    skyHorizon = mixHex(skyHorizon, '#ccd6de', 0.68 * dayFactor + 0.22);
    sunIntensity *= 0.45;
    hemiIntensity *= 1.1;
    fogDensity = 0.0056;
    precipitation = 'snow';
    precipitationIntensity = 0.85;
    windStrength = 0.82;
    wetness = 0.35;
    cloudCover = 0.9;
  } else if (weather === 'fog') {
    skyTop = mixHex(skyTop, '#8d9ca8', 0.58 * dayFactor + 0.2);
    skyHorizon = mixHex(skyHorizon, '#bdc8d1', 0.72 * dayFactor + 0.22);
    sunIntensity *= 0.42;
    fogDensity = 0.0082;
    windStrength = 0.22;
    wetness = 0.25;
    cloudCover = 0.75;
  }

  return {
    hour,
    sunElevationRad: sunElev,
    sunAzimuthRad: sunAzim,
    sunDir: [sx, sy, sz],
    dayFactor,
    goldenFactor,
    skyTopHex: skyTop,
    skyHorizonHex: skyHorizon,
    fogHex: skyHorizon,
    fogDensity,
    sunColorHex: sunColor,
    sunIntensity,
    hemiSkyHex: hemiSky,
    hemiGroundHex: hemiGround,
    hemiIntensity,
    precipitation,
    precipitationIntensity,
    windStrength,
    wetness,
    cloudCover,
  };
}

export function formatGameClock(hourInput: number): string {
  const hour = ((hourInput % 24) + 24) % 24;
  const hh = Math.floor(hour);
  const mm = Math.floor((hour - hh) * 60);
  return `${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}`;
}
