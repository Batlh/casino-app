"""Erzeugt lib/games/pinball/neonstadt_v10.dart aus dem geprüften Laufplan (tool/data/neonstadt_v10_r03.json).

Probelauf für die Engine: Geometrie 1:1 aus dem Laufplan, Grafik vorerst Platzhalter.
Aufruf: python3 tool/neonstadt_v10_gen.py
"""
import json
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r03.json')
OUT = os.path.join(ROOT, 'lib', 'games', 'pinball', 'neonstadt_v10.dart')
R = 0.31  # halbe lichte Breite 0,62
# Die Innenkante der Rücklaufgasse läuft in R03 bis an die Flipperachse und würde den Flipper blockieren.
# Engine-Anpassung: Innenwand endet bei y 14,3 (Probelauf 3: bei 14,8 klemmt die Kugel zwischen Wandende und Fußblech).
INNER_END = 14.3


def rdp(pts, eps):
    if len(pts) < 3:
        return pts
    if pts[0] == pts[-1] or math.dist(pts[0], pts[-1]) < 1e-9:
        # geschlossener Zug: am entferntesten Punkt teilen
        k = max(range(len(pts)), key=lambda i: math.dist(pts[0], pts[i]))
        return rdp(pts[:k + 1], eps)[:-1] + rdp(pts[k:], eps)
    (x0, y0), (x1, y1) = pts[0], pts[-1]
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy) or 1e-9
    best, idx = -1, 0
    for i in range(1, len(pts) - 1):
        px, py = pts[i]
        d = abs(dy * px - dx * py + x1 * y0 - y1 * x0) / L
        if d > best:
            best, idx = d, i
    if best > eps:
        return rdp(pts[:idx + 1], eps)[:-1] + rdp(pts[idx:], eps)
    return [pts[0], pts[-1]]


def pt(p):
    return f'Pt({p[0]:.3f}, {p[1]:.3f})'


def pts(lst):
    return '[' + ', '.join(pt(p) for p in lst) + ']'


def halves(poly):
    n = len(poly) // 2
    return poly[:n], poly[n:][::-1]


def circle(cx, cy, r, n=8):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n + 1)]


def main():
    d = json.load(open(DATA))
    walls = []  # (punkte, bounce, sichtbar)
    fl = d['flippers']

    def wall(p, bounce=0.35, visible=True, eps=0.006):
        walls.append((rdp([tuple(q[:2]) for q in p], eps), bounce, visible))

    # --- Abschusskanal: außen x 9,91 bis oben, innen ab der Engine-Bahn (9,25 / 4,6) bis zu den Gassen
    outer, inner = halves(d['skill']['corridor_polygon_xy'])
    # außen: Kanalwand x 9,91 ab dem Federboden, oben im Bogen nach links bis über G1, dann Abschlusskappe
    wall([(9.91, 18.2)] + [p for p in outer if p[1] <= 16.65] + [(3.6, 0.03), (3.6, 0.7)])
    # innen: die feste Engine-Wand endet bei y 4,6; ab dort weiter hoch bis y 0,65 und nach links bis G3 (x 5,635),
    # die Gassen bleiben von oben offen (Auswahl über die Abschussstärke)
    wall([(9.25, 4.6)] + [(min(p[0], 9.25), p[1]) for p in inner if p[1] <= 4.6 and p[0] >= 5.63])
    # Gassen G1–G3 (Trennwände) und Übergang zu den A-Mündungen
    for x in (4.275, 4.975):
        wall([(x, 0.7), (x, 1.7)], bounce=0.4)
    wall([(3.11, 1.9), (3.45, 1.2), (3.6, 0.7)])
    wall([(6.14, 1.9), (5.8, 1.2), (5.65, 0.7), (5.65, 0.65)])

    # --- Außenrand des Spielfelds oben links/rechts bis zu den A-Mündungen
    wall([(0.0316, 12.732), (0.0, 12.7), (0.0, 3.2), (0.2, 2.5), (0.8, 2.05), (1.6, 1.9), (2.49, 1.9)])
    wall([(6.76, 1.9), (7.65, 1.9), (8.45, 2.05), (9.05, 2.5), (9.25, 3.2)])

    # --- Rampenmündungen mit kurzem Hals und Rückwand (zu langsame Kugeln rollen zurück)
    ramps = []
    for r in d['routes']:
        path = [tuple(p[:2]) for p in r['path_xyz']]
        mx, my = r['mouth_xy']
        # Einfahrrichtung aus den ersten Punkten
        sx, sy = path[min(6, len(path) - 1)]
        dx, dy = sx - mx, sy - my
        L = math.hypot(dx, dy)
        dx, dy = dx / L, dy / L
        nx, ny = -dy, dx
        if abs(my - 1.9) < 1e-6:
            nx, ny = 1.0, 0.0  # A-Mündungen liegen in der oberen Wand, die Wandenden sind waagrecht ±0,31
        a = (mx + nx * R, my + ny * R)
        b = (mx - nx * R, my - ny * R)
        deep = 0.5
        a2 = (a[0] + dx * deep, a[1] + dy * deep)
        b2 = (b[0] + dx * deep, b[1] + dy * deep)
        wall([a, a2, b2, b], bounce=0.2)
        # Ausfahrt: letzte Richtung, 3 WE/s
        (ex0, ey0), (ex1, ey1) = path[-6], path[-1]
        el = math.hypot(ex1 - ex0, ey1 - ey0)
        vx, vy = (ex1 - ex0) / el * 3.0, (ey1 - ey0) / el * 3.0
        ramps.append((r['id'], d['rule_ids'][r['id']], a, b, dx, dy, rdp(path, 0.02), vx, vy))

    # --- untere Gassen: Ausgassen-Außenwand, Führungsblech mit Pfosten, Innenwand Rücklaufgasse, Schürzenwand
    lanes = {l['id']: l for l in d['lower_lanes']}
    for side in ('L', 'R'):
        h0, h1 = halves(lanes[f'{side}_OUT']['corridor_polygon_xy'])
        out_outer, out_inner = (h0, h1) if side == 'L' else (h1, h0)
        wall(out_outer)
        div = next(v for v in d['lane_dividers'] if v['side'] == side)
        g = div['guide_polygon_xy']
        wall(g + [g[0]], bounce=0.3)
        px, py = div['post_xy']
        wall(circle(px, py, div['post_radius_we']), bounce=0.4, eps=0.0)
        # Innenwand der Ausgasse ab Ende des Führungsblechs bis zum Abfluss (unter den Flippern)
        cl = div['guide_centerline_xy']
        end_y = cl[-1][1]
        wall([p for p in out_inner if p[1] >= end_y - 0.05])
        in_a, in_b = halves(lanes[f'{side}_IN']['corridor_polygon_xy'])
        # Innenkante = Seite zur Schleuder: links die zweite Hälfte, rechts die erste
        inner_edge = in_b if side == 'L' else in_a
        relief = next(w for w in d['wall_relief_windows'] if w['lane'] == f'{side}_IN')
        lo, hi = relief['y_we']
        if relief['side'] == 'inner':
            wall([p for p in inner_edge if hi <= p[1] <= INNER_END])
        else:
            # gespiegelt zur linken Seite: Innenwand erst unter der Schleuderspitze (y 12,52) beginnen,
            # sonst klemmt die Kugel zwischen Wandanfang und Schleuder (Probelauf 1: Hänger bei 6,99/12,45)
            start = next(w for w in d['wall_relief_windows'] if w['lane'] == 'L_IN')['y_we'][1]
            wall([p for p in inner_edge if start <= p[1] <= INNER_END])

    # --- Ergänzung Claude zu R03: Gassenführung bis an den runden Flipperfuß (r 0,2) verlängern.
    # Endpunkt 0,25 von der Achse unter −0,55 rad vom Scheitel: links der oberen Fußecke im
    # angehobenen Zustand (−0,45 rad), also nie im Schwenkbereich, und auf Scheitelhöhe (keine Mulde).
    for div in d['lane_dividers']:
        ex, ey = div['guide_centerline_xy'][-1]
        piv = next(f['pivot'] for f in fl if (f['dir'] > 0) == (div['side'] == 'L'))
        sgn = 1 if div['side'] == 'L' else -1
        phi = -0.55
        end = (piv[0] + sgn * 0.25 * math.sin(phi), piv[1] - 0.25 * math.cos(phi))
        wall([(ex, ey), end], eps=0.0)

    # --- Rampenstützen als feste Pfosten
    for s in d['supports']:
        wall(circle(s['xy'][0], s['xy'][1], s['radius']), bounce=0.3, visible=False, eps=0.0)

    # --- Kern: fester Turm
    core = d['core']
    cx, cy = core['center']
    wall(circle(cx, cy, core['body_radius'], 16), bounce=0.3, eps=0.0)

    fs = d['flipper_settings']
    fl = [f for f in d['flippers']]
    lines = []
    w = lines.append
    w('// GENERIERT von tool/neonstadt_v10_gen.py aus tool/data/neonstadt_v10_r03.json – nicht von Hand ändern.')
    w('// Neonstadt V10 (Laufplan P2 R03), Probelauf der Engine mit Platzhaltergrafik.')
    w('// ignore_for_file: always_specify_types, lines_longer_than_80_chars')
    w("import 'dart:ui' show Color;")
    w('')
    w("import 'pinball_layout.dart';")
    w('')
    w('/// Kern-Auswurf laut Laufplan: 11° nach links, 4 WE/s.')
    vx, vy = core['velocity_we_s']
    mouth_y = cy + core['body_radius'] + 0.22 + 0.01
    w(f'const neonV10CoreEject = ({vx:.4f}, {vy:.4f});')
    w('')
    w('const neonstadtV10Table = TableSpec(')
    w("  id: 'neonstadt_v10',")
    w("  name: 'Neonstadt V10',")
    w("  blurb: 'Probelauf: vier Rampen, zwei Zielbänke und der Kern',")
    w('  theme: TableTheme(')
    w('    top: Color(0xFF0A1220),')
    w('    mid: Color(0xFF101B2C),')
    w('    bottom: Color(0xFF080E19),')
    w('    wall: Color(0xFFC9D6E3),')
    w('    bumper: Color(0xFF43F4FF),')
    w('    sling: Color(0xFFFF397E),')
    w('    flipper: Color(0xFFF4F02B),')
    w('    accent: Color(0xFFF4F02B),')
    w('    light: Color(0xFFF4F02B),')
    w('    ramp: Color(0xFF43F4FF),')
    w('    dmd: Color(0xFFF4F02B),')
    w("    art: 'none',")
    w('  ),')
    w('  walls: [')
    for p, bounce, vis in walls:
        extra = '' if bounce == 0.35 else f', bounce: {bounce}'
        extra += '' if vis else ', visible: false'
        w(f'    WallSpec({pts(p)}{extra}),')
    w('  ],')
    w('  flippers: [')
    for f in fl:
        px, py = f['pivot']
        w(f"    FlipperSpec(Pt({px:.6f}, {py:.3f}), {f['dir']}, length: {fs['length']}, rest: {fs['rest']}, up: {fs['up']}),")
    w('  ],')
    w('  bumpers: [' + ', '.join(f"BumperSpec({b['xy'][0]}, {b['xy'][1]}, radius: {b['r']})" for b in d['bumpers']) + '],')
    w('  slings: [' + ', '.join(f"SlingSpec({pt(s['polygon'][0])}, {pt(s['polygon'][1])}, {pt(s['polygon'][2])})" for s in d['slings']) + '],')
    w('  lanes: [' + ', '.join(f"LaneSpec({l['center_x']}, {(l['y_start'] + l['y_exit']) / 2}, group: 'top', halfWidth: 0.31)" for l in d['lanes']) + '],')
    banks = {}
    for t in d['targets']:
        banks.setdefault(t['bank_id'], []).append(t)
    tb = []
    for bid, ts in banks.items():
        rid = d['rule_ids'][f'{bid}_bank']
        tb.append(f"TargetBankSpec('{rid}', [{', '.join(pt(t['xy']) for t in ts)}], angle: {ts[0]['angle']}, length: {ts[0]['width']})")
    w('  targets: [' + ', '.join(tb) + '],')
    w(f"  saucers: [SaucerSpec('core', {cx}, {mouth_y:.3f}, {vx:.4f}, {vy:.4f}, lock: true)],")
    w('  locksForMultiball: 99,')
    w('  ramps: [')
    names = {'links': 'Außenrampe links', 'links_innen': 'Pinke Rampe', 'rechts_innen': 'Cyane Rampe', 'rechts': 'Außenrampe rechts'}
    for (rid, rule, a, b, dx, dy, path, vx2, vy2) in ramps:
        w(f"    RampSpec('{rule}', {pt(a)}, {pt(b)}, {dx:.4f}, {dy:.4f}, {pts(path)}, {vx2:.3f}, {vy2:.3f}, points: 1000, minSpeed: 5, name: '{names[rule]}'),")
    w('  ],')
    w('  missions: [')
    w("    MissionSpec('Einloggen: alle drei Gassen', MissionKind.lanes, 1, id: 'top'),")
    w("    MissionSpec('Rampen 4 mal', MissionKind.anyRamp, 4),")
    w("    MissionSpec('Zielbänke: 6 Treffer', MissionKind.targets, 6),")
    w("    MissionSpec('Kern: 3 Kugeln', MissionKind.lock, 3),")
    w('  ],')
    w(');')
    open(OUT, 'w').write('\n'.join(lines) + '\n')
    print('geschrieben', OUT, len(walls), 'Wände')


if __name__ == '__main__':
    main()
