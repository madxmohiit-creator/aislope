import React, { useEffect, useRef, useState } from 'react';
import { Maximize2, Minimize2 } from 'lucide-react';
import { InstancedMapData, LANDMARKS, LandmarkId } from '../engine/worldScene';
import {
  CAVE_CENTER_X,
  CAVE_CENTER_Z,
  LAKE_RADIUS,
  WATERFALL_X,
  WATERFALL_Z,
  WATER_LEVEL,
  WORLD_HALF_SIZE,
  distanceToLake,
  distanceToRiver,
  riverHalfWidth,
  sampleHeight,
  sampleNormal,
} from '../world/terrain';

interface WorldMinimapProps {
  playerX: number;
  playerZ: number;
  yaw: number;
  mapData: InstancedMapData | null;
  onTeleport: (id: LandmarkId) => void;
}

const BAKE_RES = 180;
const WORLD_SPAN = WORLD_HALF_SIZE * 2; // 560 m

function worldToBakePx(wx: number, wz: number): [number, number] {
  const u = (wx + WORLD_HALF_SIZE) / WORLD_SPAN;
  const v = (wz + WORLD_HALF_SIZE) / WORLD_SPAN;
  return [u * BAKE_RES, v * BAKE_RES];
}

/**
 * Generates an offscreen shaded-relief topographic canvas ONCE using the exact
 * procedural terrain heightfield + instanced tree/boulder coordinates from Three.js.
 */
function bakeProceduralBaseMap(mapData: InstancedMapData | null): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = BAKE_RES;
  canvas.height = BAKE_RES;
  const ctx = canvas.getContext('2d')!;
  const img = ctx.createImageData(BAKE_RES, BAKE_RES);

  // Light direction from NW for classic cartographic hillshading
  const lx = -0.58;
  const ly = 0.68;
  const lz = -0.45;

  for (let py = 0; py < BAKE_RES; py++) {
    const wz = (py / (BAKE_RES - 1)) * WORLD_SPAN - WORLD_HALF_SIZE;
    for (let px = 0; px < BAKE_RES; px++) {
      const wx = (px / (BAKE_RES - 1)) * WORLD_SPAN - WORLD_HALF_SIZE;
      const h = sampleHeight(wx, wz);
      const { nx, ny, nz, slopeDeg } = sampleNormal(wx, wz, 2.5);
      const shade = Math.max(0.45, Math.min(1.25, 0.72 + (nx * lx + ny * ly + nz * lz) * 0.62));

      const isLake = h <= WATER_LEVEL + 0.05 && distanceToLake(wx, wz) < LAKE_RADIUS * 1.25;
      const isRiver = h <= WATER_LEVEL + 0.45 && distanceToRiver(wx, wz) < riverHalfWidth(wz) * 1.15 && wz > WATERFALL_Z;

      let r = 82;
      let g = 112;
      let b = 62;

      if (isLake || isRiver) {
        const depth = Math.max(0, Math.min(1, (WATER_LEVEL - h) / 4.2));
        r = 34 - depth * 12;
        g = 104 - depth * 24;
        b = 128 - depth * 20;
      } else if (h >= 70) {
        r = 216;
        g = 226;
        b = 236;
      } else if (slopeDeg > 36 || h >= 54) {
        r = 102;
        g = 109;
        b = 115;
      } else if (h >= 34) {
        r = 56;
        g = 86;
        b = 54;
      } else if (h >= 21) {
        r = 68;
        g = 102;
        b = 58;
      } else {
        r = 92;
        g = 120;
        b = 68;
      }

      // Subtle topographic contour lines every 12m above water
      if (!isLake && !isRiver && Math.abs((h % 12) - 6) < 0.48) {
        r *= 0.86;
        g *= 0.86;
        b *= 0.86;
      }

      const idx = (py * BAKE_RES + px) * 4;
      img.data[idx] = Math.min(255, Math.max(0, Math.round(r * shade)));
      img.data[idx + 1] = Math.min(255, Math.max(0, Math.round(g * shade)));
      img.data[idx + 2] = Math.min(255, Math.max(0, Math.round(b * shade)));
      img.data[idx + 3] = 255;
    }
  }
  ctx.putImageData(img, 0, 0);

  // Stamp real procedural instanced rocks & boulders
  if (mapData) {
    ctx.fillStyle = 'rgba(208, 214, 220, 0.72)';
    for (const rock of mapData.rocks) {
      const [rx, ry] = worldToBakePx(rock.x, rock.z);
      const rad = Math.max(0.75, rock.scale * 0.34);
      ctx.beginPath();
      ctx.arc(rx, ry, rad, 0, Math.PI * 2);
      ctx.fill();
    }

    // Stamp real procedural instanced trees (colored by species archetype)
    for (const tree of mapData.trees) {
      const [tx, ty] = worldToBakePx(tree.x, tree.z);
      const rad = Math.max(1.0, tree.scale * 0.95);
      if (tree.kind === 'conifer') {
        ctx.fillStyle = 'rgba(28, 62, 42, 0.88)';
      } else if (tree.kind === 'broadleaf') {
        ctx.fillStyle = 'rgba(72, 112, 48, 0.88)';
      } else {
        ctx.fillStyle = 'rgba(138, 158, 68, 0.86)';
      }
      ctx.beginPath();
      ctx.arc(tx, ty, rad, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  // Highlight waterfall cascade foam crest
  const [wfx, wfy] = worldToBakePx(WATERFALL_X, WATERFALL_Z + 2);
  ctx.fillStyle = 'rgba(225, 245, 255, 0.95)';
  ctx.beginPath();
  ctx.ellipse(wfx, wfy, 3.4, 1.8, 0, 0, Math.PI * 2);
  ctx.fill();

  // Highlight cliff cavern arch mouth
  const [cx, cy] = worldToBakePx(CAVE_CENTER_X, CAVE_CENTER_Z);
  ctx.fillStyle = '#e2a04f';
  ctx.beginPath();
  ctx.arc(cx, cy, 2.2, 0, Math.PI * 2);
  ctx.fill();

  return canvas;
}

export const WorldMinimap: React.FC<WorldMinimapProps> = ({
  playerX,
  playerZ,
  yaw,
  mapData,
  onTeleport,
}) => {
  const displayCanvasRef = useRef<HTMLCanvasElement | null>(null);
  const bakedBaseRef = useRef<HTMLCanvasElement | null>(null);
  const [zoomedOut, setZoomedOut] = useState(false);

  // Bake procedural terrain + exact instanced tree/rock layer once when mapData arrives
  useEffect(() => {
    bakedBaseRef.current = bakeProceduralBaseMap(mapData);
  }, [mapData]);

  // Redraw crisp overlay canvas whenever player moves, rotates, or zooms
  useEffect(() => {
    const canvas = displayCanvasRef.current;
    const base = bakedBaseRef.current;
    if (!canvas || !base) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const size = canvas.width;
    const half = size / 2;
    const viewSpanM = zoomedOut ? WORLD_SPAN : 190; // 190m local tactical vs 560m full valley

    ctx.clearRect(0, 0, size, size);
    ctx.save();
    ctx.beginPath();
    ctx.arc(half, half, half - 1, 0, Math.PI * 2);
    ctx.clip();

    // Base fill
    ctx.fillStyle = '#18242e';
    ctx.fillRect(0, 0, size, size);

    // Draw scaled portion of procedurally baked terrain + instances
    if (zoomedOut) {
      ctx.drawImage(base, 0, 0, size, size);
    } else {
      const pxPerMeter = size / viewSpanM;
      const [bpx, bpy] = worldToBakePx(playerX, playerZ);
      const srcSpan = (viewSpanM / WORLD_SPAN) * BAKE_RES;
      const sx = bpx - srcSpan / 2;
      const sy = bpy - srcSpan / 2;
      ctx.drawImage(base, sx, sy, srcSpan, srcSpan, 0, 0, size, size);
      void pxPerMeter;
    }

    // Subtle distance ring lines
    ctx.strokeStyle = 'rgba(226, 236, 244, 0.14)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(half, half, half * 0.5, 0, Math.PI * 2);
    ctx.stroke();

    const toScreen = (wx: number, wz: number): [number, number] => {
      if (zoomedOut) {
        return [
          ((wx + WORLD_HALF_SIZE) / WORLD_SPAN) * size,
          ((wz + WORLD_HALF_SIZE) / WORLD_SPAN) * size,
        ];
      }
      return [
        half + ((wx - playerX) / viewSpanM) * size,
        half + ((wz - playerZ) / viewSpanM) * size,
      ];
    };

    // Draw landmark markers
    const pins: Array<{ id: LandmarkId; glyph: string; color: string }> = [
      { id: 'waterfall', glyph: 'W', color: '#7cc8eb' },
      { id: 'cave', glyph: 'C', color: '#e2a04f' },
      { id: 'ridge', glyph: 'T', color: '#a8d1a0' },
    ];
    for (const pin of pins) {
      const lm = LANDMARKS[pin.id];
      const [mx, my] = toScreen(lm.x, lm.z);
      if (Math.hypot(mx - half, my - half) > half - 9) continue;
      ctx.fillStyle = 'rgba(14, 21, 27, 0.88)';
      ctx.beginPath();
      ctx.arc(mx, my, 6.5, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = pin.color;
      ctx.lineWidth = 1.4;
      ctx.stroke();
      ctx.fillStyle = pin.color;
      ctx.font = 'bold 7.5px JetBrains Mono, monospace';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(pin.glyph, mx, my + 0.5);
    }

    // Player position & live FOV directional cone
    const [px, py] = toScreen(playerX, playerZ);
    // Forward vector in world XZ is (sin(yaw), cos(yaw)); map screen +X=East, +Y=South
    const headingAngle = Math.atan2(Math.sin(yaw), -Math.cos(yaw));

    ctx.save();
    ctx.translate(px, py);
    ctx.rotate(headingAngle);

    // Translucent sightline cone
    ctx.fillStyle = 'rgba(226, 160, 79, 0.22)';
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.arc(0, 0, zoomedOut ? 18 : 26, -Math.PI / 2 - 0.45, -Math.PI / 2 + 0.45);
    ctx.closePath();
    ctx.fill();

    // Crisp amber player arrow
    ctx.fillStyle = '#e2a04f';
    ctx.strokeStyle = '#0e151b';
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(0, -7);
    ctx.lineTo(5, 5);
    ctx.lineTo(0, 2.5);
    ctx.lineTo(-5, 5);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
    ctx.restore();

    ctx.restore();
  }, [playerX, playerZ, yaw, zoomedOut, mapData]);

  const handleCanvasClick = (e: React.MouseEvent<HTMLCanvasElement>) => {
    const canvas = displayCanvasRef.current;
    if (!canvas) return;
    const rect = canvas.getBoundingClientRect();
    const cx = e.clientX - rect.left;
    const cy = e.clientY - rect.top;
    const size = rect.width;
    const half = size / 2;
    const viewSpanM = zoomedOut ? WORLD_SPAN : 190;

    // Convert click to world coordinates and check proximity to any landmark pin
    const wx = zoomedOut
      ? (cx / size) * WORLD_SPAN - WORLD_HALF_SIZE
      : playerX + ((cx - half) / size) * viewSpanM;
    const wz = zoomedOut
      ? (cy / size) * WORLD_SPAN - WORLD_HALF_SIZE
      : playerZ + ((cy - half) / size) * viewSpanM;

    for (const id of Object.keys(LANDMARKS) as LandmarkId[]) {
      const lm = LANDMARKS[id];
      if (Math.hypot(wx - lm.x, wz - lm.z) < (zoomedOut ? 34 : 18)) {
        onTeleport(id);
        return;
      }
    }
    setZoomedOut((z) => !z);
  };

  return (
    <div
      data-testid="world-minimap"
      className="fixed top-4 right-4 z-20 flex flex-col items-end pointer-events-auto"
    >
      <div
        className="relative w-28 h-28 md:w-36 md:h-36 rounded-full border-2 border-[rgba(226,236,244,0.28)] shadow-xl overflow-hidden"
        style={{ background: 'rgba(14, 21, 27, 0.90)' }}
      >
        <canvas
          ref={displayCanvasRef}
          width={144}
          height={144}
          onClick={handleCanvasClick}
          aria-label={zoomedOut ? 'Full valley minimap (click to zoom in)' : 'Local minimap (click to zoom out)'}
          className="w-full h-full cursor-pointer block"
        />
        {/* Fixed North indicator on top rim */}
        <span className="pointer-events-none absolute top-1 left-1/2 -translate-x-1/2 text-[9px] font-mono-num font-bold text-[#f2f5f7] px-1 rounded bg-[rgba(14,21,27,0.72)]">
          N
        </span>
      </div>

      {/* Compact zoom toggle button right below minimap */}
      <button
        type="button"
        onClick={() => setZoomedOut((z) => !z)}
        aria-label={zoomedOut ? 'Zoom in minimap' : 'Zoom out minimap'}
        className="mt-1.5 inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[10px] font-medium text-[#c7d4de] hover:text-white border border-[rgba(226,236,244,0.18)] cursor-pointer transition-colors"
        style={{ background: 'rgba(14, 21, 27, 0.86)' }}
      >
        {zoomedOut ? <Minimize2 className="w-2.5 h-2.5" /> : <Maximize2 className="w-2.5 h-2.5" />}
        {zoomedOut ? '560 m' : '190 m'}
      </button>
    </div>
  );
};
