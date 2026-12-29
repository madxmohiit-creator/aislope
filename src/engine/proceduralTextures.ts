import * as THREE from 'three';

export interface ProceduralTextureSet {
  terrainBump: THREE.CanvasTexture;
  rockBump: THREE.CanvasTexture;
  contactShadow: THREE.CanvasTexture;
  mistParticle: THREE.CanvasTexture;
  dispose: () => void;
}

function makeCanvas(size: number): [HTMLCanvasElement, CanvasRenderingContext2D] {
  const c = document.createElement('canvas');
  c.width = size;
  c.height = size;
  const ctx = c.getContext('2d')!;
  return [c, ctx];
}

export function createProceduralTextures(maxAnisotropy: number): ProceduralTextureSet {
  // 1. Tileable organic terrain micro-grain bump texture
  const [tbCanvas, tbCtx] = makeCanvas(256);
  const tbData = tbCtx.createImageData(256, 256);
  for (let i = 0; i < 256 * 256; i++) {
    const x = i % 256;
    const y = Math.floor(i / 256);
    const wave =
      Math.sin(x * 0.14) * Math.cos(y * 0.14) * 26 +
      Math.sin((x + y) * 0.31) * 18;
    const grain = ((Math.sin(x * 12.9898 + y * 78.233) * 43758.5453) % 1) * 44;
    const v = Math.max(0, Math.min(255, Math.round(128 + wave + grain)));
    tbData.data[i * 4] = v;
    tbData.data[i * 4 + 1] = v;
    tbData.data[i * 4 + 2] = v;
    tbData.data[i * 4 + 3] = 255;
  }
  tbCtx.putImageData(tbData, 0, 0);
  const terrainBump = new THREE.CanvasTexture(tbCanvas);
  terrainBump.wrapS = THREE.RepeatWrapping;
  terrainBump.wrapT = THREE.RepeatWrapping;
  terrainBump.repeat.set(36, 36);
  terrainBump.anisotropy = maxAnisotropy;

  // 2. Stratified rock bump texture
  const [rbCanvas, rbCtx] = makeCanvas(128);
  const rbData = rbCtx.createImageData(128, 128);
  for (let y = 0; y < 128; y++) {
    for (let x = 0; x < 128; x++) {
      const idx = (y * 128 + x) * 4;
      const strata = Math.sin(y * 0.36 + Math.sin(x * 0.08) * 1.4) * 48;
      const speckle = (((Math.sin(x * 19.7 + y * 53.1) * 12345.67) % 1) - 0.5) * 38;
      const v = Math.max(0, Math.min(255, Math.round(128 + strata + speckle)));
      rbData.data[idx] = v;
      rbData.data[idx + 1] = v;
      rbData.data[idx + 2] = v;
      rbData.data[idx + 3] = 255;
    }
  }
  rbCtx.putImageData(rbData, 0, 0);
  const rockBump = new THREE.CanvasTexture(rbCanvas);
  rockBump.wrapS = THREE.RepeatWrapping;
  rockBump.wrapT = THREE.RepeatWrapping;
  rockBump.repeat.set(4, 4);
  rockBump.anisotropy = maxAnisotropy;

  // 3. Soft radial contact shadow disc
  const [csCanvas, csCtx] = makeCanvas(128);
  const csGrad = csCtx.createRadialGradient(64, 64, 8, 64, 64, 62);
  csGrad.addColorStop(0, 'rgba(8, 12, 16, 0.72)');
  csGrad.addColorStop(0.55, 'rgba(8, 12, 16, 0.28)');
  csGrad.addColorStop(1, 'rgba(8, 12, 16, 0.0)');
  csCtx.fillStyle = csGrad;
  csCtx.fillRect(0, 0, 128, 128);
  const contactShadow = new THREE.CanvasTexture(csCanvas);
  contactShadow.colorSpace = THREE.SRGBColorSpace;

  // 4. Soft mist puff texture for waterfall spray
  const [mCanvas, mCtx] = makeCanvas(64);
  const mGrad = mCtx.createRadialGradient(32, 32, 2, 32, 32, 30);
  mGrad.addColorStop(0, 'rgba(235, 245, 252, 0.85)');
  mGrad.addColorStop(0.5, 'rgba(215, 232, 245, 0.35)');
  mGrad.addColorStop(1, 'rgba(200, 224, 242, 0.0)');
  mCtx.fillStyle = mGrad;
  mCtx.fillRect(0, 0, 64, 64);
  const mistParticle = new THREE.CanvasTexture(mCanvas);
  mistParticle.colorSpace = THREE.SRGBColorSpace;

  return {
    terrainBump,
    rockBump,
    contactShadow,
    mistParticle,
    dispose: () => {
      terrainBump.dispose();
      rockBump.dispose();
      contactShadow.dispose();
      mistParticle.dispose();
    },
  };
}
