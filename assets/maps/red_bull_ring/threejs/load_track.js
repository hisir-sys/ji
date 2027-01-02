// Loads the Red Bull Ring map into a Three.js scene. Not yet tested in a browser.
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { DRACOLoader } from 'three/addons/loaders/DRACOLoader.js';
import { RGBELoader } from 'three/addons/loaders/RGBELoader.js';

export async function loadTrack(scene, base = './') {
  const draco = new DRACOLoader().setDecoderPath('https://www.gstatic.com/draco/v1/decoders/'); // unpacks compressed meshes
  const gltf = new GLTFLoader().setDRACOLoader(draco);
  const parts = {};
  for (const name of ['track', 'scenery', 'foliage']) {   // three files = three chunks
    parts[name] = (await gltf.loadAsync(`${base}${name}.glb`)).scene;
    scene.add(parts[name]);
  }
  const sky = await new RGBELoader().loadAsync(`${base}sky.hdr`); // sky photo that also lights the world
  sky.mapping = THREE.EquirectangularReflectionMapping;
  scene.environment = scene.background = sky;
  const manifest = await (await fetch(`${base}../track_manifest.json`)).json(); // centreline, racing line, pit boxes
  return { parts, manifest };
}
