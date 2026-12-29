import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { BiomeId } from '../world/biomeRegistry';
import { clamp, createSeededRng, fbm2D, smoothstep } from '../world/noise';
import {
  CAVE_CENTER_X,
  CAVE_CENTER_Z,
  CAVE_FLOOR_Y,
  LAKE_CENTER_X,
  LAKE_CENTER_Z,
  LAKE_RADIUS,
  WATERFALL_BOTTOM_Y,
  WATERFALL_TOP_Y,
  WATERFALL_X,
  WATERFALL_Z,
  WATER_LEVEL,
  WORLD_HALF_SIZE,
  classifyBiome,
  distanceToLake,
  distanceToRiver,
  riverCenterX,
  riverHalfWidth,
  sampleHeight,
  sampleNormal,
} from '../world/terrain';
import { WeatherMode, computeAtmosphere } from '../world/weather';
import { createPlayerRig } from './playerRig';
import { createProceduralTextures } from './proceduralTextures';

export interface HudTelemetry {
  x: number;
  y: number;
  z: number;
  yaw: number;
  speed: number;
  biome: BiomeId;
  hour: number;
  weather: WeatherMode;
  isGrounded: boolean;
}

export type LandmarkId = 'vista' | 'waterfall' | 'cave' | 'ridge';

export const LANDMARKS: Record<LandmarkId, { label: string; x: number; z: number; yaw: number }> = {
  vista: { label: 'Lake Overlook', x: 10, z: 44, yaw: Math.PI },
  waterfall: { label: 'Waterfall Gorge', x: WATERFALL_X, z: WATERFALL_Z + 26, yaw: Math.PI },
  cave: { label: 'Cliff Cavern', x: -58, z: -69, yaw: Math.PI + 0.15 },
  ridge: { label: 'Timberline Pass', x: -34, z: 12, yaw: Math.PI - 0.3 },
};

export interface InstancedMapData {
  trees: Array<{ x: number; z: number; kind: 'conifer' | 'broadleaf' | 'birch'; scale: number }>;
  rocks: Array<{ x: number; z: number; scale: number }>;
}

export interface WorldController {
  setWeather: (mode: WeatherMode) => void;
  setHour: (hour: number) => void;
  setAutoCycle: (enabled: boolean) => void;
  setGameState: (state: 'title' | 'playing' | 'paused') => void;
  setTouchInput: (mx: number, my: number, sprint: boolean) => void;
  triggerJump: () => void;
  teleportTo: (id: LandmarkId) => void;
  resetPlayer: () => void;
  getMapData: () => InstancedMapData;
  dispose: () => void;
}

function buildSkyDomeShader() {
  return new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    uniforms: {
      uTopColor: { value: new THREE.Color('#4a7fb5') },
      uHorizonColor: { value: new THREE.Color('#c6d8e6') },
      uSunDir: { value: new THREE.Vector3(0.3, 0.7, -0.5).normalize() },
      uSunColor: { value: new THREE.Color('#fff1d9') },
      uDayFactor: { value: 1.0 },
    },
    vertexShader: `
      varying vec3 vWorldDir;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorldDir = normalize(position);
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: `
      uniform vec3 uTopColor;
      uniform vec3 uHorizonColor;
      uniform vec3 uSunDir;
      uniform vec3 uSunColor;
      uniform float uDayFactor;
      varying vec3 vWorldDir;

      void main() {
        float h = clamp(vWorldDir.y, 0.0, 1.0);
        vec3 col = mix(uHorizonColor, uTopColor, pow(h, 0.58));

        // Atmospheric solar halo & crisp disc
        float sunDot = max(dot(normalize(vWorldDir), normalize(uSunDir)), 0.0);
        col += uSunColor * pow(sunDot, 12.0) * 0.28 * max(uDayFactor, 0.12);
        col += uSunColor * smoothstep(0.9965, 0.9988, sunDot) * (1.2 + uDayFactor * 0.8);

        // Subtle starfield at night
        float starMask = clamp(1.0 - uDayFactor * 1.4, 0.0, 1.0) * smoothstep(0.08, 0.45, h);
        if (starMask > 0.01) {
          float s = fract(sin(dot(floor(vWorldDir.xz * 260.0 + vWorldDir.y * 190.0), vec2(12.9898, 78.233))) * 43758.5453);
          float twinkle = step(0.9965, s) * starMask;
          col += vec3(0.85, 0.92, 1.0) * twinkle * 0.85;
        }
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
}

export function mountWorldScene(
  container: HTMLElement,
  onTelemetry: (data: HudTelemetry) => void,
): WorldController {
  // Software-WebGL guard (SwiftShader / llvmpipe / headless verification)
  const isSoftwareGl = (() => {
    const probe = document.createElement('canvas');
    const gl = probe.getContext('webgl2');
    if (!gl) return true;
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    const param = ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER;
    const gpu = String(gl.getParameter(param));
    gl.getExtension('WEBGL_lose_context')?.loseContext();
    return /SwiftShader|llvmpipe|softpipe|Software|Basic Render/i.test(gpu);
  })();

  const width = Math.max(container.clientWidth, 320);
  const height = Math.max(container.clientHeight, 240);

  const renderer = new THREE.WebGLRenderer({
    antialias: !isSoftwareGl,
    powerPreference: 'high-performance',
  });
  renderer.setSize(width, height);
  renderer.setPixelRatio(isSoftwareGl ? 1 : Math.min(window.devicePixelRatio, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.08;
  renderer.shadowMap.enabled = !isSoftwareGl;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.domElement.style.touchAction = 'none';
  container.appendChild(renderer.domElement);

  const scene = new THREE.Scene();
  const fog = new THREE.FogExp2('#c6d8e6', 0.0022);
  scene.fog = fog;

  const camera = new THREE.PerspectiveCamera(58, width / height, 0.25, 1200);

  // Studio PBR reflection environment (zero external HDR fetches)
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  pmrem.dispose();

  const maxAniso = renderer.capabilities.getMaxAnisotropy();
  const textures = createProceduralTextures(maxAniso);

  // Sky Dome
  const skyMat = buildSkyDomeShader();
  const skyDome = new THREE.Mesh(new THREE.SphereGeometry(950, 28, 18), skyMat);
  scene.add(skyDome);

  // Lighting rig: warm directional sun key + cool hemisphere sky/ground fill
  const sunLight = new THREE.DirectionalLight('#fff1d9', 2.2);
  sunLight.position.set(80, 140, -60);
  sunLight.castShadow = !isSoftwareGl;
  sunLight.shadow.mapSize.set(1024, 1024);
  sunLight.shadow.camera.left = -95;
  sunLight.shadow.camera.right = 95;
  sunLight.shadow.camera.top = 95;
  sunLight.shadow.camera.bottom = -95;
  sunLight.shadow.camera.near = 10;
  sunLight.shadow.camera.far = 360;
  sunLight.shadow.bias = -0.0006;
  sunLight.shadow.normalBias = 0.04;
  scene.add(sunLight);
  scene.add(sunLight.target);

  const hemiLight = new THREE.HemisphereLight('#9bc2e8', '#4d5c45', 0.95);
  scene.add(hemiLight);

  // ===== 1. RDR-SCALE TERRAIN MESH WITH HYDRAULIC EROSION & SNOW PEAKS =====
  const terrainSegs = 160;
  const terrainSize = WORLD_HALF_SIZE * 2;
  const terrainGeo = new THREE.PlaneGeometry(terrainSize, terrainSize, terrainSegs, terrainSegs);
  terrainGeo.rotateX(-Math.PI / 2);
  const posAttr = terrainGeo.attributes.position as THREE.BufferAttribute;
  const colors = new Float32Array(posAttr.count * 3);
  const tmpColor = new THREE.Color();

  const colMeadow = new THREE.Color('#4c6b36');
  const colMeadowDry = new THREE.Color('#6b7b3e');
  const colForest = new THREE.Color('#2f4729');
  const colRiverGravel = new THREE.Color('#6b6358');
  const colShoreSand = new THREE.Color('#7d7564');
  const colCliff = new THREE.Color('#5a5f63');
  const colCliffDark = new THREE.Color('#3f4448');
  const colSnow = new THREE.Color('#dce4ec');

  for (let i = 0; i < posAttr.count; i++) {
    const x = posAttr.getX(i);
    const z = posAttr.getZ(i);
    const y = sampleHeight(x, z);
    posAttr.setY(i, y);

    const { slopeDeg } = sampleNormal(x, z, 2.0);
    const rDist = distanceToRiver(x, z);
    const lDist = distanceToLake(x, z);
    const rw = riverHalfWidth(z);
    const micro = fbm2D(x * 0.045, z * 0.045, 2, 2.0, 0.5, 909) * 0.5 + 0.5;

    // Smart elevation + slope + erosion splatting
    tmpColor.copy(colMeadow).lerp(colMeadowDry, micro * 0.65);

    const forestMask = smoothstep(20, 32, y) * (1 - smoothstep(50, 62, y));
    tmpColor.lerp(colForest, forestMask * 0.72);

    const shoreMask = (1 - smoothstep(WATER_LEVEL - 0.6, WATER_LEVEL + 2.8, y)) * smoothstep(LAKE_RADIUS * 1.4, LAKE_RADIUS * 0.85, lDist);
    tmpColor.lerp(colShoreSand, shoreMask * 0.78);

    const riverMask = smoothstep(rw * 1.9, rw * 0.65, rDist) * (1 - smoothstep(WATER_LEVEL + 3.5, WATER_LEVEL + 10.0, y));
    tmpColor.lerp(colRiverGravel, riverMask * 0.9);

    const cliffMask = smoothstep(26, 44, slopeDeg);
    const strata = 0.5 + 0.5 * Math.sin(y * 0.42 + micro * 2.5);
    tmpColor.lerp(strata > 0.5 ? colCliff : colCliffDark, cliffMask * 0.92);

    const snowMask = smoothstep(64, 86, y) * (1 - smoothstep(46, 68, slopeDeg));
    tmpColor.lerp(colSnow, snowMask * 0.95);

    colors[i * 3] = tmpColor.r;
    colors[i * 3 + 1] = tmpColor.g;
    colors[i * 3 + 2] = tmpColor.b;
  }

  terrainGeo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  terrainGeo.computeVertexNormals();

  const terrainMat = new THREE.MeshStandardMaterial({
    vertexColors: true,
    roughness: 0.92,
    metalness: 0.02,
    bumpMap: textures.terrainBump,
    bumpScale: 0.38,
  });
  const terrainMesh = new THREE.Mesh(terrainGeo, terrainMat);
  terrainMesh.receiveShadow = true;
  scene.add(terrainMesh);

  // Outer distant mountain horizon skirt so terrain never ends abruptly in a void
  const skirtGeo = new THREE.RingGeometry(WORLD_HALF_SIZE - 12, 740, 48, 4);
  skirtGeo.rotateX(-Math.PI / 2);
  const sp = skirtGeo.attributes.position as THREE.BufferAttribute;
  for (let i = 0; i < sp.count; i++) {
    const sx = sp.getX(i);
    const sz = sp.getZ(i);
    const dist = Math.hypot(sx, sz);
    const outer = smoothstep(WORLD_HALF_SIZE - 10, 680, dist);
    const ridge = Math.abs(fbm2D(sx * 0.004, sz * 0.004, 3, 2.0, 0.5, 412));
    sp.setY(i, 12 + outer * (80 + ridge * 130));
  }
  skirtGeo.computeVertexNormals();
  const skirtMat = new THREE.MeshStandardMaterial({ color: 0x4b565e, roughness: 0.95, metalness: 0 });
  const skirtMesh = new THREE.Mesh(skirtGeo, skirtMat);
  scene.add(skirtMesh);

  // ===== 2. ALPINE LAKE, ERODED RIVER RIBBON & CASCADING WATERFALL =====
  const waterMat = new THREE.MeshPhysicalMaterial({
    color: 0x1a5f76,
    roughness: 0.1,
    metalness: 0.18,
    transparent: true,
    opacity: 0.88,
    reflectivity: 0.9,
  });

  // Lake disc
  const lakeGeo = new THREE.CircleGeometry(LAKE_RADIUS * 1.18, 40);
  lakeGeo.rotateX(-Math.PI / 2);
  const lakeMesh = new THREE.Mesh(lakeGeo, waterMat);
  lakeMesh.position.set(LAKE_CENTER_X, WATER_LEVEL, LAKE_CENTER_Z);
  lakeMesh.receiveShadow = true;
  scene.add(lakeMesh);

  // River spline ribbon winding from waterfall basin south through the valley
  const riverPts: THREE.Vector3[] = [];
  for (let z = WATERFALL_Z + 2; z <= 220; z += 12) {
    riverPts.push(new THREE.Vector3(riverCenterX(z), WATER_LEVEL - 0.1, z));
  }
  const riverVerts: number[] = [];
  const riverIndices: number[] = [];
  for (let i = 0; i < riverPts.length; i++) {
    const p = riverPts[i];
    const hw = riverHalfWidth(p.z) * 1.18;
    riverVerts.push(p.x - hw, p.y, p.z, p.x + hw, p.y, p.z);
    if (i < riverPts.length - 1) {
      const a = i * 2;
      riverIndices.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
    }
  }
  const riverGeo = new THREE.BufferGeometry();
  riverGeo.setAttribute('position', new THREE.Float32BufferAttribute(riverVerts, 3));
  riverGeo.setIndex(riverIndices);
  riverGeo.computeVertexNormals();
  const riverMesh = new THREE.Mesh(riverGeo, waterMat);
  scene.add(riverMesh);

  // Cascading Waterfall Curtain with procedural feathered foam streaks
  const wfCanvas = document.createElement('canvas');
  wfCanvas.width = 128;
  wfCanvas.height = 256;
  const wCtx = wfCanvas.getContext('2d')!;
  const wGrad = wCtx.createLinearGradient(0, 0, 128, 0);
  wGrad.addColorStop(0.0, 'rgba(130, 185, 215, 0.0)');
  wGrad.addColorStop(0.18, 'rgba(165, 212, 238, 0.72)');
  wGrad.addColorStop(0.5, 'rgba(218, 240, 250, 0.92)');
  wGrad.addColorStop(0.82, 'rgba(165, 212, 238, 0.72)');
  wGrad.addColorStop(1.0, 'rgba(130, 185, 215, 0.0)');
  wCtx.fillStyle = wGrad;
  wCtx.fillRect(0, 0, 128, 256);
  for (let s = 0; s < 42; s++) {
    const sx = 12 + (s * 29) % 104;
    const sw = 2 + (s % 4);
    const sy = (s * 43) % 200;
    const sh = 42 + (s % 5) * 18;
    wCtx.fillStyle = s % 2 === 0 ? 'rgba(245, 252, 255, 0.55)' : 'rgba(92, 148, 178, 0.35)';
    wCtx.fillRect(sx, sy, sw, sh);
  }
  const vFade = wCtx.createLinearGradient(0, 0, 0, 256);
  vFade.addColorStop(0, 'rgba(255,255,255,0)');
  vFade.addColorStop(0.12, 'rgba(255,255,255,1)');
  vFade.addColorStop(0.85, 'rgba(255,255,255,1)');
  vFade.addColorStop(1, 'rgba(255,255,255,0)');
  wCtx.globalCompositeOperation = 'destination-in';
  wCtx.fillStyle = vFade;
  wCtx.fillRect(0, 0, 128, 256);

  const wfTex = new THREE.CanvasTexture(wfCanvas);
  wfTex.colorSpace = THREE.SRGBColorSpace;
  wfTex.wrapS = THREE.ClampToEdgeWrapping;
  wfTex.wrapT = THREE.RepeatWrapping;

  const wfHeight = WATERFALL_TOP_Y - WATERFALL_BOTTOM_Y;
  const wfGeo = new THREE.PlaneGeometry(13, wfHeight, 8, 12);
  const wfp = wfGeo.attributes.position as THREE.BufferAttribute;
  for (let i = 0; i < wfp.count; i++) {
    const wy = wfp.getY(i);
    const t = (wfHeight * 0.5 - wy) / wfHeight; // 0 top -> 1 bottom
    wfp.setZ(i, Math.sin(t * Math.PI) * 2.2 + t * 4.8);
  }
  wfGeo.computeVertexNormals();
  const wfMat = new THREE.MeshStandardMaterial({
    map: wfTex,
    color: 0xffffff,
    emissive: 0x305b73,
    emissiveIntensity: 0.25,
    roughness: 0.22,
    transparent: true,
    opacity: 0.9,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
  const waterfallMesh = new THREE.Mesh(wfGeo, wfMat);
  waterfallMesh.position.set(WATERFALL_X, WATERFALL_BOTTOM_Y + wfHeight * 0.5 - 2, WATERFALL_Z + 1);
  scene.add(waterfallMesh);

  // Animated Waterfall Mist Puffs (pooled sprites)
  const mistCount = 26;
  const mistSprites: THREE.Sprite[] = [];
  const mistMat = new THREE.SpriteMaterial({
    map: textures.mistParticle,
    color: 0xe6f2fa,
    transparent: true,
    opacity: 0.52,
    depthWrite: false,
  });
  for (let i = 0; i < mistCount; i++) {
    const sp = new THREE.Sprite(mistMat);
    sp.position.set(
      WATERFALL_X + (Math.random() - 0.5) * 14,
      WATERFALL_BOTTOM_Y + 1.5 + Math.random() * 10,
      WATERFALL_Z + 7 + (Math.random() - 0.5) * 8,
    );
    const s = 6 + Math.random() * 10;
    sp.scale.set(s, s, 1);
    scene.add(sp);
    mistSprites.push(sp);
  }

  // ===== 3. WALKABLE CLIFF CAVE ARCHWAY & DARK RECESS =====
  const caveGroup = new THREE.Group();
  caveGroup.position.set(CAVE_CENTER_X, CAVE_FLOOR_Y, CAVE_CENTER_Z);
  const caveRockMat = new THREE.MeshStandardMaterial({
    color: 0x4b4f53,
    roughness: 0.9,
    metalness: 0.04,
    bumpMap: textures.rockBump,
    bumpScale: 0.65,
  });
  const archGeo = new THREE.TorusGeometry(7.2, 3.2, 10, 18, Math.PI);
  const archMesh = new THREE.Mesh(archGeo, caveRockMat);
  archMesh.position.set(0, 0.5, 1.5);
  archMesh.castShadow = true;
  archMesh.receiveShadow = true;
  caveGroup.add(archMesh);

  // Dark deep cavern interior cylinder backing
  const innerGeo = new THREE.CylinderGeometry(6.8, 7.6, 16, 14, 1, false, 0, Math.PI * 2);
  innerGeo.rotateX(Math.PI / 2);
  const innerMat = new THREE.MeshBasicMaterial({ color: 0x0b0f13, side: THREE.BackSide });
  const innerTunnel = new THREE.Mesh(innerGeo, innerMat);
  innerTunnel.position.set(0, 0.6, -5.5);
  caveGroup.add(innerTunnel);

  // Flanking basalt monolith pillars & mossy threshold slab
  for (const side of [-1, 1]) {
    const colGeo = new THREE.CylinderGeometry(2.2, 2.9, 13.5, 7);
    const col = new THREE.Mesh(colGeo, caveRockMat);
    col.position.set(side * 7.5, 5.2, 2.6);
    col.rotation.z = side * 0.08;
    col.castShadow = true;
    col.receiveShadow = true;
    caveGroup.add(col);
  }
  const lanternGlow = new THREE.PointLight(0xe2a04f, 5.5, 18, 2);
  lanternGlow.position.set(0, 3.2, 0.5);
  caveGroup.add(lanternGlow);
  scene.add(caveGroup);

  // ===== 4. SMART BIOME-DISTRIBUTED INSTANCED VEGETATION & GEOLOGY =====
  const rng = createSeededRng(20261229);
  const dummy = new THREE.Object3D();
  const instColor = new THREE.Color();

  // --- Conifer Trees (multi-tier composite: bark trunk + 3 layered drooping needle cones) ---
  const maxConifers = 240;
  const coniferMatrices: THREE.Matrix4[] = [];
  const coniferColors: THREE.Color[] = [];

  const maxBroadleaf = 85;
  const broadMatrices: THREE.Matrix4[] = [];
  const broadColors: THREE.Color[] = [];

  const maxBirches = 65;
  const birchMatrices: THREE.Matrix4[] = [];
  const birchColors: THREE.Color[] = [];

  const maxRocks = 210;
  const rockMatrices: THREE.Matrix4[] = [];
  const rockColors: THREE.Color[] = [];

  const maxGrasses = 420;
  const grassMatrices: THREE.Matrix4[] = [];
  const grassColors: THREE.Color[] = [];

  const maxLogs = 55;
  const logMatrices: THREE.Matrix4[] = [];

  // Exact procedural instance coordinates exported directly to the live minimap
  const mapTrees: InstancedMapData['trees'] = [];
  const mapRocks: InstancedMapData['rocks'] = [];

  const coniferPalette = ['#26412f', '#2c4c36', '#21382a', '#35543c', '#3d5e3a', '#4f6538'];
  const broadPalette = ['#4a6b32', '#587839', '#67823d', '#3f5f2b', '#7b8a3e'];
  const birchPalette = ['#6b8c3f', '#809b44', '#9aa144', '#5c7c3a'];
  const rockPalette = ['#6c7175', '#5a5f63', '#7a7e80', '#4d5256', '#85837c'];

  const sampleScatterPos = (spread: number): [number, number] => [
    (rng() - 0.5) * spread,
    (rng() - 0.5) * spread,
  ];

  // Populate trees using smart biome, slope, and spawn-vista clearing rules
  for (let i = 0; i < 1600 && (coniferMatrices.length < maxConifers || broadMatrices.length < maxBroadleaf || birchMatrices.length < maxBirches); i++) {
    const [tx, tz] = sampleScatterPos(WORLD_HALF_SIZE * 1.72);
    const spawnDist = Math.hypot(tx - 10, tz - 44);
    if (spawnDist < 12) continue; // Keep spawn trail clear
    if (Math.abs(tx - 10) < 12 && tz < 44 && tz > -20) continue; // Keep clear vista sightline to lake & waterfall

    const ty = sampleHeight(tx, tz);
    if (ty < WATER_LEVEL + 1.0 || ty > 66) continue;
    const { slopeDeg } = sampleNormal(tx, tz, 1.5);
    if (slopeDeg > 34) continue;
    if (distanceToRiver(tx, tz) < riverHalfWidth(tz) + 2.2) continue;
    if (distanceToLake(tx, tz) < LAKE_RADIUS * 1.05) continue;
    if (Math.hypot(tx - CAVE_CENTER_X, tz - CAVE_CENTER_Z) < 13) continue;

    const biome = classifyBiome(tx, tz, ty, slopeDeg);
    const isSubalpine = biome === 'subalpine_conifer';
    const scale = isSubalpine ? 0.72 + rng() * 0.55 : 0.85 + rng() * 0.95;

    dummy.position.set(tx, ty - 0.25, tz);
    dummy.rotation.set((rng() - 0.5) * 0.06, rng() * Math.PI * 2, (rng() - 0.5) * 0.06);
    dummy.scale.set(scale * (0.88 + rng() * 0.24), scale * (0.9 + rng() * 0.28), scale * (0.88 + rng() * 0.24));
    dummy.updateMatrix();

    if ((biome === 'temperate_forest' || biome === 'subalpine_conifer') && coniferMatrices.length < maxConifers) {
      coniferMatrices.push(dummy.matrix.clone());
      coniferColors.push(new THREE.Color(coniferPalette[Math.floor(rng() * coniferPalette.length)]));
      mapTrees.push({ x: tx, z: tz, kind: 'conifer', scale });
    } else if (biome === 'meadow_valley' && rng() > 0.45 && broadMatrices.length < maxBroadleaf) {
      broadMatrices.push(dummy.matrix.clone());
      broadColors.push(new THREE.Color(broadPalette[Math.floor(rng() * broadPalette.length)]));
      mapTrees.push({ x: tx, z: tz, kind: 'broadleaf', scale });
    } else if (birchMatrices.length < maxBirches && ty < 34) {
      birchMatrices.push(dummy.matrix.clone());
      birchColors.push(new THREE.Color(birchPalette[Math.floor(rng() * birchPalette.length)]));
      mapTrees.push({ x: tx, z: tz, kind: 'birch', scale });
    }
  }

  // Conifer InstancedMesh layers (trunk + 3 stacked needle tiers)
  const barkMat = new THREE.MeshStandardMaterial({ color: 0x4b3828, roughness: 0.92 });
  const birchBarkMat = new THREE.MeshStandardMaterial({ color: 0xd8d3c8, roughness: 0.8 });
  const leafMat = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.82 });

  const makeInstancedLayer = (
    geo: THREE.BufferGeometry,
    mat: THREE.Material,
    matrices: THREE.Matrix4[],
    tintColors?: THREE.Color[],
    castShadow = true,
  ) => {
    if (matrices.length === 0) return null;
    const im = new THREE.InstancedMesh(geo, mat, matrices.length);
    for (let i = 0; i < matrices.length; i++) {
      im.setMatrixAt(i, matrices[i]);
      if (tintColors) im.setColorAt(i, tintColors[i]);
    }
    im.instanceMatrix.needsUpdate = true;
    if (im.instanceColor) im.instanceColor.needsUpdate = true;
    im.castShadow = castShadow && !isSoftwareGl;
    im.receiveShadow = true;
    im.computeBoundingSphere();
    scene.add(im);
    return im;
  };

  // Realistic human-scale heights: base conifer ~16m tall -> scaled to 12..30m!
  const cTrunkGeo = new THREE.CylinderGeometry(0.24, 0.48, 7.5, 6);
  cTrunkGeo.translate(0, 3.75, 0);
  const cTier1Geo = new THREE.ConeGeometry(4.0, 6.2, 7);
  cTier1Geo.translate(0, 7.0, 0);
  const cTier2Geo = new THREE.ConeGeometry(3.1, 5.6, 7);
  cTier2Geo.translate(0, 10.6, 0);
  const cTier3Geo = new THREE.ConeGeometry(2.0, 4.8, 7);
  cTier3Geo.translate(0, 13.8, 0);

  makeInstancedLayer(cTrunkGeo, barkMat, coniferMatrices);
  makeInstancedLayer(cTier1Geo, leafMat, coniferMatrices, coniferColors);
  makeInstancedLayer(cTier2Geo, leafMat, coniferMatrices, coniferColors);
  makeInstancedLayer(cTier3Geo, leafMat, coniferMatrices, coniferColors);

  // Broadleaf Oaks (trunk + 2 overlapping foliage crown lobes)
  const bTrunkGeo = new THREE.CylinderGeometry(0.32, 0.62, 6.2, 6);
  bTrunkGeo.translate(0, 3.1, 0);
  const bCrown1Geo = new THREE.DodecahedronGeometry(4.2, 0);
  bCrown1Geo.scale(1.15, 0.8, 1.1);
  bCrown1Geo.translate(0, 7.4, 0);
  const bCrown2Geo = new THREE.DodecahedronGeometry(3.1, 0);
  bCrown2Geo.translate(1.8, 6.6, 1.2);
  makeInstancedLayer(bTrunkGeo, barkMat, broadMatrices);
  makeInstancedLayer(bCrown1Geo, leafMat, broadMatrices, broadColors);
  makeInstancedLayer(bCrown2Geo, leafMat, broadMatrices, broadColors);

  // Silver Birches (pale trunk + slender airy crown)
  const biTrunkGeo = new THREE.CylinderGeometry(0.14, 0.24, 8.2, 6);
  biTrunkGeo.translate(0, 4.1, 0);
  const biCrownGeo = new THREE.DodecahedronGeometry(2.8, 0);
  biCrownGeo.scale(0.9, 1.35, 0.9);
  biCrownGeo.translate(0, 8.8, 0);
  makeInstancedLayer(biTrunkGeo, birchBarkMat, birchMatrices);
  makeInstancedLayer(biCrownGeo, leafMat, birchMatrices, birchColors);

  // Stones / Boulders / River Cobbles / Basalt Slabs (varied 0.3m..5.5m, strictly on walkable slopes so nothing floats)
  for (let i = 0; i < 900 && rockMatrices.length < maxRocks; i++) {
    const [rx, rz] = sampleScatterPos(WORLD_HALF_SIZE * 1.35);
    const ry = sampleHeight(rx, rz);
    if (ry < WATER_LEVEL - 0.8 || ry > 62) continue;
    const { slopeDeg } = sampleNormal(rx, rz, 1.8);
    if (slopeDeg > 26) continue;
    if (Math.hypot(rx - 10, rz - 44) < 5) continue;
    const isNearWater = distanceToRiver(rx, rz) < riverHalfWidth(rz) + 3.5 || Math.abs(distanceToLake(rx, rz) - LAKE_RADIUS) < 7;
    const scale = isNearWater ? 0.55 + rng() * 1.5 : 0.85 + rng() * 3.4;

    dummy.position.set(rx, ry - scale * 0.42, rz);
    dummy.rotation.set(rng() * 0.35, rng() * Math.PI * 2, rng() * 0.35);
    dummy.scale.set(scale * (0.85 + rng() * 0.5), scale * (0.55 + rng() * 0.42), scale * (0.85 + rng() * 0.5));
    dummy.updateMatrix();
    rockMatrices.push(dummy.matrix.clone());
    instColor.set(rockPalette[Math.floor(rng() * rockPalette.length)]);
    rockColors.push(instColor.clone());
    mapRocks.push({ x: rx, z: rz, scale });
  }

  const rockGeo = new THREE.DodecahedronGeometry(1.0, 1);
  const rockMat = new THREE.MeshStandardMaterial({
    color: 0xffffff,
    roughness: 0.86,
    metalness: 0.04,
    bumpMap: textures.rockBump,
    bumpScale: 0.35,
  });
  makeInstancedLayer(rockGeo, rockMat, rockMatrices, rockColors);

  // Natural multi-blade grass tufts & alpine meadow clumps (no traffic-cone pyramids)
  const grassMeadowPalette = ['#4b6e32', '#5c7e3a', '#3f622c', '#6e8c40', '#58743f', '#7d8a45'];
  for (let i = 0; i < 1600 && grassMatrices.length < maxGrasses; i++) {
    const [gx, gz] = sampleScatterPos(175);
    const gy = sampleHeight(gx, gz);
    if (gy < WATER_LEVEL + 0.35 || gy > 42) continue;
    const { slopeDeg } = sampleNormal(gx, gz, 1.2);
    if (slopeDeg > 24) continue;
    if (distanceToLake(gx, gz) < LAKE_RADIUS * 1.02) continue;

    const s = 0.55 + rng() * 0.95;
    dummy.position.set(gx, gy - 0.05, gz);
    dummy.rotation.set(0, rng() * Math.PI * 2, 0);
    dummy.scale.set(s, s * (0.65 + rng() * 0.8), s);
    dummy.updateMatrix();
    grassMatrices.push(dummy.matrix.clone());
    grassColors.push(new THREE.Color(grassMeadowPalette[Math.floor(rng() * grassMeadowPalette.length)]));
  }
  const bladePositions = new Float32Array([
    // Blade 1
    -0.08, 0, 0,  0.08, 0, 0,  0.0, 0.72, 0.14,
    // Blade 2 (angled left)
    -0.18, 0, 0.05,  -0.02, 0, -0.05,  -0.32, 0.62, -0.08,
    // Blade 3 (angled right)
    0.04, 0, -0.05,  0.2, 0, 0.06,  0.34, 0.58, 0.1,
    // Blade 4 (tall center cross)
    0, 0, -0.1,  0, 0, 0.1,  -0.06, 0.82, -0.16,
  ]);
  const tuftGeo = new THREE.BufferGeometry();
  tuftGeo.setAttribute('position', new THREE.BufferAttribute(bladePositions, 3));
  tuftGeo.computeVertexNormals();
  const tuftMat = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.9, side: THREE.DoubleSide });
  makeInstancedLayer(tuftGeo, tuftMat, grassMatrices, grassColors, false);

  // Minor environmental details: Fallen timber logs strictly on gentle forest slopes
  for (let i = 0; i < 650 && logMatrices.length < maxLogs; i++) {
    const [lx, lz] = sampleScatterPos(190);
    const ly = sampleHeight(lx, lz);
    if (ly < WATER_LEVEL + 1.2 || ly > 38) continue;
    const { slopeDeg } = sampleNormal(lx, lz, 1.5);
    if (slopeDeg > 18) continue;
    if (distanceToLake(lx, lz) < LAKE_RADIUS * 1.05) continue;
    if (Math.hypot(lx - 10, lz - 44) < 8) continue;
    dummy.position.set(lx, ly + 0.06, lz);
    dummy.rotation.set(0, rng() * Math.PI * 2, Math.PI * 0.5 + (rng() - 0.5) * 0.06);
    const len = 0.7 + rng() * 0.9;
    dummy.scale.set(0.85, len, 0.85);
    dummy.updateMatrix();
    logMatrices.push(dummy.matrix.clone());
  }
  const logGeo = new THREE.CylinderGeometry(0.24, 0.3, 4.2, 6);
  makeInstancedLayer(logGeo, barkMat, logMatrices);

  // ===== 5. DYNAMIC PRECIPITATION (Rain / Snow Points) =====
  const precipCount = 900;
  const precipPos = new Float32Array(precipCount * 3);
  for (let i = 0; i < precipCount; i++) {
    precipPos[i * 3] = (Math.random() - 0.5) * 70;
    precipPos[i * 3 + 1] = Math.random() * 34;
    precipPos[i * 3 + 2] = (Math.random() - 0.5) * 70;
  }
  const precipGeo = new THREE.BufferGeometry();
  precipGeo.setAttribute('position', new THREE.BufferAttribute(precipPos, 3));
  const precipMat = new THREE.PointsMaterial({
    color: 0xcbe0f0,
    size: 0.25,
    transparent: true,
    opacity: 0,
    depthWrite: false,
  });
  const precipPoints = new THREE.Points(precipGeo, precipMat);
  precipPoints.frustumCulled = false;
  scene.add(precipPoints);

  // ===== 6. PLAYER EXPLORER RIG (1.8 m HUMAN HEIGHT) =====
  const player = createPlayerRig(textures.contactShadow);
  const startX = LANDMARKS.vista.x;
  const startZ = LANDMARKS.vista.z;
  const startY = sampleHeight(startX, startZ);
  player.root.position.set(startX, startY, startZ);
  scene.add(player.root);

  // Simulation state (mutated in loop, throttled HUD telemetry)
  let gameState: 'title' | 'playing' | 'paused' = 'title';
  let currentWeather: WeatherMode = 'clear';
  let currentHour = 10.2;
  let autoCycle = false;

  let playerX = startX;
  let playerY = startY;
  let playerZ = startZ;
  let playerVy = 0;
  let playerYaw = LANDMARKS.vista.yaw;
  let isGrounded = true;
  let speed = 0;
  let distancePhase = 0;

  let camYaw = LANDMARKS.vista.yaw;
  let camPitch = -0.04; // Horizon-level angle showing peaks & sky on spawn; freely unlocked [-1.22..1.28]
  let camDist = 6.8;
  let activeLookPtrId: number | null = null;
  let isDragging = false;
  let lastPtrX = 0;
  let lastPtrY = 0;

  const keys = new Set<string>();
  let jumpQueued = false;
  let touchMoveX = 0;
  let touchMoveY = 0;
  let touchSprint = false;

  // Scratch vectors (zero GC in loop)
  const _targetPos = new THREE.Vector3();
  const _camGoal = new THREE.Vector3(startX + 12, startY + 11, startZ + 18);
  const _lookGoal = new THREE.Vector3(-4, 24, -76);
  const _curLook = new THREE.Vector3(-4, 24, -76);

  // Place camera immediately above the overlook trail so first paint never clips terrain
  camera.position.set(startX + 12, Math.max(sampleHeight(startX + 12, startZ + 18) + 8, startY + 11), startZ + 18);
  camera.lookAt(_curLook);
  skyDome.position.copy(camera.position);

  // Input listeners
  const onKeyDown = (e: KeyboardEvent) => {
    const code = e.code;
    if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space'].includes(code)) {
      if (gameState === 'playing') e.preventDefault();
    }
    keys.add(code);
    if (code === 'Space' && !e.repeat && gameState === 'playing') {
      jumpQueued = true;
    }
  };
  const onKeyUp = (e: KeyboardEvent) => {
    keys.delete(e.code);
  };
  const onBlur = () => {
    keys.clear();
    isDragging = false;
  };
  const onPtrDown = (e: PointerEvent) => {
    if (e.target !== renderer.domElement) return;
    isDragging = true;
    activeLookPtrId = e.pointerId;
    lastPtrX = e.clientX;
    lastPtrY = e.clientY;
    renderer.domElement.setPointerCapture?.(e.pointerId);
  };
  const onPtrMove = (e: PointerEvent) => {
    if (!isDragging || gameState !== 'playing') return;
    if (activeLookPtrId !== null && e.pointerId !== activeLookPtrId) return;
    const dx = e.clientX - lastPtrX;
    const dy = e.clientY - lastPtrY;
    lastPtrX = e.clientX;
    lastPtrY = e.clientY;
    camYaw -= dx * 0.0058;
    // Fully unlocked vertical pitch: look straight up into sky (-1.22 rad) or overhead down (+1.28 rad)
    camPitch = clamp(camPitch + dy * 0.0048, -1.22, 1.28);
  };
  const onPtrUp = (e: PointerEvent) => {
    if (activeLookPtrId !== null && e.pointerId !== activeLookPtrId) return;
    isDragging = false;
    activeLookPtrId = null;
  };
  const onWheel = (e: WheelEvent) => {
    if (gameState !== 'playing') return;
    camDist = clamp(camDist + e.deltaY * 0.008, 3.6, 18);
  };
  const onResize = () => {
    const w = Math.max(container.clientWidth, 320);
    const h = Math.max(container.clientHeight, 240);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h);
  };

  window.addEventListener('keydown', onKeyDown);
  window.addEventListener('keyup', onKeyUp);
  window.addEventListener('blur', onBlur);
  renderer.domElement.addEventListener('pointerdown', onPtrDown);
  window.addEventListener('pointermove', onPtrMove);
  window.addEventListener('pointerup', onPtrUp);
  renderer.domElement.addEventListener('wheel', onWheel, { passive: true });
  window.addEventListener('resize', onResize);

  const applyAtmosphere = () => {
    const atmo = computeAtmosphere(currentHour, currentWeather);
    skyMat.uniforms.uTopColor.value.set(atmo.skyTopHex);
    skyMat.uniforms.uHorizonColor.value.set(atmo.skyHorizonHex);
    skyMat.uniforms.uSunDir.value.set(atmo.sunDir[0], atmo.sunDir[1], atmo.sunDir[2]).normalize();
    skyMat.uniforms.uSunColor.value.set(atmo.sunColorHex);
    skyMat.uniforms.uDayFactor.value = atmo.dayFactor;

    fog.color.set(atmo.fogHex);
    fog.density = atmo.fogDensity;

    sunLight.color.set(atmo.sunColorHex);
    sunLight.intensity = atmo.sunIntensity;
    sunLight.position.set(
      playerX + atmo.sunDir[0] * 140,
      playerY + Math.max(18, atmo.sunDir[1] * 140),
      playerZ + atmo.sunDir[2] * 140,
    );
    sunLight.target.position.set(playerX, playerY, playerZ);
    sunLight.target.updateMatrixWorld();

    hemiLight.color.set(atmo.hemiSkyHex);
    hemiLight.groundColor.set(atmo.hemiGroundHex);
    hemiLight.intensity = atmo.hemiIntensity;

    // Rain wetness darkens & glosses terrain & rocks dynamically
    terrainMat.roughness = 0.92 - atmo.wetness * 0.45;
    rockMat.roughness = 0.86 - atmo.wetness * 0.42;

    if (atmo.precipitation === 'rain') {
      precipMat.color.set('#b8d4e8');
      precipMat.size = 0.24;
      precipMat.opacity = 0.55 * atmo.precipitationIntensity;
    } else if (atmo.precipitation === 'snow') {
      precipMat.color.set('#eef5fc');
      precipMat.size = 0.52;
      precipMat.opacity = 0.78 * atmo.precipitationIntensity;
    } else {
      precipMat.opacity = 0;
    }
    return atmo;
  };

  let atmo = applyAtmosphere();
  let lastHudEmit = 0;
  let lastTime = performance.now();
  let titleTourTime = 0;
  let frameId = 0;
  let disposed = false;

  const afterDraw = (cb: () => void) => {
    const gl = renderer.getContext() as WebGL2RenderingContext;
    const sync = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
    gl.flush();
    const poll = () => {
      if (disposed) {
        if (sync) gl.deleteSync(sync);
        return;
      }
      const state = sync && gl.getSyncParameter(sync, gl.SYNC_STATUS);
      if (state === gl.UNSIGNALED) {
        frameId = window.setTimeout(poll, 5);
      } else {
        if (sync) gl.deleteSync(sync);
        frameId = window.setTimeout(cb, 80);
      }
    };
    frameId = window.setTimeout(poll, 5);
  };

  const tick = () => {
    if (disposed) return;
    const now = performance.now();
    const dt = Math.min((now - lastTime) / 1000, 0.05);
    lastTime = now;

    if (gameState !== 'paused') {
      if (autoCycle) {
        currentHour = (currentHour + dt * 0.22) % 24;
      }
      atmo = applyAtmosphere();

      // Animate waterfall mist puffs rising gently
      for (let i = 0; i < mistCount; i++) {
        const m = mistSprites[i];
        m.position.y += dt * (1.2 + (i % 3) * 0.35);
        if (m.position.y > WATERFALL_BOTTOM_Y + 13) {
          m.position.y = WATERFALL_BOTTOM_Y + 1.0;
        }
      }

      // Animate rain/snow particles relative to player
      if (atmo.precipitation !== 'none') {
        const fallSpeed = atmo.precipitation === 'rain' ? 28 : 4.2;
        const driftX = atmo.windStrength * (atmo.precipitation === 'rain' ? 4.5 : 2.2);
        const arr = precipGeo.attributes.position as THREE.BufferAttribute;
        for (let i = 0; i < precipCount; i++) {
          let py = arr.getY(i) - fallSpeed * dt;
          let px = arr.getX(i) + driftX * dt;
          if (py < -2) {
            py = 32;
            px = (Math.random() - 0.5) * 70;
          }
          arr.setXYZ(i, px, py, arr.getZ(i));
        }
        arr.needsUpdate = true;
        precipPoints.position.set(playerX, playerY - 4, playerZ);
      }

      // Scroll cascading waterfall foam streaks downward
      wfTex.offset.y = (wfTex.offset.y + dt * 0.72) % 1;

      // Player physics & movement
      if (gameState === 'playing') {
        let moveForward = 0;
        let moveRight = 0;
        if (keys.has('KeyW') || keys.has('ArrowUp')) moveForward += 1;
        if (keys.has('KeyS') || keys.has('ArrowDown')) moveForward -= 1;
        if (keys.has('KeyD') || keys.has('ArrowRight')) moveRight += 1;
        if (keys.has('KeyA') || keys.has('ArrowLeft')) moveRight -= 1;

        if (Math.hypot(touchMoveX, touchMoveY) > 0.08) {
          moveRight = touchMoveX;
          moveForward = -touchMoveY;
        }

        const mag = Math.hypot(moveForward, moveRight);
        if (mag > 1) {
          moveForward /= mag;
          moveRight /= mag;
        }

        const sprinting = keys.has('ShiftLeft') || keys.has('ShiftRight') || touchSprint;
        const targetSpeed = mag > 0.05 ? (sprinting ? 10.5 : 5.4) : 0;
        speed = THREE.MathUtils.damp(speed, targetSpeed, 10, dt);

        if (mag > 0.05) {
          const sinY = Math.sin(camYaw);
          const cosY = Math.cos(camYaw);
          const worldDx = sinY * moveForward - cosY * moveRight;
          const worldDz = cosY * moveForward + sinY * moveRight;

          const nextX = clamp(playerX + worldDx * speed * dt, -WORLD_HALF_SIZE + 20, WORLD_HALF_SIZE - 20);
          const nextZ = clamp(playerZ + worldDz * speed * dt, -WORLD_HALF_SIZE + 20, WORLD_HALF_SIZE - 20);

          const slope = sampleNormal(nextX, nextZ, 1.2).slopeDeg;
          const nextH = sampleHeight(nextX, nextZ);

          // Enforce realistic mountain climbing limit (can't sprint up sheer RDR cliffs)
          if (slope <= 44 || nextH <= playerY) {
            playerX = nextX;
            playerZ = nextZ;
          }

          const desiredYaw = Math.atan2(worldDx, worldDz);
          let diff = desiredYaw - playerYaw;
          while (diff > Math.PI) diff -= Math.PI * 2;
          while (diff < -Math.PI) diff += Math.PI * 2;
          playerYaw += diff * Math.min(1, dt * 11);
          distancePhase += speed * dt * 2.15;
        }

        const groundY = Math.max(WATER_LEVEL - 0.55, sampleHeight(playerX, playerZ));
        if (jumpQueued && isGrounded) {
          playerVy = 7.4;
          isGrounded = false;
        }
        jumpQueued = false;

        playerVy -= 18.5 * dt;
        playerY += playerVy * dt;
        if (playerY <= groundY) {
          playerY = groundY;
          playerVy = 0;
          isGrounded = true;
        }

        player.root.position.set(playerX, playerY, playerZ);
        player.root.rotation.y = playerYaw;
        player.updateAnimation(speed, dt, isGrounded, distancePhase);

        // Smooth unlocked 360° camera allowing full upward look into sky, sun, stars & peaks
        const desiredCamX = playerX - Math.sin(camYaw) * Math.cos(camPitch) * camDist;
        const desiredCamZ = playerZ - Math.cos(camYaw) * Math.cos(camPitch) * camDist;
        const desiredCamY = playerY + 1.85 + Math.sin(camPitch) * camDist;
        const minCamGround = sampleHeight(desiredCamX, desiredCamZ) + 0.55;
        const groundLift = Math.max(0, minCamGround - desiredCamY);

        _camGoal.set(desiredCamX, desiredCamY + groundLift, desiredCamZ);

        // When looking steeply upward (camPitch < 0) and camera stays above terrain,
        // tilt the look point up into the sky instead of locking gaze onto the ground.
        const skyLookLift = groundLift + (camPitch < 0 ? Math.sin(-camPitch) * (camDist * 1.15) : 0);
        camera.position.lerp(_camGoal, 1 - Math.exp(-10 * dt));
        _lookGoal.set(
          playerX + Math.sin(camYaw) * (camPitch < -0.2 ? Math.sin(-camPitch) * 8.0 : 0),
          playerY + 1.9 + skyLookLift,
          playerZ + Math.cos(camYaw) * (camPitch < -0.2 ? Math.sin(-camPitch) * 8.0 : 0),
        );
        _curLook.lerp(_lookGoal, 1 - Math.exp(-14 * dt));
        camera.lookAt(_curLook);
      } else if (gameState === 'title') {
        // Live World Camera Tour showcasing the 1.8m explorer, lake, waterfall, cave & snow peaks
        titleTourTime += dt;
        player.updateAnimation(0, dt, true, 0);
        const tourX = startX + 10 + Math.sin(titleTourTime * 0.16) * 14;
        const tourZ = startZ + 16 + Math.cos(titleTourTime * 0.12) * 6;
        const minTourY = sampleHeight(tourX, tourZ) + 6.5;
        _camGoal.set(tourX, Math.max(minTourY, startY + 10.5 + Math.sin(titleTourTime * 0.18) * 2.0), tourZ);
        _lookGoal.set(-2, 26, -78);
        camera.position.lerp(_camGoal, 1 - Math.exp(-2.8 * dt));
        _curLook.lerp(_lookGoal, 1 - Math.exp(-2.8 * dt));
        camera.lookAt(_curLook);
      }

      // Keep sky dome centered on camera
      skyDome.position.copy(camera.position);
      _targetPos.set(playerX, playerY, playerZ);
    }

    renderer.render(scene, camera);

    if (now - lastHudEmit > 160) {
      lastHudEmit = now;
      onTelemetry({
        x: playerX,
        y: playerY,
        z: playerZ,
        yaw: camYaw,
        speed,
        biome: classifyBiome(playerX, playerZ, playerY),
        hour: currentHour,
        weather: currentWeather,
        isGrounded,
      });
    }

    if (isSoftwareGl) afterDraw(tick);
    else frameId = requestAnimationFrame(tick);
  };

  if (!isSoftwareGl) {
    renderer.compile(scene, camera);
  }
  tick();

  return {
    setWeather: (mode) => {
      currentWeather = mode;
      applyAtmosphere();
    },
    setHour: (h) => {
      currentHour = ((h % 24) + 24) % 24;
      applyAtmosphere();
    },
    setAutoCycle: (enabled) => {
      autoCycle = enabled;
    },
    setGameState: (state) => {
      const prev = gameState;
      gameState = state;
      if (state === 'playing') {
        keys.clear();
        jumpQueued = false;
        if (prev === 'title') {
          const backX = playerX - Math.sin(camYaw) * Math.cos(camPitch) * camDist;
          const backZ = playerZ - Math.cos(camYaw) * Math.cos(camPitch) * camDist;
          const backY = Math.max(sampleHeight(backX, backZ) + 1.5, playerY + 1.85 + Math.sin(camPitch) * camDist);
          camera.position.set(backX, backY, backZ);
          _curLook.set(playerX, playerY + 1.65, playerZ);
          camera.lookAt(_curLook);
        }
      }
    },
    setTouchInput: (mx, my, sprint) => {
      touchMoveX = mx;
      touchMoveY = my;
      touchSprint = sprint;
    },
    triggerJump: () => {
      if (gameState === 'playing') jumpQueued = true;
    },
    teleportTo: (id) => {
      const lm = LANDMARKS[id];
      playerX = lm.x;
      playerZ = lm.z;
      playerY = Math.max(WATER_LEVEL - 0.2, sampleHeight(lm.x, lm.z));
      playerVy = 0;
      isGrounded = true;
      playerYaw = lm.yaw;
      camYaw = lm.yaw;
      player.root.position.set(playerX, playerY, playerZ);
      player.root.rotation.y = playerYaw;
      const backX = playerX - Math.sin(camYaw) * Math.cos(camPitch) * camDist;
      const backZ = playerZ - Math.cos(camYaw) * Math.cos(camPitch) * camDist;
      const backY = Math.max(sampleHeight(backX, backZ) + 1.5, playerY + 1.85 + Math.sin(camPitch) * camDist);
      camera.position.set(backX, backY, backZ);
      _curLook.set(playerX, playerY + 1.65, playerZ);
      camera.lookAt(_curLook);
    },
    resetPlayer: () => {
      const lm = LANDMARKS.vista;
      playerX = lm.x;
      playerZ = lm.z;
      playerY = sampleHeight(lm.x, lm.z);
      playerVy = 0;
      isGrounded = true;
      speed = 0;
      playerYaw = lm.yaw;
      camYaw = lm.yaw;
      camPitch = -0.04;
      currentHour = 10.2;
      currentWeather = 'clear';
      autoCycle = false;
      applyAtmosphere();
    },
    getMapData: () => ({ trees: mapTrees, rocks: mapRocks }),
    dispose: () => {
      disposed = true;
      cancelAnimationFrame(frameId);
      clearTimeout(frameId);
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      window.removeEventListener('blur', onBlur);
      renderer.domElement.removeEventListener('pointerdown', onPtrDown);
      window.removeEventListener('pointermove', onPtrMove);
      window.removeEventListener('pointerup', onPtrUp);
      renderer.domElement.removeEventListener('wheel', onWheel);
      window.removeEventListener('resize', onResize);
      player.dispose();
      textures.dispose();
      terrainGeo.dispose();
      terrainMat.dispose();
      skirtGeo.dispose();
      skirtMat.dispose();
      lakeGeo.dispose();
      riverGeo.dispose();
      waterMat.dispose();
      wfGeo.dispose();
      wfMat.dispose();
      wfTex.dispose();
      skyMat.dispose();
      precipGeo.dispose();
      precipMat.dispose();
      renderer.dispose();
      if (renderer.domElement.parentNode === container) {
        container.removeChild(renderer.domElement);
      }
    },
  };
}
