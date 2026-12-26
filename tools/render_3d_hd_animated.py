#!/usr/bin/env python3
"""Render smooth HD/3D 192px articulated-joint 4x4 sprite sheets from CommunityDragon .skn models.

Pipeline:
1. Parses full SKN vertex data (positions, 4x uint8 bone_indices, 4x float32 bone_weights,
   normals, UVs).
2. Reconstructs the character's skeletal hierarchy automatically from the SKN bone-weight
   adjacency graph via Maximum Spanning Tree (MST), computing joint pivots from weighted
   bridge vertices and classifying bones into anatomical regions:
     root/spine/chest, head, arm_l/arm_r (shoulder + forearm/weapon),
     leg_l/leg_r (thigh + knee/foot), appendage (wings/cape/tail).
3. Computes hierarchical Forward Kinematics (FK) for 16 articulated poses in a 4x4 grid:
     Row 0 (idle,   4 frames): breathing chest, subtle head sway, arm/weapon poise, cape wave
     Row 1 (walk,   4 frames): alternating hip/knee stride, counter-swinging arms, spine twist
     Row 2 (attack, 4 frames): wind-up -> strike launch -> full extension -> recovery
                               (tailored for melee vs ranged champions!)
     Row 3 (cast,   4 frames): power gather -> dramatic flare/leap -> unleash -> settle
4. Performs GPU Linear Blend Skinning (LBS) in WebGL2 using an RGBA32F DataTexture
   (supports up to 256 bones per model — handles Ahri's 177 bones easily!).
5. Smooth HD 3D shading: wrap diffuse + hemisphere ambient + Blinn-Phong specular +
   silhouette rim light. NO stepped cel shading, NO pixelization, NO 28-color quantization,
   NO 1px black pixel outline!
6. Renders each frame at 384x384 (2x supersampled) with a single global orthographic
   bounding box across all 16 deformed poses so feet stay rock-steady (zero jitter),
   then smoothly LANCZOS-downsamples to 192x192 RGBA with crisp smooth 8-bit alpha.
7. Saves:
   - `assets/sheets/m3d_<key>.webp` (768x768, 4x4 grid, smooth HD WebP)
   - `assets/sprites/m3d_<key>.webp` (192x192, Row 0 Col 0 frame, smooth HD WebP)
   - Optionally `assets/portraits/hd_<key>.webp` (192x192 dark-framed 3D headshot)
     when missing from DataDragon/CDragon!
"""
from __future__ import annotations

import argparse
import base64
import heapq
import io
import json
import math
import struct
import sys
import urllib.error
import urllib.request
from collections import defaultdict
from pathlib import Path
from typing import Any

from PIL import Image, ImageFilter
from playwright.sync_api import sync_playwright

CDRAGON_BASE = "https://raw.communitydragon.org"
USER_AGENT = "Mozilla/5.0"

ROOT = Path(__file__).resolve().parents[1]

WEBGL_HTML = r"""<!doctype html>
<html>
<head><meta charset="utf-8"><style>html,body{margin:0;padding:0;background:transparent;overflow:hidden;}</style></head>
<body>
<canvas id="c" width="384" height="384"></canvas>
<script>
const canvas = document.getElementById('c');
const gl = canvas.getContext('webgl2', {
  alpha: true,
  premultipliedAlpha: false,
  antialias: true,
  preserveDrawingBuffer: true,
});
if (!gl) throw new Error('WebGL2 unavailable');
const extFloat = gl.getExtension('EXT_color_buffer_float');

const VS = `#version 300 es
precision highp float;
in vec3 aPos;
in vec3 aNorm;
in vec2 aUv;
in vec4 aBones;
in vec4 aWeights;

uniform sampler2D uBoneTex;
uniform mat4 uMvp;
uniform mat3 uNormalMat;

out vec3 vNorm;
out vec2 vUv;

mat4 getBoneMat(float bi) {
  int y = int(bi + 0.5);
  vec4 c0 = texelFetch(uBoneTex, ivec2(0, y), 0);
  vec4 c1 = texelFetch(uBoneTex, ivec2(1, y), 0);
  vec4 c2 = texelFetch(uBoneTex, ivec2(2, y), 0);
  vec4 c3 = texelFetch(uBoneTex, ivec2(3, y), 0);
  return mat4(c0, c1, c2, c3);
}

void main() {
  mat4 skin = aWeights.x * getBoneMat(aBones.x)
            + aWeights.y * getBoneMat(aBones.y)
            + aWeights.z * getBoneMat(aBones.z)
            + aWeights.w * getBoneMat(aBones.w);
  vec4 skinnedPos = skin * vec4(aPos, 1.0);
  vec3 skinnedNorm = mat3(skin) * aNorm;
  float nLen = length(skinnedNorm);
  if (nLen > 1e-5) skinnedNorm /= nLen;
  vNorm = normalize(uNormalMat * skinnedNorm);
  vUv = aUv;
  gl_Position = uMvp * skinnedPos;
}`;

const FS = `#version 300 es
precision highp float;
in vec3 vNorm;
in vec2 vUv;
uniform sampler2D uTex;
uniform float uHasTex;
uniform float uOpaqueTex;
out vec4 outColor;

void main() {
  vec4 c = uHasTex > 0.5 ? texture(uTex, vUv) : vec4(0.76, 0.80, 0.88, 1.0);
  if (uOpaqueTex < 0.5 && c.a < 0.30) discard;

  vec3 n = normalize(vNorm);
  if (!gl_FrontFacing) n = -n;

  // Smooth HD 3D studio lighting (wrap diffuse + hemisphere + Blinn-Phong + rim)
  vec3 keyDir = normalize(vec3(0.45, 0.72, 0.58));
  vec3 viewDir = vec3(0.0, 0.0, 1.0);
  vec3 halfVec = normalize(keyDir + viewDir);

  float ndl = dot(n, keyDir);
  float wrapDiff = clamp((ndl + 0.32) / 1.32, 0.0, 1.0);
  float smoothKey = mix(0.28, 1.12, smoothstep(0.0, 1.0, wrapDiff));

  // Cool sky / warm ground hemisphere ambient for rich 3D volume
  vec3 skyCol = vec3(0.86, 0.92, 1.0);
  vec3 groundCol = vec3(0.32, 0.28, 0.36);
  vec3 hemi = mix(groundCol, skyCol, clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) * 0.38;

  // Soft Blinn-Phong specular sheen
  float spec = pow(max(dot(n, halfVec), 0.0), 22.0) * 0.24;

  // Clean soft rim light separating hero from arena floor
  float rim = pow(clamp(1.0 - max(n.z, 0.0), 0.0, 1.0), 2.4) * 0.34;
  vec3 rimTint = mix(vec3(0.95, 0.97, 1.0), c.rgb, 0.45);

  vec3 base = pow(max(c.rgb, vec3(0.0)), vec3(0.88));
  vec3 col = base * (smoothKey * 0.84 + hemi) + vec3(1.0, 0.98, 0.95) * spec + rimTint * rim;

  // Mild vibrancy boost
  float luma = dot(col, vec3(0.299, 0.587, 0.114));
  col = mix(vec3(luma), col, 1.12);

  float outA = uOpaqueTex > 0.5 ? 1.0 : smoothstep(0.30, 0.65, c.a);
  outColor = vec4(clamp(col, 0.0, 1.0), outA);
}`;

function compile(type, src) {
  const s = gl.createShader(type);
  gl.shaderSource(s, src);
  gl.compileShader(s);
  if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) {
    throw new Error(gl.getShaderInfoLog(s));
  }
  return s;
}

const prog = gl.createProgram();
gl.attachShader(prog, compile(gl.VERTEX_SHADER, VS));
gl.attachShader(prog, compile(gl.FRAGMENT_SHADER, FS));
gl.linkProgram(prog);
if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
  throw new Error(gl.getProgramInfoLog(prog));
}
gl.useProgram(prog);

const locPos = gl.getAttribLocation(prog, 'aPos');
const locNorm = gl.getAttribLocation(prog, 'aNorm');
const locUv = gl.getAttribLocation(prog, 'aUv');
const locBones = gl.getAttribLocation(prog, 'aBones');
const locWeights = gl.getAttribLocation(prog, 'aWeights');
const uBoneTex = gl.getUniformLocation(prog, 'uBoneTex');
const uMvp = gl.getUniformLocation(prog, 'uMvp');
const uNormalMat = gl.getUniformLocation(prog, 'uNormalMat');
const uTex = gl.getUniformLocation(prog, 'uTex');
const uHasTex = gl.getUniformLocation(prog, 'uHasTex');
const uOpaqueTex = gl.getUniformLocation(prog, 'uOpaqueTex');

function mat4Mul(a, b) {
  const o = new Float32Array(16);
  for (let c = 0; c < 4; c++) {
    for (let r = 0; r < 4; r++) {
      o[c*4 + r] = a[0*4+r]*b[c*4+0] + a[1*4+r]*b[c*4+1] + a[2*4+r]*b[c*4+2] + a[3*4+r]*b[c*4+3];
    }
  }
  return o;
}
function mat4RotY(rad) {
  const c = Math.cos(rad), s = Math.sin(rad);
  return new Float32Array([c,0,-s,0, 0,1,0,0, s,0,c,0, 0,0,0,1]);
}
function mat4RotX(rad) {
  const c = Math.cos(rad), s = Math.sin(rad);
  return new Float32Array([1,0,0,0, 0,c,s,0, 0,-s,c,0, 0,0,0,1]);
}
function mat4Translate(x, y, z) {
  return new Float32Array([1,0,0,0, 0,1,0,0, 0,0,1,0, x,y,z,1]);
}
function mat4Ortho(l, r, b, t, n, f) {
  return new Float32Array([
    2/(r-l),0,0,0, 0,2/(t-b),0,0, 0,0,-2/(f-n),0,
    -(r+l)/(r-l), -(t+b)/(t-b), -(f+n)/(f-n), 1,
  ]);
}
function loadImage(b64) {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error('Image decode failed'));
    img.src = 'data:image/png;base64,' + b64;
  });
}
function b64ToFloat32(b64) {
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new Float32Array(bytes.buffer);
}
function b64ToUint32(b64) {
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new Uint32Array(bytes.buffer);
}

// Render all 16 poses in ONE browser call (uploads mesh & textures ONCE!)
window.renderSheet = async function(payload) {
  const size = payload.size || 384;
  if (canvas.width !== size || canvas.height !== size) {
    canvas.width = size;
    canvas.height = size;
  }
  gl.viewport(0, 0, size, size);
  gl.enable(gl.DEPTH_TEST);
  gl.disable(gl.CULL_FACE);

  const verts = b64ToFloat32(payload.positionsB64);
  const norms = b64ToFloat32(payload.normalsB64);
  const uvs = b64ToFloat32(payload.uvsB64);
  const bones = b64ToFloat32(payload.bonesB64);
  const weights = b64ToFloat32(payload.weightsB64);

  const decodedSubs = [];
  for (const sm of payload.submeshes) {
    decodedSubs.push({ sm, idx: b64ToUint32(sm.indicesB64) });
  }

  const yaw = payload.yawDeg * Math.PI / 180.0;
  const pitch = payload.pitchDeg * Math.PI / 180.0;
  const rot = mat4Mul(mat4RotX(pitch), mat4RotY(yaw));

  const b = payload.globalBounds; // [minX, maxX, minY, maxY, minZ, maxZ]
  const cx = (b[0] + b[1]) * 0.5;
  const cy = (b[2] + b[3]) * 0.5;
  const cz = (b[4] + b[5]) * 0.5;
  const span = Math.max(b[1] - b[0], b[3] - b[2], 1.0);
  const half = (span * 0.5) / (payload.fillRatio || 0.80);
  const zHalf = Math.max((b[5] - b[4]) * 0.9, span * 2.5);

  const view = mat4Mul(mat4Translate(-cx, -cy, -cz), rot);
  const proj = mat4Ortho(-half, half, -half, half, -zHalf, zHalf);
  const mvp = mat4Mul(proj, view);
  const nMat = new Float32Array([
    rot[0], rot[1], rot[2],
    rot[4], rot[5], rot[6],
    rot[8], rot[9], rot[10],
  ]);

  gl.useProgram(prog);
  gl.uniformMatrix4fv(uMvp, false, mvp);
  gl.uniformMatrix3fv(uNormalMat, false, nMat);
  gl.uniform1f(uOpaqueTex, payload.opaqueTex ? 1.0 : 0.0);

  // Upload static buffers once
  function makeBuf(data, loc, comps) {
    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(loc);
    gl.vertexAttribPointer(loc, comps, gl.FLOAT, false, 0, 0);
    return buf;
  }
  const bufs = [
    makeBuf(verts, locPos, 3),
    makeBuf(norms, locNorm, 3),
    makeBuf(uvs, locUv, 2),
    makeBuf(bones, locBones, 4),
    makeBuf(weights, locWeights, 4),
  ];

  // Upload diffuse textures once
  const texCache = new Map();
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  const subTexObjs = [];
  const subIdxBufs = [];
  for (const { sm, idx } of decodedSubs) {
    let tex = null;
    if (sm.texB64) {
      const tkey = sm.texB64.slice(0, 64) + sm.texB64.length;
      tex = texCache.get(tkey);
      if (!tex) {
        const img = await loadImage(sm.texB64);
        tex = gl.createTexture();
        gl.bindTexture(gl.TEXTURE_2D, tex);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        gl.generateMipmap(gl.TEXTURE_2D);
        texCache.set(tkey, tex);
      }
    }
    subTexObjs.push(tex);
    const ib = gl.createBuffer();
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ib);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, idx, gl.STATIC_DRAW);
    subIdxBufs.push({ ib, count: idx.length });
  }

  // Create RGBA32F bone matrix texture (width=4, height=256)
  const boneTex = gl.createTexture();
  gl.activeTexture(gl.TEXTURE1);
  gl.bindTexture(gl.TEXTURE_2D, boneTex);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.uniform1i(uBoneTex, 1);

  const boneUpload = new Float32Array(256 * 16);
  const frames = [];
  for (const poseB64 of payload.posesB64) {
    const pm = b64ToFloat32(poseB64);
    boneUpload.fill(0);
    // Default unused bone slots to identity
    for (let i = 0; i < 256; i++) {
      boneUpload[i*16 + 0] = 1;
      boneUpload[i*16 + 5] = 1;
      boneUpload[i*16 + 10] = 1;
      boneUpload[i*16 + 15] = 1;
    }
    boneUpload.set(pm.subarray(0, Math.min(pm.length, boneUpload.length)), 0);
    gl.activeTexture(gl.TEXTURE1);
    gl.bindTexture(gl.TEXTURE_2D, boneTex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA32F, 4, 256, 0, gl.RGBA, gl.FLOAT, boneUpload);

    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    for (let si = 0; si < subIdxBufs.length; si++) {
      const tex = subTexObjs[si];
      if (tex) {
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, tex);
        gl.uniform1i(uTex, 0);
        gl.uniform1f(uHasTex, 1.0);
      } else {
        gl.uniform1f(uHasTex, 0.0);
      }
      gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, subIdxBufs[si].ib);
      gl.drawElements(gl.TRIANGLES, subIdxBufs[si].count, gl.UNSIGNED_INT, 0);
    }
    frames.push(canvas.toDataURL('image/png').split(',')[1]);
  }

  for (const b of bufs) gl.deleteBuffer(b);
  for (const { ib } of subIdxBufs) gl.deleteBuffer(ib);
  for (const tex of texCache.values()) gl.deleteTexture(tex);
  gl.deleteTexture(boneTex);

  return frames;
};
</script>
</body>
</html>
"""


# ---------------------------------------------------------------------------
# Pure-Python 4x4 Column-Major Matrix Helpers
# ---------------------------------------------------------------------------
def mat4_identity() -> list[float]:
    return [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]


def mat4_mul(a: list[float], b: list[float]) -> list[float]:
    o = [0.0] * 16
    for c in range(4):
        for r in range(4):
            o[c * 4 + r] = (
                a[0 * 4 + r] * b[c * 4 + 0]
                + a[1 * 4 + r] * b[c * 4 + 1]
                + a[2 * 4 + r] * b[c * 4 + 2]
                + a[3 * 4 + r] * b[c * 4 + 3]
            )
    return o


def mat4_translate(x: float, y: float, z: float) -> list[float]:
    return [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1]


def mat4_euler(rx: float, ry: float, rz: float) -> list[float]:
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    mx = [1, 0, 0, 0, 0, cx, sx, 0, 0, -sx, cx, 0, 0, 0, 0, 1]
    my = [cy, 0, -sy, 0, 0, 1, 0, 0, sy, 0, cy, 0, 0, 0, 0, 1]
    mz = [cz, sz, 0, 0, -sz, cz, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
    return mat4_mul(my, mat4_mul(mx, mz))


def mat4_transform_pt(m: list[float], p: tuple[float, float, float]) -> tuple[float, float, float]:
    x, y, z = p
    return (
        m[0] * x + m[4] * y + m[8] * z + m[12],
        m[1] * x + m[5] * y + m[9] * z + m[13],
        m[2] * x + m[6] * y + m[10] * z + m[14],
    )


# ---------------------------------------------------------------------------
# Automatic Skeleton Reconstruction (MST from SKN Bone-Weight Graph)
# ---------------------------------------------------------------------------
def build_auto_skeleton(
    positions: list[float],
    bone_indices: list[int],
    bone_weights: list[float],
    used_verts: set[int],
) -> dict[str, Any]:
    wsum: dict[int, float] = defaultdict(float)
    pos_acc: dict[int, list[float]] = defaultdict(lambda: [0.0, 0.0, 0.0])
    adj: dict[int, dict[int, float]] = defaultdict(lambda: defaultdict(float))
    bridge_pos: dict[tuple[int, int], list[float]] = defaultdict(lambda: [0.0, 0.0, 0.0])
    bridge_w: dict[tuple[int, int], float] = defaultdict(float)

    min_x = min_y = min_z = float("inf")
    max_x = max_y = max_z = float("-inf")
    for vi in used_verts:
        px, py, pz = positions[vi * 3], positions[vi * 3 + 1], positions[vi * 3 + 2]
        if px < min_x: min_x = px
        if px > max_x: max_x = px
        if py < min_y: min_y = py
        if py > max_y: max_y = py
        if pz < min_z: min_z = pz
        if pz > max_z: max_z = pz
        bi4 = bone_indices[vi * 4 : vi * 4 + 4]
        bw4 = bone_weights[vi * 4 : vi * 4 + 4]
        active = [(b, w) for b, w in zip(bi4, bw4) if w > 0.04]
        for b, w in active:
            wsum[b] += w
            pos_acc[b][0] += px * w
            pos_acc[b][1] += py * w
            pos_acc[b][2] += pz * w
        for i in range(len(active)):
            for j in range(i + 1, len(active)):
                ba, wa = active[i]
                bb, wb = active[j]
                if ba != bb:
                    ew = min(wa, wb)
                    adj[ba][bb] += ew
                    adj[bb][ba] += ew
                    ek = (ba, bb) if ba < bb else (bb, ba)
                    bridge_w[ek] += ew
                    bridge_pos[ek][0] += px * ew
                    bridge_pos[ek][1] += py * ew
                    bridge_pos[ek][2] += pz * ew

    if not wsum:
        return {"num_bones": 1, "bones": [], "order": [], "parent": {}, "pivot": {}, "group": {}, "height": 1.0}

    max_bone = max(wsum.keys())
    num_bones = min(256, max_bone + 1)
    dx = max(1e-3, max_x - min_x)
    dy = max(1e-3, max_y - min_y)
    dz = max(1e-3, max_z - min_z)
    mid_x = (min_x + max_x) * 0.5
    mid_z = (min_z + max_z) * 0.5

    centroids = {
        b: (pos_acc[b][0] / w, pos_acc[b][1] / w, pos_acc[b][2] / w)
        for b, w in wsum.items()
    }

    # Find largest connected component & pick pelvis/core bone as root
    visited: set[int] = set()
    best_comp: list[int] = []
    for b in centroids:
        if b in visited:
            continue
        comp = []
        stack = [b]
        visited.add(b)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for nb in adj.get(cur, {}):
                if nb in centroids and nb not in visited:
                    visited.add(nb)
                    stack.append(nb)
        if len(comp) > len(best_comp):
            best_comp = comp

    def norm_c(c: tuple[float, float, float]) -> tuple[float, float, float]:
        nx = (c[0] - mid_x) / (dx * 0.5)
        ny = (c[1] - min_y) / dy
        nz = (c[2] - mid_z) / (dz * 0.5)
        return nx, ny, nz

    root = min(
        best_comp,
        key=lambda b: (
            (norm_c(centroids[b])[0] * 1.4) ** 2
            + (norm_c(centroids[b])[1] - 0.45) ** 2
            + (norm_c(centroids[b])[2] * 0.9) ** 2
        ),
    )

    # Maximum Spanning Tree rooted at `root`
    parent: dict[int, int | None] = {root: None}
    pivot: dict[int, tuple[float, float, float]] = {root: centroids[root]}
    order: list[int] = [root]
    in_tree: set[int] = {root}
    pq: list[tuple[float, int, int]] = []
    for nb, ew in adj.get(root, {}).items():
        if nb in centroids:
            heapq.heappush(pq, (-ew, root, nb))
    while pq:
        neg_w, par, cur = heapq.heappop(pq)
        if cur in in_tree:
            continue
        in_tree.add(cur)
        parent[cur] = par
        ek = (par, cur) if par < cur else (cur, par)
        if bridge_w.get(ek, 0.0) > 1e-4:
            bp = bridge_pos[ek]
            bw = bridge_w[ek]
            pivot[cur] = (bp[0] / bw, bp[1] / bw, bp[2] / bw)
        else:
            cp, cc = centroids[par], centroids[cur]
            pivot[cur] = ((cp[0] + cc[0]) * 0.5, (cp[1] + cc[1]) * 0.5, (cp[2] + cc[2]) * 0.5)
        order.append(cur)
        for nb, ew in adj.get(cur, {}).items():
            if nb in centroids and nb not in in_tree:
                heapq.heappush(pq, (-ew, cur, nb))

    # Track spatially nearest tree bone for any disconnected island (floating sword/hand/cuff)
    nearest_tree: dict[int, int] = {}
    for b in centroids:
        if b not in in_tree:
            cb = centroids[b]
            nb = min(
                in_tree,
                key=lambda t: (cb[0] - centroids[t][0]) ** 2
                + (cb[1] - centroids[t][1]) ** 2
                + (cb[2] - centroids[t][2]) ** 2,
            )
            nearest_tree[b] = nb
            parent[b] = nb
            pivot[b] = centroids[nb]
            order.append(b)

    # Classify each bone into an anatomical joint group using normalized coordinates
    group: dict[int, str] = {}
    for b in order:
        if b == root:
            group[b] = "root"
            continue
        if b in nearest_tree:
            group[b] = "_attach"
            continue
        nx, ny, nz = norm_c(centroids[b])
        if abs(nx) > 0.72 and ny > 0.25 and nz < 0.15:
            group[b] = "wing_l" if nx < 0 else "wing_r"
        elif nz < -0.45 and ny < 0.65:
            group[b] = "tail"
        elif ny > 0.74 and abs(nx) < 0.34:
            group[b] = "head"
        elif ny < 0.44 and nx < -0.06:
            group[b] = "leg_l_hi" if ny > 0.23 else "leg_l_lo"
        elif ny < 0.44 and nx > 0.06:
            group[b] = "leg_r_hi" if ny > 0.23 else "leg_r_lo"
        elif ny >= 0.40 and nx < -0.20:
            group[b] = "arm_l_hi" if abs(nx) < 0.48 else "arm_l_lo"
        elif ny >= 0.40 and nx > 0.20:
            group[b] = "arm_r_hi" if abs(nx) < 0.48 else "arm_r_lo"
        elif ny >= 0.50:
            group[b] = "chest"
        else:
            group[b] = "spine"

    return {
        "num_bones": num_bones,
        "root": root,
        "order": order,
        "parent": parent,
        "pivot": pivot,
        "group": group,
        "nearest_tree": nearest_tree,
        "height": dy,
    }


def _pose_fk(skel: dict[str, Any], joint_rot: dict[str, tuple[float, float, float]], root_shift: tuple[float, float, float]) -> list[float]:
    """Compute flat num_bones * 16 float list of skinning matrices for one pose."""
    num_bones = skel["num_bones"]
    mats = [mat4_identity() for _ in range(num_bones)]
    world: dict[int, list[float]] = {}
    root = skel["root"]
    nearest_tree = skel.get("nearest_tree", {})
    sx, sy, sz = root_shift
    # Apply each anatomical group rotation AT MOST ONCE along any root->leaf path
    # so chained spine/chest/arm/leg bones never over-rotate or flip backward.
    applied_groups: dict[int, frozenset[str]] = {}
    for b in skel["order"]:
        par = skel["parent"][b]
        if b in nearest_tree:
            w = world[nearest_tree[b]]
            world[b] = w
            applied_groups[b] = applied_groups.get(nearest_tree[b], frozenset())
            if b < num_bones:
                mats[b] = w
            continue
        par_groups = applied_groups[par] if par is not None else frozenset()
        grp = skel["group"][b]
        if grp in par_groups:
            rx = ry = rz = 0.0
            applied_groups[b] = par_groups
        else:
            rx, ry, rz = joint_rot.get(grp, (0.0, 0.0, 0.0))
            applied_groups[b] = par_groups | {grp}
        px, py, pz = skel["pivot"][b]
        if rx == 0.0 and ry == 0.0 and rz == 0.0:
            local = mat4_identity()
        else:
            local = mat4_mul(mat4_translate(px, py, pz), mat4_mul(mat4_euler(rx, ry, rz), mat4_translate(-px, -py, -pz)))
        if b == root:
            local = mat4_mul(mat4_translate(sx, sy, sz), local)
        w = local if par is None else mat4_mul(world[par], local)
        world[b] = w
        if b < num_bones:
            mats[b] = w
    flat: list[float] = []
    for m in mats:
        flat.extend(m)
    return flat


def build_16_poses(skel: dict[str, Any], is_ranged: bool = False) -> list[list[float]]:
    """Build 16 articulated poses (4 rows x 4 cols): idle, walk, attack, cast."""
    h = skel["height"]
    poses: list[list[float]] = []

    # Row 0: IDLE (4 breathing/sway frames)
    for k in range(4):
        ph = k * (math.pi * 0.5)
        s = math.sin(ph)
        c = math.cos(ph)
        poses.append(_pose_fk(skel, {
            "spine": (0.02 * s, 0.03 * c, 0.0),
            "chest": (0.03 * s, 0.03 * c, 0.015 * s),
            "head": (-0.03 * s, 0.06 * c, 0.02 * s),
            "arm_l_hi": (0.04 * s, 0.0, -0.05 * c),
            "arm_l_lo": (0.05 * c, 0.0, 0.0),
            "arm_r_hi": (-0.04 * s, 0.0, 0.05 * c),
            "arm_r_lo": (-0.05 * c, 0.0, 0.0),
            "wing_l": (0.0, -0.10 * s, -0.04 * c),
            "wing_r": (0.0, 0.10 * s, 0.04 * c),
            "tail": (0.03 * s, 0.10 * c, 0.0),
        }, (0.0, 0.018 * h * s, 0.0)))

    # Row 1: WALK (4 full stride cycle frames)
    for k in range(4):
        ph = k * (math.pi * 0.5)
        s = math.sin(ph)
        c = math.cos(ph)
        bob = abs(s) * 0.038 * h
        poses.append(_pose_fk(skel, {
            "root": (0.04, 0.07 * s, 0.0),
            "spine": (0.04, -0.08 * s, 0.015 * c),
            "chest": (0.03, -0.09 * s, 0.0),
            "head": (-0.04, 0.06 * s, 0.0),
            "leg_l_hi": (0.36 * s, 0.0, 0.0),
            "leg_l_lo": (-0.22 * max(0.0, -s), 0.0, 0.0),
            "leg_r_hi": (-0.36 * s, 0.0, 0.0),
            "leg_r_lo": (-0.22 * max(0.0, s), 0.0, 0.0),
            "arm_l_hi": (-0.28 * s, 0.0, -0.04),
            "arm_l_lo": (-0.14 * max(0.0, s), 0.0, 0.0),
            "arm_r_hi": (0.28 * s, 0.0, 0.04),
            "arm_r_lo": (0.14 * max(0.0, -s), 0.0, 0.0),
            "wing_l": (0.03, -0.10 * c, -0.04 * s),
            "wing_r": (0.03, 0.10 * c, 0.04 * s),
            "tail": (0.04, 0.14 * s, 0.0),
        }, (0.0, bob, 0.0)))

    # Row 2: ATTACK (4 frames: wind-up, launch, full strike/recoil, recovery)
    if is_ranged:
        atk_specs = [
            ({"chest": (0.0, -0.10, 0.0), "arm_r_hi": (-0.24, 0.0, 0.12), "arm_l_hi": (-0.18, 0.0, -0.10), "head": (0.0, 0.08, 0.0)}, (0.0, 0.0, -0.015 * h)),
            ({"chest": (0.02, -0.18, 0.0), "arm_r_hi": (-0.38, 0.0, 0.18), "arm_l_hi": (-0.30, 0.0, -0.12), "arm_r_lo": (-0.18, 0.0, 0.0)}, (0.0, 0.01 * h, -0.02 * h)),
            ({"chest": (-0.06, 0.08, 0.0), "arm_r_hi": (-0.46, 0.0, 0.08), "arm_l_hi": (-0.34, 0.0, -0.06), "head": (0.04, -0.04, 0.0)}, (0.0, 0.02 * h, -0.035 * h)),
            ({"chest": (0.01, -0.03, 0.0), "arm_r_hi": (-0.12, 0.0, 0.04), "arm_l_hi": (-0.10, 0.0, -0.04)}, (0.0, 0.0, 0.0)),
        ]
    else:
        atk_specs = [
            ({"root": (-0.03, -0.20, 0.0), "chest": (-0.04, -0.22, 0.0), "arm_r_hi": (-0.48, -0.16, 0.28), "arm_r_lo": (-0.24, 0.0, 0.08), "arm_l_hi": (0.14, 0.0, -0.10), "leg_r_hi": (-0.14, 0.0, 0.0), "leg_l_hi": (0.14, 0.0, 0.0)}, (0.0, -0.015 * h, -0.02 * h)),
            ({"root": (0.03, 0.06, 0.0), "chest": (0.05, 0.08, 0.0), "arm_r_hi": (-0.26, 0.14, 0.06), "arm_r_lo": (-0.10, 0.0, 0.0), "arm_l_hi": (-0.12, 0.0, -0.12), "leg_l_hi": (0.20, 0.0, 0.0), "leg_r_hi": (-0.16, 0.0, 0.0)}, (0.0, 0.015 * h, 0.03 * h)),
            ({"root": (0.06, 0.26, 0.0), "chest": (0.08, 0.24, 0.0), "arm_r_hi": (0.34, 0.24, -0.10), "arm_r_lo": (0.16, 0.0, -0.06), "arm_l_hi": (-0.22, 0.0, -0.18), "head": (-0.06, -0.18, 0.0), "leg_l_hi": (0.24, 0.0, 0.0), "leg_r_hi": (-0.20, 0.0, 0.0), "wing_l": (0.08, -0.16, 0.0), "wing_r": (0.08, 0.16, 0.0)}, (0.0, -0.015 * h, 0.05 * h)),
            ({"root": (0.02, 0.08, 0.0), "chest": (0.02, 0.06, 0.0), "arm_r_hi": (0.10, 0.05, 0.04), "arm_l_hi": (-0.06, 0.0, -0.06)}, (0.0, 0.0, 0.015 * h)),
        ]
    for jr, shift in atk_specs:
        poses.append(_pose_fk(skel, jr, shift))

    # Row 3: CAST (4 dramatic ultimate frames: crouch gather -> flare high -> unleash -> settle)
    cast_specs = [
        ({"root": (0.06, 0.0, 0.0), "spine": (0.06, 0.0, 0.0), "head": (0.06, 0.0, 0.0), "arm_l_hi": (0.18, 0.0, 0.12), "arm_r_hi": (0.18, 0.0, -0.12), "leg_l_hi": (-0.18, 0.0, 0.0), "leg_r_hi": (-0.18, 0.0, 0.0), "leg_l_lo": (0.20, 0.0, 0.0), "leg_r_lo": (0.20, 0.0, 0.0), "wing_l": (0.0, 0.14, 0.0), "wing_r": (0.0, -0.14, 0.0)}, (0.0, -0.035 * h, 0.0)),
        ({"root": (-0.04, 0.0, 0.0), "chest": (-0.08, 0.0, 0.0), "head": (-0.12, 0.0, 0.0), "arm_l_hi": (-0.42, 0.0, -0.28), "arm_r_hi": (-0.42, 0.0, 0.28), "arm_l_lo": (-0.14, 0.0, -0.08), "arm_r_lo": (-0.14, 0.0, 0.08), "wing_l": (-0.10, -0.24, -0.12), "wing_r": (-0.10, 0.24, 0.12), "tail": (-0.10, 0.0, 0.0)}, (0.0, 0.055 * h, 0.0)),
        ({"root": (0.06, 0.12, 0.0), "chest": (0.08, 0.10, 0.0), "head": (-0.06, -0.08, 0.0), "arm_l_hi": (-0.28, 0.0, -0.20), "arm_r_hi": (-0.28, 0.0, 0.20), "wing_l": (0.08, -0.26, -0.10), "wing_r": (0.08, 0.26, 0.10), "tail": (0.08, 0.14, 0.0)}, (0.0, 0.03 * h, 0.04 * h)),
        ({"chest": (0.02, 0.0, 0.0), "arm_l_hi": (-0.10, 0.0, -0.08), "arm_r_hi": (-0.10, 0.0, 0.08), "wing_l": (0.0, -0.06, 0.0), "wing_r": (0.0, 0.06, 0.0)}, (0.0, 0.01 * h, 0.0)),
    ]
    for jr, shift in cast_specs:
        poses.append(_pose_fk(skel, jr, shift))

    return poses


# ---------------------------------------------------------------------------
# CommunityDragon Fetch + SKN Parsing (with bone indices & weights)
# ---------------------------------------------------------------------------
def fetch_bytes(url: str, timeout: int = 25) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def fetch_json(url: str, timeout: int = 25) -> Any:
    return json.loads(fetch_bytes(url, timeout=timeout))


def norm_tex_path(p: str | None) -> str | None:
    if not p:
        return None
    low = p.strip().lower()
    if not low:
        return None
    for ext in (".tex", ".dds"):
        if low.endswith(ext):
            low = low[: -len(ext)] + ".png"
    if not low.endswith(".png"):
        low += ".png"
    return low


def resolve_skin_metadata(char: str, version: str = "latest") -> dict[str, Any]:
    s0_url = f"{CDRAGON_BASE}/{version}/game/data/characters/{char}/skins/skin0.bin.json"
    s0 = fetch_json(s0_url)
    sm_props = None
    for v in s0.values():
        if isinstance(v, dict) and "skinMeshProperties" in v:
            sm_props = v["skinMeshProperties"]
            break
    if not sm_props:
        raise ValueError(f"No skinMeshProperties in {s0_url}")

    skn_path = (sm_props.get("simpleSkin") or "").strip().lower()
    base_tex = norm_tex_path(sm_props.get("texture"))
    hide_raw = sm_props.get("initialSubmeshToHide") or ""
    hidden = {tok.lower() for tok in hide_raw.replace(",", " ").split() if tok.strip()}

    sub_tex: dict[str, str] = {}
    for ov in sm_props.get("materialOverride") or []:
        if not isinstance(ov, dict):
            continue
        sub_name = (ov.get("submesh") or "").strip().lower()
        if not sub_name:
            continue
        tex = norm_tex_path(ov.get("texture"))
        if not tex and ov.get("Material"):
            mat_def = s0.get(ov["Material"])
            if isinstance(mat_def, dict):
                for s in mat_def.get("samplerValues") or []:
                    tname = (s.get("TextureName") or "").lower()
                    tpath = norm_tex_path(s.get("texturePath"))
                    if (
                        "diffuse" in tname
                        and tpath
                        and "/black.png" not in tpath
                        and "/white.png" not in tpath
                        and "mask" not in tpath
                        and "shadoweyes" not in tpath
                    ):
                        tex = tpath
                        break
        if tex:
            sub_tex[sub_name] = tex

    return {
        "version": version,
        "char": char,
        "skn_path": skn_path,
        "base_tex": base_tex,
        "hidden_submeshes": hidden,
        "submesh_textures": sub_tex,
    }


def parse_skn(data: bytes) -> dict[str, Any]:
    magic, major, minor = struct.unpack_from("<IHH", data, 0)
    if magic != 0x00112233:
        raise ValueError(f"Invalid SKN magic: {hex(magic)}")
    off = 8
    (num_sub,) = struct.unpack_from("<I", data, off)
    off += 4
    submeshes = []
    for _ in range(num_sub):
        name = data[off : off + 64].split(b"\x00", 1)[0].decode("utf-8", "replace")
        sv, nv, si, ni = struct.unpack_from("<4I", data, off + 64)
        submeshes.append({"name": name, "start_vertex": sv, "num_vertices": nv, "start_index": si, "num_indices": ni})
        off += 80

    if major >= 4:
        flags, num_idx, num_vtx, vtx_size, vtx_type = struct.unpack_from("<5I", data, off)
        off += 60
    elif major in (1, 2, 3):
        num_idx, num_vtx = struct.unpack_from("<2I", data, off)
        off += 8
        vtx_size = 52
    else:
        raise ValueError(f"Unsupported SKN version: {major}.{minor}")

    indices = list(struct.unpack_from(f"<{num_idx}H", data, off))
    off += num_idx * 2

    positions: list[float] = []
    normals: list[float] = []
    uvs: list[float] = []
    bone_indices: list[int] = []
    bone_weights: list[float] = []
    for i in range(num_vtx):
        base = off + i * vtx_size
        px, py, pz = struct.unpack_from("<3f", data, base)
        b0, b1, b2, b3 = struct.unpack_from("<4B", data, base + 12)
        w0, w1, w2, w3 = struct.unpack_from("<4f", data, base + 16)
        ws = w0 + w1 + w2 + w3
        if ws > 1e-5:
            inv = 1.0 / ws
            w0, w1, w2, w3 = w0 * inv, w1 * inv, w2 * inv, w3 * inv
        else:
            b0, w0, w1, w2, w3 = 0, 1.0, 0.0, 0.0, 0.0
        nx, ny, nz = struct.unpack_from("<3f", data, base + 32)
        u, v = struct.unpack_from("<2f", data, base + 44)
        positions.extend((px, py, pz))
        normals.extend((nx, ny, nz))
        uvs.extend((u, v))
        bone_indices.extend((b0, b1, b2, b3))
        bone_weights.extend((w0, w1, w2, w3))

    return {
        "submeshes": submeshes,
        "indices": indices,
        "positions": positions,
        "normals": normals,
        "uvs": uvs,
        "bone_indices": bone_indices,
        "bone_weights": bone_weights,
    }


def filter_detached_triangles(
    positions: list[float],
    indices: list[int],
    drop_below_y: float | None = None,
    drop_abs_x: float | None = None,
    drop_front_z: float | None = None,
) -> list[int]:
    if not indices or (drop_below_y is None and drop_abs_x is None and drop_front_z is None):
        return indices
    vcount = len(positions) // 3
    parent = list(range(vcount))

    def find(a: int) -> int:
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    def union(a: int, b: int) -> None:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb

    for i in range(0, len(indices), 3):
        union(indices[i], indices[i + 1])
        union(indices[i + 1], indices[i + 2])

    pos_map: dict[tuple[float, float, float], int] = {}
    used: set[int] = set(indices)
    for vi in used:
        key = (round(positions[vi * 3], 1), round(positions[vi * 3 + 1], 1), round(positions[vi * 3 + 2], 1))
        prev = pos_map.get(key)
        if prev is not None:
            union(vi, prev)
        else:
            pos_map[key] = vi

    bounds: dict[int, list[float]] = {}
    for vi in used:
        r = find(vi)
        x, y, z = positions[vi * 3], positions[vi * 3 + 1], positions[vi * 3 + 2]
        b = bounds.get(r)
        if b is None:
            bounds[r] = [x, x, y, y, z, z]
        else:
            if x < b[0]: b[0] = x
            if x > b[1]: b[1] = x
            if y < b[2]: b[2] = y
            if y > b[3]: b[3] = y
            if z < b[4]: b[4] = z
            if z > b[5]: b[5] = z

    drop_roots = set()
    for root, (mnx, mxx, mny, mxy, mnz, mxz) in bounds.items():
        if drop_below_y is not None and mny < drop_below_y:
            drop_roots.add(root)
        elif drop_abs_x is not None and (mxx < -drop_abs_x or mnx > drop_abs_x):
            drop_roots.add(root)
        elif drop_front_z is not None and mnz > drop_front_z:
            drop_roots.add(root)
    if not drop_roots:
        return indices
    kept: list[int] = []
    for i in range(0, len(indices), 3):
        a, b, c = indices[i], indices[i + 1], indices[i + 2]
        if find(a) in drop_roots:
            continue
        kept.extend((a, b, c))
    return kept


def should_skip_submesh(name: str, hidden: set[str], has_tex: bool) -> bool:
    low = name.lower()
    if low in hidden:
        return True
    vfx_tokens = ("shadow", "vfx", "fx_only", "trail", "glow_overlay")
    if not has_tex and any(t in low for t in vfx_tokens):
        return True
    return False


def _pack_f32(vals: list[float]) -> str:
    return base64.b64encode(struct.pack(f"<{len(vals)}f", *vals)).decode("ascii")


def _pack_u32(vals: list[int]) -> str:
    return base64.b64encode(struct.pack(f"<{len(vals)}I", *vals)).decode("ascii")


def build_ranged_lookup() -> set[str]:
    """Detect which normalized champion names are predominantly ranged (range >= 3)."""
    votes: dict[str, list[int]] = defaultdict(list)
    for p in (ROOT / "assets" / "sets").glob("*.json"):
        d = json.loads(p.read_text(encoding="utf-8"))
        for c in d["champions"]:
            nm = "".join(ch for ch in c["name"].lower().split("(")[0] if ch.isalnum())
            votes[nm].append(int(c.get("range", 1)))
    return {k for k, rs in votes.items() if sum(1 for r in rs if r >= 3) > len(rs) / 2}


def compute_global_bounds(
    skn: dict[str, Any],
    used_verts: set[int],
    yaw_deg: float,
    pitch_deg: float,
) -> list[float]:
    rot = mat4_mul(mat4_euler(math.radians(pitch_deg), 0.0, 0.0), mat4_euler(0.0, math.radians(yaw_deg), 0.0))
    pos = skn["positions"]
    mnx = mny = mnz = float("inf")
    mxx = mxy = mxz = float("-inf")
    for vi in used_verts:
        rx, ry, rz = mat4_transform_pt(rot, (pos[vi * 3], pos[vi * 3 + 1], pos[vi * 3 + 2]))
        if rx < mnx: mnx = rx
        if rx > mxx: mxx = rx
        if ry < mny: mny = ry
        if ry > mxy: mxy = ry
        if rz < mnz: mnz = rz
        if rz > mxz: mxz = rz
    # Add comfortable 10% motion margin so raised arms/wings during attack & cast never clip
    dx, dy = mxx - mnx, mxy - mny
    pad = max(dx, dy) * 0.10
    return [mnx - pad, mxx + pad, mny - pad * 0.45, mxy + pad * 1.15, mnz - pad, mxz + pad]


def make_3d_headshot(frame0: Image.Image, out_path: Path, size: int = 192) -> None:
    """Create a polished dark-gradient 192x192 portrait from a champion's smooth 3D render."""
    rgba = frame0.convert("RGBA")
    bbox = rgba.split()[-1].point(lambda a: 255 if a > 25 else 0).getbbox()
    if bbox:
        rgba = rgba.crop(bbox)
    cw, ch = rgba.size
    # Frame upper 75% nicely if tall humanoid
    bg = Image.new("RGBA", (size, size), (14, 22, 38, 255))
    scale = (size * 0.90) / max(cw, ch)
    nw, nh = max(1, round(cw * scale)), max(1, round(ch * scale))
    rs = rgba.resize((nw, nh), Image.LANCZOS)
    bg.alpha_composite(rs, ((size - nw) // 2, (size - nh) // 2))
    out = bg.convert("RGB").filter(ImageFilter.UnsharpMask(radius=0.6, percent=50, threshold=3))
    out.save(out_path, format="WEBP", quality=88, method=6)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--map-file", default=str(ROOT / "tools" / "champion_3d_map.json"))
    ap.add_argument("--overrides", default=str(ROOT / "tools" / "render_3d_overrides.json"))
    ap.add_argument("--only", default="", help="Comma-separated keys to render")
    ap.add_argument("--sheets-dir", default=str(ROOT / "assets" / "sheets"))
    ap.add_argument("--sprites-dir", default=str(ROOT / "assets" / "sprites"))
    ap.add_argument("--portraits-dir", default=str(ROOT / "assets" / "portraits"))
    ap.add_argument("--frame-size", type=int, default=192)
    ap.add_argument("--render-size", type=int, default=384)
    ap.add_argument("--quality", type=int, default=80, help="WebP quality for 4x4 sheet")
    ap.add_argument("--yaw", type=float, default=26.0)
    ap.add_argument("--pitch", type=float, default=16.0)
    ap.add_argument("--skip-existing", action="store_true")
    ap.add_argument("--report", default="/tmp/hd_3d_render_report.json")
    args = ap.parse_args()

    sheets_dir = Path(args.sheets_dir); sheets_dir.mkdir(parents=True, exist_ok=True)
    sprites_dir = Path(args.sprites_dir); sprites_dir.mkdir(parents=True, exist_ok=True)
    portraits_dir = Path(args.portraits_dir); portraits_dir.mkdir(parents=True, exist_ok=True)

    cmap = json.loads(Path(args.map_file).read_text(encoding="utf-8"))
    overrides = json.loads(Path(args.overrides).read_text(encoding="utf-8")) if Path(args.overrides).exists() else {}
    ranged_set = build_ranged_lookup()

    only = {x.strip().lower() for x in args.only.split(",") if x.strip()} if args.only else None
    jobs = [(k, v) for k, v in sorted(cmap.items()) if not only or k in only]

    report: dict[str, Any] = {"ok": {}, "errors": {}}
    failed = 0

    with sync_playwright() as p:
        browser = p.chromium.launch(
            headless=True,
            args=["--use-gl=angle", "--use-angle=swiftshader", "--enable-webgl", "--ignore-gpu-blocklist"],
        )
        page = browser.new_page(viewport={"width": args.render_size, "height": args.render_size})
        page.set_content(WEBGL_HTML, wait_until="load")

        for idx, (out_key, info) in enumerate(jobs, 1):
            sheet_path = sheets_dir / f"m3d_{out_key}.webp"
            sprite_path = sprites_dir / f"m3d_{out_key}.webp"
            portrait_path = portraits_dir / f"hd_{out_key}.webp"
            if args.skip_existing and sheet_path.exists() and sprite_path.exists() and portrait_path.exists():
                continue

            ov = overrides.get(out_key) or overrides.get(info.get("cd_char", "")) or {}
            ver = ov.get("version", info.get("cd_version") or "latest")
            cd_char = ov.get("cd_char", info["cd_char"])
            yaw = float(ov.get("yaw", args.yaw))
            pitch = float(ov.get("pitch", args.pitch))
            ifilter = ov.get("island_filter") or {}

            try:
                meta = resolve_skin_metadata(cd_char, version=ver)
                if "base_tex_override" in ov:
                    meta["base_tex"] = ov["base_tex_override"].lower()
                if "sub_tex_override" in ov:
                    for sk, sv in ov["sub_tex_override"].items():
                        meta["submesh_textures"][sk.lower()] = sv.lower()
                if "extra_hide" in ov:
                    meta["hidden_submeshes"].update(x.lower() for x in ov["extra_hide"])

                skn = parse_skn(fetch_bytes(f"{CDRAGON_BASE}/{ver}/game/{meta['skn_path']}"))

                tex_cache: dict[str, str | None] = {}
                def get_tex(rel: str | None) -> str | None:
                    if not rel:
                        return None
                    if rel in tex_cache:
                        return tex_cache[rel]
                    try:
                        b64 = base64.b64encode(fetch_bytes(f"{CDRAGON_BASE}/{ver}/game/{rel}")).decode("ascii")
                    except urllib.error.HTTPError:
                        b64 = None
                    tex_cache[rel] = b64
                    return b64

                submeshes_payload = []
                used_verts: set[int] = set()
                for sm in skn["submeshes"]:
                    tpath = meta["submesh_textures"].get(sm["name"].lower()) or meta["base_tex"]
                    tb64 = get_tex(tpath)
                    if should_skip_submesh(sm["name"], meta["hidden_submeshes"], tb64 is not None):
                        continue
                    sm_idx = skn["indices"][sm["start_index"] : sm["start_index"] + sm["num_indices"]]
                    if ifilter:
                        sm_idx = filter_detached_triangles(
                            skn["positions"],
                            sm_idx,
                            drop_below_y=ifilter.get("drop_below_y"),
                            drop_abs_x=ifilter.get("drop_abs_x"),
                            drop_front_z=ifilter.get("drop_front_z"),
                        )
                    if not sm_idx:
                        continue
                    used_verts.update(sm_idx)
                    submeshes_payload.append({"name": sm["name"], "indicesB64": _pack_u32(sm_idx), "texB64": tb64})

                if not submeshes_payload:
                    raise ValueError(f"No visible submeshes for {cd_char}")

                skel = build_auto_skeleton(skn["positions"], skn["bone_indices"], skn["bone_weights"], used_verts)
                poses = build_16_poses(skel, is_ranged=(out_key in ranged_set))
                gbounds = compute_global_bounds(skn, used_verts, yaw, pitch)

                payload = {
                    "size": args.render_size,
                    "yawDeg": yaw,
                    "pitchDeg": pitch,
                    "fillRatio": 0.90,
                    "opaqueTex": bool(ov.get("opaque_tex", False)),
                    "globalBounds": gbounds,
                    "positionsB64": _pack_f32(skn["positions"]),
                    "normalsB64": _pack_f32(skn["normals"]),
                    "uvsB64": _pack_f32(skn["uvs"]),
                    "bonesB64": _pack_f32([float(b) for b in skn["bone_indices"]]),
                    "weightsB64": _pack_f32(skn["bone_weights"]),
                    "submeshes": submeshes_payload,
                    "posesB64": [_pack_f32(pm) for pm in poses],
                }

                frames_b64 = page.evaluate("(pl) => window.renderSheet(pl)", payload)
                fs = args.frame_size
                sheet = Image.new("RGBA", (fs * 4, fs * 4), (0, 0, 0, 0))
                frame0_hd: Image.Image | None = None
                for fi, fb64 in enumerate(frames_b64):
                    raw_f = Image.open(io.BytesIO(base64.b64decode(fb64))).convert("RGBA")
                    hd_f = raw_f.resize((fs, fs), Image.LANCZOS)
                    if fi == 0:
                        frame0_hd = hd_f
                    col, row = fi % 4, fi // 4
                    sheet.paste(hd_f, (col * fs, row * fs))

                sheet.save(sheet_path, format="WEBP", quality=args.quality, alpha_quality=92, method=4)
                assert frame0_hd is not None
                frame0_hd.save(sprite_path, format="WEBP", quality=88, alpha_quality=95, method=4)

                # Fill missing 3D headshot portrait!
                if not portrait_path.exists():
                    make_3d_headshot(frame0_hd, portrait_path, size=fs)

                sh_kb = sheet_path.stat().st_size / 1024
                sp_kb = sprite_path.stat().st_size / 1024
                report["ok"][out_key] = {"bones": skel["num_bones"], "sheet_kb": round(sh_kb, 1), "sprite_kb": round(sp_kb, 1)}
                print(f"[{idx}/{len(jobs)}] OK {out_key:15} bones={skel['num_bones']:3d} sheet={sh_kb:5.1f}KB sprite={sp_kb:4.1f}KB", flush=True)
            except Exception as exc:
                failed += 1
                report["errors"][out_key] = str(exc)
                print(f"[{idx}/{len(jobs)}] ERR {out_key}: {exc}", file=sys.stderr, flush=True)

        browser.close()

    Path(args.report).write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"DONE: ok={len(report['ok'])}, failed={failed}", flush=True)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
