import * as THREE from 'three';

export interface PlayerRig {
  root: THREE.Group;
  body: THREE.Group;
  leftLeg: THREE.Group;
  rightLeg: THREE.Group;
  leftArm: THREE.Group;
  rightArm: THREE.Group;
  head: THREE.Group;
  contactShadow: THREE.Mesh;
  updateAnimation: (speed: number, dt: number, isGrounded: boolean, distancePhase: number) => void;
  dispose: () => void;
}

/**
 * Articulated human-proportioned (1.8 m tall) alpine explorer built from
 * distinct PBR parts (boots, legs, expedition coat, leather pack, scarf, head, hat)
 * pivoted flush at bottom-center (y = 0 at boot soles).
 */
export function createPlayerRig(contactShadowTexture: THREE.Texture): PlayerRig {
  const root = new THREE.Group();
  const body = new THREE.Group();
  root.add(body);

  const jacketMat = new THREE.MeshStandardMaterial({ color: 0x8f452d, roughness: 0.78, metalness: 0.04 });
  const vestMat = new THREE.MeshStandardMaterial({ color: 0x363b3e, roughness: 0.85, metalness: 0.06 });
  const pantsMat = new THREE.MeshStandardMaterial({ color: 0x2c343d, roughness: 0.88, metalness: 0.02 });
  const bootMat = new THREE.MeshStandardMaterial({ color: 0x332419, roughness: 0.62, metalness: 0.1 });
  const skinMat = new THREE.MeshStandardMaterial({ color: 0xd9b394, roughness: 0.72, metalness: 0.0 });
  const packMat = new THREE.MeshStandardMaterial({ color: 0x5c5338, roughness: 0.86, metalness: 0.05 });
  const strapMat = new THREE.MeshStandardMaterial({ color: 0x2c2119, roughness: 0.55, metalness: 0.12 });
  const scarfMat = new THREE.MeshStandardMaterial({ color: 0x3b5848, roughness: 0.9, metalness: 0.0 });
  const shadowMat = new THREE.MeshBasicMaterial({
    map: contactShadowTexture,
    transparent: true,
    opacity: 0.55,
    depthWrite: false,
  });

  // 1. Soft contact shadow disc on ground beneath boots
  const shadowGeo = new THREE.CircleGeometry(0.68, 20);
  shadowGeo.rotateX(-Math.PI / 2);
  const contactShadow = new THREE.Mesh(shadowGeo, shadowMat);
  contactShadow.position.y = 0.025;
  root.add(contactShadow);

  // 2. Articulated legs pivoted at hip (y = 0.88)
  const legGeo = new THREE.CylinderGeometry(0.085, 0.072, 0.72, 8);
  const bootGeo = new THREE.BoxGeometry(0.14, 0.14, 0.25);

  const buildLeg = (xOffset: number): THREE.Group => {
    const pivot = new THREE.Group();
    pivot.position.set(xOffset, 0.86, 0);
    const legMesh = new THREE.Mesh(legGeo, pantsMat);
    legMesh.position.y = -0.36;
    legMesh.castShadow = true;
    pivot.add(legMesh);

    const boot = new THREE.Mesh(bootGeo, bootMat);
    boot.position.set(0, -0.79, 0.05);
    boot.castShadow = true;
    pivot.add(boot);
    return pivot;
  };

  const leftLeg = buildLeg(-0.125);
  const rightLeg = buildLeg(0.125);
  body.add(leftLeg, rightLeg);

  // 3. Torso (hips + weathered jacket + canvas backpack)
  const torsoGeo = new THREE.BoxGeometry(0.46, 0.56, 0.26);
  const torso = new THREE.Mesh(torsoGeo, jacketMat);
  torso.position.y = 1.15;
  torso.castShadow = true;
  body.add(torso);

  const beltGeo = new THREE.BoxGeometry(0.48, 0.08, 0.28);
  const belt = new THREE.Mesh(beltGeo, strapMat);
  belt.position.y = 0.89;
  body.add(belt);

  const vestGeo = new THREE.BoxGeometry(0.42, 0.38, 0.28);
  const vest = new THREE.Mesh(vestGeo, vestMat);
  vest.position.y = 1.18;
  body.add(vest);

  const packGeo = new THREE.BoxGeometry(0.36, 0.48, 0.22);
  const pack = new THREE.Mesh(packGeo, packMat);
  pack.position.set(0, 1.21, -0.22);
  pack.castShadow = true;
  body.add(pack);

  const bedrollGeo = new THREE.CylinderGeometry(0.085, 0.085, 0.42, 10);
  bedrollGeo.rotateZ(Math.PI / 2);
  const bedroll = new THREE.Mesh(bedrollGeo, scarfMat);
  bedroll.position.set(0, 1.49, -0.22);
  body.add(bedroll);

  // 4. Articulated arms pivoted at shoulder (y = 1.38)
  const armGeo = new THREE.CylinderGeometry(0.068, 0.056, 0.56, 8);
  const handGeo = new THREE.SphereGeometry(0.055, 8, 8);

  const buildArm = (xOffset: number): THREE.Group => {
    const pivot = new THREE.Group();
    pivot.position.set(xOffset, 1.38, 0);
    const arm = new THREE.Mesh(armGeo, jacketMat);
    arm.position.y = -0.28;
    arm.castShadow = true;
    pivot.add(arm);

    const hand = new THREE.Mesh(handGeo, skinMat);
    hand.position.y = -0.58;
    pivot.add(hand);
    return pivot;
  };

  const leftArm = buildArm(-0.29);
  const rightArm = buildArm(0.29);
  body.add(leftArm, rightArm);

  // 5. Scarf collar + Head + Wide-brim expedition hat (total height = 1.80 m)
  const head = new THREE.Group();
  head.position.set(0, 1.46, 0);

  const scarfGeo = new THREE.CylinderGeometry(0.14, 0.16, 0.1, 10);
  const scarf = new THREE.Mesh(scarfGeo, scarfMat);
  scarf.position.y = 0.01;
  head.add(scarf);

  const skullGeo = new THREE.SphereGeometry(0.135, 12, 10);
  const skull = new THREE.Mesh(skullGeo, skinMat);
  skull.position.y = 0.16;
  skull.castShadow = true;
  head.add(skull);

  const brimGeo = new THREE.CylinderGeometry(0.24, 0.25, 0.025, 14);
  const brim = new THREE.Mesh(brimGeo, bootMat);
  brim.position.y = 0.255;
  brim.castShadow = true;
  head.add(brim);

  const crownGeo = new THREE.CylinderGeometry(0.125, 0.145, 0.11, 12);
  const crown = new THREE.Mesh(crownGeo, bootMat);
  crown.position.y = 0.31;
  crown.castShadow = true;
  head.add(crown);

  body.add(head);

  let idleClock = 0;

  const updateAnimation = (speed: number, dt: number, isGrounded: boolean, distancePhase: number) => {
    idleClock += dt;
    const moveBlend = Math.min(1, speed / 4.2);

    if (isGrounded && moveBlend > 0.04) {
      const swing = Math.sin(distancePhase) * 0.62 * moveBlend;
      const oppSwing = Math.sin(distancePhase + Math.PI) * 0.56 * moveBlend;
      leftLeg.rotation.x = swing;
      rightLeg.rotation.x = oppSwing;
      leftArm.rotation.x = oppSwing * 0.8;
      rightArm.rotation.x = swing * 0.8;

      body.position.y = Math.abs(Math.sin(distancePhase)) * 0.065 * moveBlend;
      body.rotation.x = 0.08 * moveBlend;
      body.rotation.z = Math.sin(distancePhase) * 0.03 * moveBlend;
      head.rotation.y = Math.sin(distancePhase * 0.5) * 0.04;
    } else if (!isGrounded) {
      leftLeg.rotation.x = THREE.MathUtils.damp(leftLeg.rotation.x, 0.38, 8, dt);
      rightLeg.rotation.x = THREE.MathUtils.damp(rightLeg.rotation.x, -0.28, 8, dt);
      leftArm.rotation.x = THREE.MathUtils.damp(leftArm.rotation.x, -0.65, 8, dt);
      rightArm.rotation.x = THREE.MathUtils.damp(rightArm.rotation.x, -0.35, 8, dt);
      body.rotation.x = THREE.MathUtils.damp(body.rotation.x, 0.12, 8, dt);
    } else {
      // Subtle grounded breathing idle
      leftLeg.rotation.x = THREE.MathUtils.damp(leftLeg.rotation.x, 0, 10, dt);
      rightLeg.rotation.x = THREE.MathUtils.damp(rightLeg.rotation.x, 0, 10, dt);
      leftArm.rotation.x = THREE.MathUtils.damp(leftArm.rotation.x, Math.sin(idleClock * 1.4) * 0.03, 10, dt);
      rightArm.rotation.x = THREE.MathUtils.damp(rightArm.rotation.x, -Math.sin(idleClock * 1.4) * 0.03, 10, dt);
      body.position.y = THREE.MathUtils.damp(body.position.y, Math.sin(idleClock * 1.8) * 0.015, 8, dt);
      body.rotation.x = THREE.MathUtils.damp(body.rotation.x, 0, 10, dt);
      body.rotation.z = THREE.MathUtils.damp(body.rotation.z, 0, 10, dt);
      head.rotation.y = Math.sin(idleClock * 0.55) * 0.08;
    }
  };

  const dispose = () => {
    root.traverse((obj) => {
      if (obj instanceof THREE.Mesh) {
        obj.geometry.dispose();
        if (Array.isArray(obj.material)) obj.material.forEach((m) => m.dispose());
        else obj.material.dispose();
      }
    });
  };

  return {
    root,
    body,
    leftLeg,
    rightLeg,
    leftArm,
    rightArm,
    head,
    contactShadow,
    updateAnimation,
    dispose,
  };
}
