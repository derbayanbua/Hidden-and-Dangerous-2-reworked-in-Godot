"""Original-Partikeltabelle TABLES\\effects.def -> DangerousHidden2/orig_cache/effects/particles.json
(+ Partikeltexturen MAPS\\d_*.tga -> orig_cache/effects/particles/*.png). Nur lokaler Cache.

Aufbau (Chunks: u16 Kennung, u32 Groesse inkl. Kopf) [B = Struktur gelesen, P = Bedeutung aus Wertemustern]:
  0x03E8 Wurzel
    0x03F2 Effekt (121 Stueck, Reihenfolge = Nummer im Namen "NN - ..." = Index fuer FRM_CreateParticle) [B/P]
      0x0064  u8 ?, u8 Mischart (1 = normal/Alpha, 2 = additiv: alle Feuer/Muendungs-Effekte) [P]
      0x0065  Name (slowakisch/tschechisch, z. B. "53-vybuch cisterna")
      0x0066  Textur (MAPS\\d_*.tga)
      0x0067  particle kind (1..n). Layout as in the reconstructed engine source
              (github.com/RellHaiser/HD2_SabreSquadron, src/game/particles.cpp):
        0x00C8 i32 burst min, burst max, rate/s, unused, fade start ms, fade rate, repeat, delay ms;
               vec3 position, position variance; f32 size, speed, alpha, rotation, each followed by its variance
        0x00CA i32 loop frame, ms per frame, count, then count x (u0, v0, u1, v1)
        0x00CB motion phase (one or more), 0x012C: vec3 direction, variance; i32 duration ms, variance; f32 gravity,
               rotation speed, variance, end size, variance; vec3 colour, variance; f32 end alpha, variance,
               acceleration, variance
        0x00CC u32 flags (1 = particles stay in the world instead of moving with the emitter)
"""
import io
import json
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import convert_mission as cm  # noqa: E402


def _f(p, o):
    return struct.unpack_from("<f", p, o)[0] if o + 4 <= len(p) else 0.0


def _u(p, o):
    return struct.unpack_from("<I", p, o)[0] if o + 4 <= len(p) else 0


def _chunks(b, off, end):
    while off + 6 <= end:
        cid, sz = struct.unpack_from("<HI", b, off)
        if sz < 6 or off + sz > end:
            return
        yield cid, off + 6, off + sz
        off += sz


def _vec(p, o):
    return [round(_f(p, o), 4), round(_f(p, o + 4), 4), round(_f(p, o + 8), 4)]


def _i(p, o):
    return struct.unpack_from("<i", p, o)[0] if o + 4 <= len(p) else 0


def _phase(b, s, e):
    """Bewegungsphase (Chunk 0xCB): die Werte, auf die ein Teilchen sich zubewegt."""
    for cid, ps, pe in _chunks(b, s, e):
        if cid != 0x12C:
            continue
        q = b[ps:pe]
        r = lambda o: round(_f(q, o), 4)
        return {"dir": _vec(q, 0), "dir_var": _vec(q, 12), "duration": _i(q, 24), "duration_var": _i(q, 28),
                "gravity": r(32), "rot_speed": r(36), "rot_speed_var": r(40), "end_size": r(44),
                "end_size_var": r(48), "color": _vec(q, 52), "color_var": _vec(q, 64), "end_alpha": r(76),
                "end_alpha_var": r(80), "accel": r(84), "accel_var": r(88)}
    return None


def _emitter(b, s, e):
    """Eine Teilchenart (Chunk 0x67): Ausstoß, Startwerte, Animationsbilder und Bewegungsphasen."""
    em = {"frames": [], "phases": [], "loop_frame": 0, "frame_time": 100, "world": False}
    for cid, ps, pe in _chunks(b, s, e):
        p = b[ps:pe]
        r = lambda o: round(_f(p, o), 4)
        if cid == 0xC8:
            em.update({"burst_min": _i(p, 0), "burst_max": _i(p, 4), "rate": _i(p, 8), "fade_start": _i(p, 16),
                       "fade_rate": _i(p, 20), "repeat": _i(p, 24), "delay": _i(p, 28), "pos": _vec(p, 32),
                       "pos_var": _vec(p, 44), "size": r(56), "size_var": r(60), "speed": r(64), "speed_var": r(68),
                       "alpha": r(72), "alpha_var": r(76), "rot": r(80), "rot_var": r(84)})
        elif cid == 0xCA:
            em["loop_frame"], em["frame_time"], n = _i(p, 0), _i(p, 4), _i(p, 8)
            em["frames"] = [[round(_f(p, 12 + 16 * k + 4 * j), 5) for j in range(4)] for k in range(n)]
        elif cid == 0xCB:
            ph = _phase(b, ps, pe)
            if ph:
                em["phases"].append(ph)
        elif cid == 0xCC:
            em["world"] = bool(_u(p, 0) & 1)
    return em


def parse(b):
    out = []
    root_end = len(b)
    for cid, s, e in _chunks(b, 0, root_end):
        if cid != 0x3E8:
            continue
        for ecid, es, ee in _chunks(b, s, e):
            if ecid != 0x3F2:
                continue
            fx = {"index": len(out), "name": "", "texture": "", "blend": 1, "emitters": []}
            for c, ps, pe in _chunks(b, es, ee):
                p = b[ps:pe]
                if c == 0x64:
                    fx["flags0"] = p[0] if p else 0
                    fx["blend"] = p[1] if len(p) > 1 else 1
                elif c == 0x65:
                    fx["name"] = p.split(b"\0")[0].decode("latin1").strip()
                elif c == 0x66:
                    fx["texture"] = p.split(b"\0")[0].decode("latin1").strip().lower()
                elif c == 0x67:
                    fx["emitters"].append(_emitter(b, ps, pe))
                elif c == 0x68:
                    fx["range"] = [round(_f(p, 0), 3), round(_f(p, 4), 3)]
            m = re.match(r"\s*(\d+)", fx["name"])
            fx["name_number"] = int(m.group(1)) if m else -1
            fx["kind"] = classify(fx["name"], fx["texture"])
            out.append(fx)
    return out


## Grobe Art fuer die Darstellung (aus Name/Textur) [P]
def classify(name, tex):
    n = name.lower()
    if "vybuch" in n or "explo" in n or "granat" in n or tex.startswith("d_explo"):
        return "explosion"
    if "ohen" in n or "fire" in n or "plamen" in n or "muzzle" in n or "vystrel" in n:
        return "fire"
    if "spark" in n or "skrat" in n or "odraz" in n or "kulka kov" in n or "bzrr" in n or "sparkles" in tex:
        return "sparks"
    if "voda" in n or "vodopad" in n or "water" in n or "kvapk" in n or "bubble" in n or "waterfall" in n:
        return "water"
    if "para" in n:
        return "steam"
    if "pisek" in n or "piesok" in n or "prach" in n or "hlina" in n or "bahno" in n or "sneh" in n or "trava" in n \
            or "piliny" in n or "listy" in n or "sut" in n or "drevo" in n or "beton" in n:
        return "dust"
    if "krv" in n or "blood" in tex:
        return "blood"
    return "smoke"


def main():
    raw = cm.read_file("tables/effects.def", ["others.DTA"])
    fxs = parse(raw)
    out_dir = os.path.join(cm.CACHE, "effects")
    tex_dir = os.path.join(out_dir, "particles")
    os.makedirs(tex_dir, exist_ok=True)
    want = {f["texture"] for f in fxs if f["texture"]}
    n_tex = 0
    try:
        from PIL import Image
        from dta_extract import Archive
        arc = Archive(os.path.join(cm.ORIG, "Maps.dta"))
        for e in arc.entries:
            f = e[0].replace("\\", "/").split("/")[-1].lower()
            if f in want:
                im = Image.open(io.BytesIO(arc.read(e))).convert("RGBA")
                im.save(os.path.join(tex_dir, os.path.splitext(f)[0] + ".png"))
                n_tex += 1
    except Exception as ex:  # Texturen optional, Tabelle trotzdem schreiben
        print("Partikeltexturen:", ex)
    with open(os.path.join(out_dir, "particles.json"), "w", encoding="utf-8") as fo:
        json.dump({"source": "TABLES\\effects.def (fmt_particles.py, Semantik [P] docs/status/b028.md)",
                   "format": 2, "effects": fxs}, fo, indent=1, ensure_ascii=False)
    print("Partikeleffekte: %d, Texturen: %d/%d -> %s" % (len(fxs), n_tex, len(want), out_dir))


if __name__ == "__main__":
    main()
