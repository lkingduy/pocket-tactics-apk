#!/usr/bin/env python3
"""Render Riot/CommunityDragon 3D champion models (.skn + .png) into crisp pixel-art sprites.

Uses headless Chromium WebGL2 via Playwright to rasterize the 3D mesh in a 3/4 isometric
TFT camera angle with cel-shading + subtle rim light, then applies tight-cropping,
pixel-grid downsampling, crisp binary alpha, palette quantization, and a 1px dark outline.
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import math
import struct
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

from PIL import Image
from playwright.sync_api import sync_playwright

CDRAGON_BASE = "https://raw.communitydragon.org"
USER_AGENT = "Mozilla/5.0"

WEBGL_HTML = """<!doctype html>
<html>
<head><meta charset="utf-8"><style>html,body{margin:0;padding:0;background:transparent;overflow:hidden;}</style></head>
<body>
<canvas id="c" width="256" height="256"></canvas>
<script>
const canvas = document.getElementById('c');
const gl = canvas.getContext('webgl2', {alpha: true, premultipliedAlpha: false, antialias: true, preserveDrawingBuffer: true});
if (!gl) throw new Error('WebGL2 unavailable');

const VS = `#version 300 es
precision highp float;
in vec3 aPos;
in vec3 aNorm;
in vec2 aUv;
uniform mat4 uMvp;
uniform mat3 uNormalMat;
out vec3 vNorm;
out vec2 vUv;
void main() {
  vNorm = normalize(uNormalMat * aNorm);
  vUv = aUv;
  gl_Position = uMvp * vec4(aPos, 1.0);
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
  vec4 c = uHasTex > 0.5 ? texture(uTex, vUv) : vec4(0.75, 0.78, 0.85, 1.0);
  if (uOpaqueTex < 0.5 && c.a < 0.35) discard;

  vec3 n = normalize(vNorm);
  if (!gl_FrontFacing) n = -n;

  // Classic 3/4 TFT lighting: key from upper-front-right, gentle rim from back
  vec3 lightDir = normalize(vec3(0.42, 0.70, 0.56));
  float ndl = max(dot(n, lightDir), 0.0);
  float cel = ndl > 0.55 ? 1.0 : (ndl > 0.20 ? 0.56 : 0.14);

  // Brighter rim light to separate silhouette from dark board
  float rim = pow(clamp(1.0 - max(n.z, 0.0), 0.0, 1.0), 2.2) * 0.28;

  vec3 base = pow(max(c.rgb, vec3(0.0)), vec3(0.86));
  vec3 col = base * (0.82 + 0.34 * cel) + base * rim;

  // Saturation boost so sprites pop cleanly against dark arenas
  float luma = dot(col, vec3(0.299, 0.587, 0.114));
  col = mix(vec3(luma), col, 1.16);

  outColor = vec4(clamp(col, 0.0, 1.0), 1.0);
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
  return new Float32Array([
     c, 0, -s, 0,
     0, 1,  0, 0,
     s, 0,  c, 0,
     0, 0,  0, 1,
  ]);
}

function mat4RotX(rad) {
  const c = Math.cos(rad), s = Math.sin(rad);
  return new Float32Array([
    1, 0,  0, 0,
    0, c,  s, 0,
    0, -s, c, 0,
    0, 0,  0, 1,
  ]);
}

function mat4Translate(x, y, z) {
  return new Float32Array([
    1, 0, 0, 0,
    0, 1, 0, 0,
    0, 0, 1, 0,
    x, y, z, 1,
  ]);
}

function mat4Ortho(l, r, b, t, n, f) {
  return new Float32Array([
    2/(r-l), 0, 0, 0,
    0, 2/(t-b), 0, 0,
    0, 0, -2/(f-n), 0,
    -(r+l)/(r-l), -(t+b)/(t-b), -(f+n)/(f-n), 1,
  ]);
}

function loadImage(b64) {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = (e) => reject(new Error('Image decode failed'));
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

window.renderModel = async function(payload) {
  const size = payload.size || 256;
  if (canvas.width !== size || canvas.height !== size) {
    canvas.width = size;
    canvas.height = size;
  }
  gl.viewport(0, 0, size, size);
  gl.clearColor(0, 0, 0, 0);
  gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
  gl.enable(gl.DEPTH_TEST);
  gl.disable(gl.CULL_FACE);

  const yaw = payload.yawDeg * Math.PI / 180.0;
  const pitch = payload.pitchDeg * Math.PI / 180.0;
  const rot = mat4Mul(mat4RotX(pitch), mat4RotY(yaw));

  // Compute rotated bounds across all visible vertices for tight orthographic framing
  const verts = b64ToFloat32(payload.positionsB64);
  const norms = b64ToFloat32(payload.normalsB64);
  const uvs = b64ToFloat32(payload.uvsB64);
  const vCount = verts.length / 3;

  // Build visible vertex set from submesh indices
  const used = new Uint8Array(vCount);
  const decodedSubs = [];
  for (const sm of payload.submeshes) {
    const idx = b64ToUint32(sm.indicesB64);
    for (let i = 0; i < idx.length; i++) used[idx[i]] = 1;
    decodedSubs.push({ sm, idx });
  }

  let minX = Infinity, maxX = -Infinity;
  let minY = Infinity, maxY = -Infinity;
  let minZ = Infinity, maxZ = -Infinity;
  const xs = [], ys = [], zs = [];
  for (let i = 0; i < vCount; i++) {
    if (!used[i]) continue;
    const vx = verts[i*3], vy = verts[i*3+1], vz = verts[i*3+2];
    const rx = rot[0]*vx + rot[4]*vy + rot[8]*vz;
    const ry = rot[1]*vx + rot[5]*vy + rot[9]*vz;
    const rz = rot[2]*vx + rot[6]*vy + rot[10]*vz;
    xs.push(rx); ys.push(ry); zs.push(rz);
    if (rx < minX) minX = rx;
    if (rx > maxX) maxX = rx;
    if (ry < minY) minY = ry;
    if (ry > maxY) maxY = ry;
    if (rz < minZ) minZ = rz;
    if (rz > maxZ) maxZ = rz;
  }

  // Outlier check: if a tiny fraction of vertices extends way outside core bbox, keep full unless massive
  if (payload.usePercentileBounds && xs.length > 50) {
    xs.sort((a,b)=>a-b); ys.sort((a,b)=>a-b); zs.sort((a,b)=>a-b);
    const p = (arr, q) => arr[Math.min(arr.length-1, Math.max(0, Math.floor(arr.length * q)))];
    minX = p(xs, 0.01); maxX = p(xs, 0.99);
    minY = p(ys, 0.005); maxY = p(ys, 0.995);
    minZ = p(zs, 0.01); maxZ = p(zs, 0.99);
  }

  const cx = (minX + maxX) * 0.5;
  const cy = (minY + maxY) * 0.5;
  const cz = (minZ + maxZ) * 0.5;
  const span = Math.max(maxX - minX, maxY - minY, 1.0);
  const half = (span * 0.5) / (payload.fillRatio || 0.86);
  const zHalf = Math.max((maxZ - minZ) * 0.75, span * 2.0);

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

  const posBuf = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, posBuf);
  gl.bufferData(gl.ARRAY_BUFFER, verts, gl.STATIC_DRAW);
  gl.enableVertexAttribArray(locPos);
  gl.vertexAttribPointer(locPos, 3, gl.FLOAT, false, 0, 0);

  const normBuf = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, normBuf);
  gl.bufferData(gl.ARRAY_BUFFER, norms, gl.STATIC_DRAW);
  gl.enableVertexAttribArray(locNorm);
  gl.vertexAttribPointer(locNorm, 3, gl.FLOAT, false, 0, 0);

  const uvBuf = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, uvBuf);
  gl.bufferData(gl.ARRAY_BUFFER, uvs, gl.STATIC_DRAW);
  gl.enableVertexAttribArray(locUv);
  gl.vertexAttribPointer(locUv, 2, gl.FLOAT, false, 0, 0);

  const texCache = new Map();
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);

  const idxBuf = gl.createBuffer();
  for (const { sm, idx } of decodedSubs) {
    if (sm.texB64) {
      let tex = texCache.get(sm.texB64.slice(0, 64) + sm.texB64.length);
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
        texCache.set(sm.texB64.slice(0, 64) + sm.texB64.length, tex);
      }
      gl.activeTexture(gl.TEXTURE0);
      gl.bindTexture(gl.TEXTURE_2D, tex);
      gl.uniform1i(uTex, 0);
      gl.uniform1f(uHasTex, 1.0);
    } else {
      gl.uniform1f(uHasTex, 0.0);
    }
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, idxBuf);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, idx, gl.STATIC_DRAW);
    gl.drawElements(gl.TRIANGLES, idx.length, gl.UNSIGNED_INT, 0);
  }

  gl.deleteBuffer(posBuf);
  gl.deleteBuffer(normBuf);
  gl.deleteBuffer(uvBuf);
  gl.deleteBuffer(idxBuf);
  for (const tex of texCache.values()) gl.deleteTexture(tex);

  return canvas.toDataURL('image/png').split(',')[1];
};
</script>
</body>
</html>
"""


def fetch_bytes(url: str, timeout: int = 20) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def fetch_json(url: str, timeout: int = 20) -> Any:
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
                samplers = mat_def.get("samplerValues") or []
                for s in samplers:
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
        submeshes.append(
            {
                "name": name,
                "start_vertex": sv,
                "num_vertices": nv,
                "start_index": si,
                "num_indices": ni,
            }
        )
        off += 80

    if major >= 4:
        flags, num_idx, num_vtx, vtx_size, vtx_type = struct.unpack_from("<5I", data, off)
        off += 20 + 40  # bbox (24B) + sphere (16B)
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
    for i in range(num_vtx):
        base = off + i * vtx_size
        px, py, pz = struct.unpack_from("<3f", data, base)
        nx, ny, nz = struct.unpack_from("<3f", data, base + 32)
        u, v = struct.unpack_from("<2f", data, base + 44)
        positions.extend((px, py, pz))
        normals.extend((nx, ny, nz))
        uvs.extend((u, v))

    return {
        "version": f"{major}.{minor}",
        "vertex_size": vtx_size,
        "submeshes": submeshes,
        "indices": indices,
        "positions": positions,
        "normals": normals,
        "uvs": uvs,
    }


def _pack_f32(vals: list[float]) -> str:
    return base64.b64encode(struct.pack(f"<{len(vals)}f", *vals)).decode("ascii")


def _pack_u32(vals: list[int]) -> str:
    return base64.b64encode(struct.pack(f"<{len(vals)}I", *vals)).decode("ascii")


def pixelize_sprite(
    img: Image.Image,
    pixel_grid: int = 48,
    upscale: int = 2,
    colors: int = 28,
    outline_rgb: tuple[int, int, int] = (17, 22, 34),
) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    # Tight crop to alpha > 40
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 40:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
    if max_x < min_x or max_y < min_y:
        raise ValueError("Rendered image is completely transparent")

    cropped = rgba.crop((min_x, min_y, max_x + 1, max_y + 1))
    cw, ch = cropped.size

    inner = pixel_grid - 4
    scale = min(inner / cw, inner / ch)
    nw = max(1, round(cw * scale))
    nh = max(1, round(ch * scale))

    # Premultiplied-alpha BOX downsample avoids dark/grey fringes before thresholding
    small = cropped.resize((nw, nh), Image.BOX)

    canvas = Image.new("RGBA", (pixel_grid, pixel_grid), (0, 0, 0, 0))
    ox = (pixel_grid - nw) // 2
    oy = pixel_grid - 2 - nh  # bottom-anchored so feet sit cleanly on the ground shadow
    canvas.paste(small, (ox, oy), small)

    # Crisp binary alpha
    cpx = canvas.load()
    opaque_mask = [[False] * pixel_grid for _ in range(pixel_grid)]
    opaque_pixels = []
    for y in range(pixel_grid):
        for x in range(pixel_grid):
            r, g, b, a = cpx[x, y]
            if a >= 110:
                opaque_mask[y][x] = True
                opaque_pixels.append((r, g, b))
            else:
                cpx[x, y] = (0, 0, 0, 0)

    # Quantize ONLY opaque pixels to avoid bleeding background color into the palette
    if opaque_pixels:
        strip = Image.new("RGB", (len(opaque_pixels), 1))
        strip.putdata(opaque_pixels)
        qstrip = strip.quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
        qdata = list(qstrip.get_flattened_data())
        qi = 0
        for y in range(pixel_grid):
            for x in range(pixel_grid):
                if opaque_mask[y][x]:
                    r, g, b = qdata[qi]
                    cpx[x, y] = (r, g, b, 255)
                    qi += 1

    # Add crisp 1px dark outline (4-connected neighbors)
    out_img = canvas.copy()
    opx = out_img.load()
    for y in range(pixel_grid):
        for x in range(pixel_grid):
            if opaque_mask[y][x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < pixel_grid and 0 <= ny < pixel_grid and opaque_mask[ny][nx]:
                    opx[x, y] = (outline_rgb[0], outline_rgb[1], outline_rgb[2], 255)
                    break

    if upscale > 1:
        out_img = out_img.resize((pixel_grid * upscale, pixel_grid * upscale), Image.NEAREST)
    return out_img


def filter_detached_triangles(
    positions: list[float],
    indices: list[int],
    drop_below_y: float | None = None,
    drop_abs_x: float | None = None,
    drop_front_z: float | None = None,
) -> list[int]:
    """Remove triangles belonging to detached bind-pose mesh islands outside core bounds."""
    if not indices:
        return indices
    if drop_below_y is None and drop_abs_x is None and drop_front_z is None:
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
        a, b, c = indices[i], indices[i + 1], indices[i + 2]
        union(a, b)
        union(b, c)

    # Weld seam-split coincident vertices within this submesh
    pos_map: dict[tuple[float, float, float], int] = {}
    used: set[int] = set(indices)
    for vi in used:
        key = (
            round(positions[vi * 3], 1),
            round(positions[vi * 3 + 1], 1),
            round(positions[vi * 3 + 2], 1),
        )
        prev = pos_map.get(key)
        if prev is not None:
            union(vi, prev)
        else:
            pos_map[key] = vi

    # Compute per-island bounds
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

    drop_roots: set[int] = set()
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
    # Skip exact token matches or clear VFX/shadow overlay submeshes when untextured
    for h in hidden:
        if h and h == low:
            return True
    vfx_tokens = ("shadow", "vfx", "fx_only", "trail", "glow_overlay")
    if not has_tex and any(t in low for t in vfx_tokens):
        return True
    return False


def build_render_payload(
    meta: dict[str, Any],
    yaw_deg: float = 26.0,
    pitch_deg: float = 16.0,
    render_size: int = 256,
    use_percentile: bool = False,
    island_filter: dict[str, float] | None = None,
    opaque_tex: bool = False,
) -> dict[str, Any]:
    ver = meta["version"]
    skn_url = f"{CDRAGON_BASE}/{ver}/game/{meta['skn_path']}"
    skn = parse_skn(fetch_bytes(skn_url))

    tex_b64_cache: dict[str, str | None] = {}

    def get_tex_b64(rel_path: str | None) -> str | None:
        if not rel_path:
            return None
        if rel_path in tex_b64_cache:
            return tex_b64_cache[rel_path]
        url = f"{CDRAGON_BASE}/{ver}/game/{rel_path}"
        try:
            raw = fetch_bytes(url)
            b64 = base64.b64encode(raw).decode("ascii")
        except urllib.error.HTTPError:
            b64 = None
        tex_b64_cache[rel_path] = b64
        return b64

    hidden = meta["hidden_submeshes"]
    sub_tex_map = meta["submesh_textures"]
    base_tex = meta["base_tex"]
    ifilter = island_filter or {}

    submeshes_payload = []
    for sm in skn["submeshes"]:
        sm_low = sm["name"].lower()
        tpath = sub_tex_map.get(sm_low) or base_tex
        tb64 = get_tex_b64(tpath)
        if should_skip_submesh(sm["name"], hidden, tb64 is not None):
            continue
        start = sm["start_index"]
        count = sm["num_indices"]
        sm_indices = skn["indices"][start : start + count]
        if ifilter:
            sm_indices = filter_detached_triangles(
                skn["positions"],
                sm_indices,
                drop_below_y=ifilter.get("drop_below_y"),
                drop_abs_x=ifilter.get("drop_abs_x"),
                drop_front_z=ifilter.get("drop_front_z"),
            )
        if not sm_indices:
            continue
        submeshes_payload.append(
            {
                "name": sm["name"],
                "indicesB64": _pack_u32(sm_indices),
                "texB64": tb64,
            }
        )

    if not submeshes_payload:
        raise ValueError(f"No visible submeshes left for {meta['char']}")

    return {
        "size": render_size,
        "yawDeg": yaw_deg,
        "pitchDeg": pitch_deg,
        "fillRatio": 0.86,
        "usePercentileBounds": use_percentile,
        "opaqueTex": opaque_tex,
        "positionsB64": _pack_f32(skn["positions"]),
        "normalsB64": _pack_f32(skn["normals"]),
        "uvsB64": _pack_f32(skn["uvs"]),
        "submeshes": submeshes_payload,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--champions", default="", help="Comma-separated CommunityDragon character IDs")
    ap.add_argument("--map-file", default="", help="Path to tools/champion_3d_map.json for batch rendering")
    ap.add_argument("--only", default="", help="Optional comma-separated normalized keys to restrict --map-file")
    ap.add_argument("--prefix", default="", help="Filename prefix (e.g. 'm3d_')")
    ap.add_argument("--grid", type=int, default=64, help="Pixel grid size before 2x nearest upscale")
    ap.add_argument("--upscale", type=int, default=2, help="Nearest-neighbor upscale factor")
    ap.add_argument("--colors", type=int, default=28, help="Palette size for quantization")
    ap.add_argument("--yaw", type=float, default=26.0, help="Camera yaw degrees (positive = face right)")
    ap.add_argument("--pitch", type=float, default=16.0, help="Camera pitch degrees")
    ap.add_argument("--version", default="latest", help="CommunityDragon version")
    ap.add_argument("--out-dir", required=True, help="Output directory for PNG sprites")
    ap.add_argument("--raw-dir", default="", help="Optional directory to save raw 256x256 WebGL renders")
    ap.add_argument("--overrides", default="", help="Optional JSON file with per-champ yaw/pitch/version/extra_hide/island_filter")
    ap.add_argument("--skip-existing", action="store_true", help="Skip champions whose output PNG already exists")
    ap.add_argument("--report", default="", help="Optional JSON path to write render report")
    args = ap.parse_args()

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    raw_dir = Path(args.raw_dir) if args.raw_dir else None
    if raw_dir:
        raw_dir.mkdir(parents=True, exist_ok=True)

    overrides = json.loads(Path(args.overrides).read_text()) if args.overrides else {}

    jobs: list[tuple[str, str, str]] = []  # (out_key, cd_char, cd_version)
    if args.map_file:
        cmap = json.loads(Path(args.map_file).read_text())
        only_set = {x.strip().lower() for x in args.only.split(",") if x.strip()} if args.only else None
        for norm, info in sorted(cmap.items()):
            if only_set and norm not in only_set:
                continue
            jobs.append((norm, info["cd_char"], info.get("cd_version") or args.version))
    elif args.champions:
        for ch in [c.strip().lower() for c in args.champions.split(",") if c.strip()]:
            jobs.append((ch, ch, args.version))
    else:
        print("Provide either --champions or --map-file", file=sys.stderr)
        return 2

    report: dict[str, Any] = {"ok": {}, "errors": {}}
    failed = 0

    with sync_playwright() as p:
        browser = p.chromium.launch(
            headless=True,
            args=[
                "--use-gl=angle",
                "--use-angle=swiftshader",
                "--enable-webgl",
                "--ignore-gpu-blocklist",
            ],
        )
        page = browser.new_page(viewport={"width": 256, "height": 256})
        page.set_content(WEBGL_HTML, wait_until="load")

        for idx, (out_key, cd_char, default_ver) in enumerate(jobs, 1):
            out_path = out_dir / f"{args.prefix}{out_key}.png"
            if args.skip_existing and out_path.exists():
                continue
            ov = overrides.get(out_key) or overrides.get(cd_char) or {}
            ver = ov.get("version", default_ver)
            ch_override = ov.get("cd_char", cd_char)
            yaw = ov.get("yaw", args.yaw)
            pitch = ov.get("pitch", args.pitch)
            use_pct = ov.get("use_percentile", False)
            ifilter = ov.get("island_filter")
            try:
                meta = resolve_skin_metadata(ch_override, version=ver)
                if "base_tex_override" in ov:
                    meta["base_tex"] = ov["base_tex_override"].lower()
                if "sub_tex_override" in ov:
                    for sk, sv in ov["sub_tex_override"].items():
                        meta["submesh_textures"][sk.lower()] = sv.lower()
                if "extra_hide" in ov:
                    meta["hidden_submeshes"].update(x.lower() for x in ov["extra_hide"])
                payload = build_render_payload(
                    meta,
                    yaw_deg=yaw,
                    pitch_deg=pitch,
                    render_size=256,
                    use_percentile=use_pct,
                    island_filter=ifilter,
                    opaque_tex=bool(ov.get("opaque_tex", False)),
                )
                png_b64 = page.evaluate("(pl) => window.renderModel(pl)", payload)
                raw_img = Image.open(io.BytesIO(base64.b64decode(png_b64))).convert("RGBA")
                if raw_dir:
                    raw_img.save(raw_dir / f"{args.prefix}{out_key}.png")
                sprite = pixelize_sprite(
                    raw_img,
                    pixel_grid=args.grid,
                    upscale=args.upscale,
                    colors=args.colors,
                )
                sprite.save(out_path)
                subs = [s["name"] for s in payload["submeshes"]]
                fsize = out_path.stat().st_size
                # Compute tight aspect ratio of raw render to flag outliers (detached props/weapons)
                bbox = raw_img.split()[-1].point(lambda a: 255 if a > 40 else 0).getbbox()
                aspect = round((bbox[2] - bbox[0]) / max(1, bbox[3] - bbox[1]), 2) if bbox else 0.0
                report["ok"][out_key] = {
                    "cd_char": ch_override,
                    "version": ver,
                    "subs": subs,
                    "size_bytes": fsize,
                    "raw_aspect": aspect,
                }
                print(
                    f"[{idx}/{len(jobs)}] OK {out_key} ({ch_override}): aspect={aspect} subs={subs} "
                    f"-> {out_path.name} ({fsize}B)",
                    flush=True,
                )
            except Exception as exc:
                failed += 1
                report["errors"][out_key] = {"cd_char": ch_override, "version": ver, "error": str(exc)}
                print(f"[{idx}/{len(jobs)}] ERR {out_key} ({ch_override}): {exc}", file=sys.stderr, flush=True)

        browser.close()

    if args.report:
        Path(args.report).write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    print(f"DONE: ok={len(report['ok'])}, failed={failed}", flush=True)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
