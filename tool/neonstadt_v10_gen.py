"""Erzeugt lib/games/pinball/neonstadt_v10.dart aus dem geprüften Laufplan (tool/data/neonstadt_v10_r04.json).

Probelauf für die Engine: Geometrie 1:1 aus dem Laufplan, Grafik vorerst Platzhalter.
Aufruf: python3 tool/neonstadt_v10_gen.py
"""
import json
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r04.json')
OUT = os.path.join(ROOT, 'lib', 'games', 'pinball', 'neonstadt_v10.dart')
R = 0.31  # halbe lichte Breite 0,62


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
    guide_idx = []  # Trennbleche und Gassen-Innenwände (für R07-Austausch)
    fl = d['flippers']

    def wall(p, bounce=0.35, visible=True, eps=0.006):
        walls.append((rdp([tuple(q[:2]) for q in p], eps), bounce, visible))

    # --- Abschusskanal R04: beide Schienen komplett aus dem Laufplan, fester Einlauf in G3
    sk = d['skill']
    left_rail = [tuple(p) for p in sk['rail_left_boundary_xy']]
    right_rail = [tuple(p) for p in sk['rail_right_boundary_xy']]
    wall([(9.91, 18.2)] + [p for p in left_rail if p[1] <= 16.65])
    # innen: die feste Engine-Wand endet bei y 4,6, darüber die R04-Innenschiene (x 9,29 → 9,25 verschmolzen)
    wall([(9.25, 4.6)] + [(min(p[0], 9.25), p[1]) for p in right_rail if p[1] <= 4.6])
    # Decke über G1/G2: von der Abschlusskappe bis an die Außenschiene (Randstreifen verschmolzen)
    apex = min(range(len(left_rail)), key=lambda i: left_rail[i][1])
    meet = next(p for p in left_rail[apex:] if p[1] >= 0.03)
    wall([(3.6, 0.7), (3.6, 0.03), meet])
    # Gassentrenner: G1/G2 dünn, G2/G3 als 0,08 breiter Block, G3-Schutzdreieck gefüllt
    wall([(4.275, 0.7), (4.275, 1.7)], bounce=0.4)
    sep = d['skill_solid_separators']
    wall(sep['G2_G3_divider_polygon_xy'] + [sep['G2_G3_divider_polygon_xy'][0]], bounce=0.4)
    g3 = sep['G3_guard_polygon_xy']
    wall(g3 + [g3[0]], bounce=0.4)
    wall([(3.11, 1.9), (3.45, 1.2), (3.6, 0.7)])
    # Feldkante von der R_A-Mündung bis an das G3-Ende (alte G3-Rechtswand entfällt)
    wall([(6.14, 1.9), right_rail[-1]])

    # --- Außenrand des Spielfelds oben links/rechts bis zu den A-Mündungen
    wall([(0.0316, 12.732), (0.0, 12.7), (0.0, 3.2), (0.2, 2.5), (0.8, 2.05), (1.6, 1.9), (2.49, 1.9)])
    wall([(6.76, 1.9), (7.65, 1.9), (8.45, 2.05), (9.05, 2.5), (9.25, 3.2)])

    # --- Rampenmündungen mit kurzem Hals und Rückwand (zu langsame Kugeln rollen zurück)
    # Engine-Modell (siehe ENGINE_VERTRAG): Fanglinie a–b quer zur Einlaufachse, Fang bei Überqueren in
    # Achsrichtung mit ≥ minSpeed; dahinter 0,5 tiefe Tasche (Seitenwände + Rückwand), Claude-Ergänzung.
    def make_ramp(r, gate=None, unit=None, path_src=None, exit_unit=None):
        path = [tuple(p[:2]) for p in (path_src or r['path_xyz'])]
        mx, my = r['mouth_xy'] if 'mouth_xy' in r else r['mouth_center_xy']
        if unit is None:
            sx, sy = path[min(6, len(path) - 1)]
            dx, dy = sx - mx, sy - my
            L = math.hypot(dx, dy)
            dx, dy = dx / L, dy / L
        else:
            dx, dy = unit
        if gate is None:
            nx, ny = -dy, dx
            if abs(my - 1.9) < 1e-6:
                nx, ny = 1.0, 0.0  # A-Mündungen liegen in der oberen Wand, die Wandenden sind waagrecht ±0,31
            a = (mx + nx * R, my + ny * R)
            b = (mx - nx * R, my - ny * R)
        else:
            a, b = tuple(gate[0]), tuple(gate[1])
        deep = 0.5
        a2 = (a[0] + dx * deep, a[1] + dy * deep)
        b2 = (b[0] + dx * deep, b[1] + dy * deep)
        pocket = rdp([a, a2, b2, b], 0.006)
        if exit_unit is not None:
            vx, vy = exit_unit[0] * 3.0, exit_unit[1] * 3.0  # analytische Endtangente aus dem Laufplan
        else:
            (ex0, ey0), (ex1, ey1) = path[-6], path[-1]
            el = math.hypot(ex1 - ex0, ey1 - ey0)
            vx, vy = (ex1 - ex0) / el * 3.0, (ey1 - ey0) / el * 3.0
        return pocket, (r['id'], d['rule_ids'][r['id']], a, b, dx, dy, rdp(path, 0.02), vx, vy)

    ramps = []
    b_pockets = []
    for r in d['routes']:
        pocket, spec = make_ramp(r)
        walls.append((pocket, 0.2, True))
        if r['id'] in ('L_B', 'R_B'):
            b_pockets.append(pocket)
        ramps.append(spec)

    # --- untere Gassen: Ausgassen-Außenwand, Führungsblech mit Pfosten, Innenwand Rücklaufgasse, Schürzenwand
    lanes = {l['id']: l for l in d['lower_lanes']}
    for side in ('L', 'R'):
        h0, h1 = halves(lanes[f'{side}_OUT']['corridor_polygon_xy'])
        out_outer, out_inner = (h0, h1) if side == 'L' else (h1, h0)
        wall(out_outer)
        div = next(v for v in d['lane_dividers'] if v['side'] == side)
        # R04: Wand = Mittellinie mit Breite 0, einschließlich der neuen Führung bis an den Rundfuß
        guide_idx.append(len(walls))
        wall(div['guide_centerline_xy'], bounce=0.3)
        px, py = div['post_xy']
        wall(circle(px, py, div['post_radius_we']), bounce=0.4, eps=0.0)
        # Innenwand der Ausgasse ab Ende des Führungsblechs bis zum Abfluss (unter den Flippern)
        # Ausgassen-Innenwand ab dem alten Führungsende (R03 y 14,807)
        end_y = 14.807
        wall([p for p in out_inner if p[1] >= end_y - 0.05])
        # Innenwand der Rücklaufgasse mit Schleuderbrücke (R04 return_guidance)
        br = next(x for x in d['return_guidance']['bridges'] if x['side'] == side)
        guide_idx.append(len(walls))
        wall(br['full_connected_inner_wall_xy'])

    # --- Rampenstützen als feste Pfosten
    # nur Bodenstützen; Wandhalter (wall_mounted_supports) haben laut R04 keinen Bodenkörper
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
    w('// GENERIERT von tool/neonstadt_v10_gen.py aus tool/data/neonstadt_v10_r04.json – nicht von Hand ändern.')
    w('// Neonstadt V10 (Laufplan P2 R04), Probelauf der Engine mit Platzhaltergrafik.')
    w('// ignore_for_file: always_specify_types, lines_longer_than_80_chars')
    w("import 'dart:ui' show Color;")
    w('')
    w("import 'pinball_layout.dart';")
    w('')
    w('/// Kern-Auswurf laut Laufplan: 9,5° nach links, 4 WE/s.')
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
    w('')
    # Nachtrag B (Cortana): Einlaufvarianten der inneren Rampen für den A/B-Vergleich
    def ramp_line(t, ms=5):
        (rid, rule, a, b, dx, dy, path, vx2, vy2) = t
        return f"RampSpec('{rule}', {pt(a)}, {pt(b)}, {dx:.4f}, {dy:.4f}, {pts(path)}, {vx2:.3f}, {vy2:.3f}, points: 1000, minSpeed: {ms}, name: '{names[rule]}')"
    def wall_line(pk):
        return f'WallSpec({pts(pk)}, bounce: 0.2)'
    routes = {r['id']: r for r in d['routes']}
    # Variante: (zusätzliche Taschen, Ersatz-Rampen je ID, Fangschwellen je ID)
    r06 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r06_b.json')))
    ra = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r06_ra.json')))['replace_route_only']
    def b_set(key):
        out = []
        for v in r06['variants'][key]:
            _, t = make_ramp(routes[v['id']], gate=v['entry_gate_xy'], unit=v['entry_unit_vector_xy'], path_src=v['path_xyz'])
            out.append((t, v['minSpeed_along_we_s']))
        return out
    r04_ra = next(t for t in ramps if t[0] == 'R_A')
    _, ra_new = make_ramp(ra, unit=(r04_ra[4], r04_ra[5]), path_src=ra['path_xyz'], exit_unit=ra['exit_unit_vector_xy'])
    control = b_set('R06_control_R05B_no_pocket')
    variants = {
        'R05B-K': ([], control),
        'R06': ([], b_set('R06_conservative')),
        'R05B-K + R_A neu': ([], control + [(ra_new, 5)]),
    }
    def ramp_line(t, ms=5):
        (rid, rule, a, b, dx, dy, path, vx2, vy2) = t
        return f"RampSpec('{rule}', {pt(a)}, {pt(b)}, {dx:.4f}, {dy:.4f}, {pts(path)}, {vx2:.3f}, {vy2:.3f}, points: 1000, minSpeed: {ms}, name: '{names[rule]}')"
    def wall_line(pk):
        return f'WallSpec({pts(pk)}, bounce: 0.2)'
    w('/// Taschenwände der inneren Rampen in R04 (zum Austauschen in den Varianten).')
    w('const neonV10R04BPockets = [' + ', '.join(wall_line(p) for p in b_pockets) + '];')
    w('')
    w('/// Varianten R06: zusätzliche Taschen und Ersatz-Rampen (je ID). B-Taschen entfallen (Freigabe Cortana).')
    w('const neonV10BVariants = <String, (List<WallSpec>, List<RampSpec>)>{')
    for k, (pk, rs) in variants.items():
        w(f"  '{k}': ([{', '.join(wall_line(p) for p in pk)}], [{', '.join(ramp_line(t, ms) for t, ms in rs)}]),")
    w('};')
    w('')
    def wl(p, bounce, vis):
        extra = '' if bounce == 0.35 else f', bounce: {bounce}'
        extra += '' if vis else ', visible: false'
        return f'WallSpec({pts(p)}{extra})'
    w('/// Trennbleche und Gassen-Innenwände des Tisches (R04), zum Austauschen gegen R07.')
    w('const neonV10GuideWalls = [' + ', '.join(wl(*walls[i]) for i in guide_idx) + '];')
    g7 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r07_guide.json')))
    r07 = []
    for div in g7['replace_lane_dividers_only']:
        r07.append(wl(rdp([tuple(q[:2]) for q in div['guide_centerline_xy']], 0.006), 0.3, True))
    for br in g7['replace_return_guidance_only']['bridges']:
        r07.append(wl(rdp([tuple(q[:2]) for q in br['full_connected_inner_wall_xy']], 0.006), 0.35, True))
    w('/// R07: neue Führung (Hermite bis zum R04-Endpunkt) und um 0,10 gekürzte Innenwand, beide Seiten.')
    w('const neonV10R07GuideWalls = [' + ', '.join(r07) + '];')
    g8 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r08_guide.json')))
    r08 = [wl(rdp([tuple(q[:2]) for q in div['guide_centerline_xy']], 0.006), 0.3, True) for div in g8['replace_lane_dividers_only']]
    r08 += r07[2:]  # Innenwände exakt R07
    w('')
    w('/// R08: sanftere obere Führung (Spline y 12,99–14,54), Endbogen und Innenwand wie R07.')
    w('const neonV10R08GuideWalls = [' + ', '.join(r08) + '];')
    g9 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r09_guide.json')))
    g10 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r10_la.json')))
    r04_la = next(t for t in ramps if t[0] == 'L_A')
    for key, label in (('R10A_off030_preferred', 'R10A'), ('R10B_off034_diagnostic', 'R10B')):
        rr = g10['variants'][key]['replace_route_only']
        _, la = make_ramp(rr, unit=(r04_la[4], r04_la[5]), path_src=rr['path_xyz'], exit_unit=rr['exit_unit_vector_xy'])
        w('')
        w(f'/// {label}: L_A-Endpfad mit Einmündung in L_IN und analytischer Austrittstangente (Cortana R10), Fanglinie wie R04.')
        w(f'const neonV10{label}RampLA = {ramp_line(la, 5)};')
    g11 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r11a_lb.json')))
    ctrl_lb = next(v for v in r06['variants']['R06_control_R05B_no_pocket'] if v['id'] == 'L_B')
    rr = dict(routes['L_B'])
    rr.update(g11['replace_LB_route_fields_only'])
    _, lb11 = make_ramp(rr, gate=ctrl_lb['entry_gate_xy'], unit=ctrl_lb['entry_unit_vector_xy'], path_src=rr['path_xyz'],
                        exit_unit=g11['replace_LB_route_fields_only']['exit_unit_vector_xy'])
    w('')
    w('/// R11A: L_B-Pfadende mit stetiger Ausfahrt auf der L_IN-Mittellinie (Cortana), Fanglinie und minSpeed wie R10A.')
    w(f"const neonV10R11ARampLB = {ramp_line(lb11, ctrl_lb['minSpeed_along_we_s'])};")
    for key, label in (('R09A_preferred', 'R09A'), ('R09B_diagnostic_only', 'R09B')):
        r09 = [wl(rdp([tuple(q[:2]) for q in div['guide_centerline_xy']], 0.006), 0.3, True)
               for div in g9['variants'][key]['replace_lane_dividers_only']]
        r09 += r07[2:]  # Innenwände exakt R07
        w('')
        w(f'/// {label}: lokale Außenführung +0,09 (Cortana R09), Endbogen und Innenwand wie R07.')
        w(f'const neonV10{label}GuideWalls = [' + ', '.join(r09) + '];')
        if label == 'R09B':
            g12 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r12_walls.json')))
            for k12 in ('R12A', 'R12B', 'R12C'):
                lw = [tuple(q[:2]) for q in g12['variants'][k12]['left_wall_raw_xy']]
                rw = [(9.25 - x, y) for x, y in lw]
                lr, rr_ = rdp(lw, 0.006), rdp(rw, 0.006)
                ref = [tuple(q) for q in g12['variants'][k12]['left_wall_rdp_exact_xy']]
                same = len(ref) == len(lr) and all(abs(a[0]-b[0]) < 1e-9 and abs(a[1]-b[1]) < 1e-9 for a, b in zip(ref, lr))
                print(k12, 'RDP-Punkte', len(lr), 'gleich Cortana' if same else 'ABWEICHUNG zu Cortana')
                r12 = r09[:2] + [wl(lr, 0.35, True), wl(rr_, 0.35, True)]
                w('')
                w(f'/// {k12}: Gassen-Innenwand lokal eingeschoben (Cortana R12), Führung R09B, sonst R11A.')
                w(f'const neonV10{k12}GuideWalls = [' + ', '.join(r12) + '];')
                if k12 == 'R12C':
                    # Diagnosearm: R12C nur links, rechte Innenwand wie R11A
                    w('')
                    w('/// R12C-L: Innenwand R12C nur links (Diagnose R13), rechts R11A.')
                    w('const neonV10R12CLGuideWalls = [' + ', '.join(r09[:2] + [wl(lr, 0.35, True), r09[3]]) + '];')
            g13 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r13_walls.json')))
            for k13 in ('R13A', 'R13B', 'R13C'):
                lw = [tuple(q[:2]) for q in g13['variants'][k13]['left_wall_raw_xy']]
                rw = [(9.25 - x, y) for x, y in lw]
                lr, rr_ = rdp(lw, 0.006), rdp(rw, 0.006)
                ref = [tuple(q) for q in g13['variants'][k13]['left_wall_rdp_exact_xy']]
                refr = [tuple(q) for q in g13['variants'][k13]['right_wall_rdp_rounded_xy']]
                same = len(ref) == len(lr) and all(abs(a[0]-b[0]) < 1e-9 and abs(a[1]-b[1]) < 1e-9 for a, b in zip(ref, lr))
                dr = max(max(abs(a[0]-b[0]), abs(a[1]-b[1])) for a, b in zip(refr, rr_)) if len(refr) == len(rr_) else None
                print(k13, 'RDP-Punkte', len(lr), 'gleich Cortana' if same else 'ABWEICHUNG zu Cortana', 'rechts max', dr)
                r13 = r09[:2] + [wl(lr, 0.35, True), wl(rr_, 0.35, True)]
                w('')
                w(f'/// {k13}: Gassen-Innenwand früher/begrenzt (Cortana R13), Führung R09B, sonst R11A.')
                w(f'const neonV10{k13}GuideWalls = [' + ', '.join(r13) + '];')
                if k13 == 'R13A':
                    r13a_inner = r13[2:]
            # R15 (Cortana): nur W25/W26 Punkte 17–19 geändert, Varianten A/B; Basis gegen R09B-Außenführung geprüft
            g15 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r15_guides.json')))
            base_ok = all(wl([tuple(q) for q in g15['variants']['base'][wn]], 0.3, True) == r09[i] for i, wn in ((0, 'W25'), (1, 'W26')))
            print('R15 Basis W25/W26 gleich R09B-Außenführung:', base_ok)
            for k15 in ('A', 'B'):
                v15 = g15['variants'][k15]
                g = [wl([tuple(q) for q in v15['W25']], 0.3, True), wl([tuple(q) for q in v15['W26']], 0.3, True)] + r13a_inner
                w('')
                w(f'/// R15{k15}: Außenführung W25/W26 nur Punkte 17–19 geändert (Cortana R15), Innenwände R13A.')
                w(f'const neonV10R15{k15}GuideWalls = [' + ', '.join(g) + '];')
            # R16 (Cortana): nur W25/W26 Punkte 18/19, Segment 16 unverändert
            g16 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r16_guides.json')))
            base16 = all(wl([tuple(q) for q in g16['variants']['base'][wn]], 0.3, True) == r09[i] for i, wn in ((0, 'W25'), (1, 'W26')))
            print('R16 Basis W25/W26 gleich R09B-Außenführung:', base16)
            for k16 in ('R16A', 'R16B'):
                v16 = g16['variants'][k16]
                g = [wl([tuple(q) for q in v16['W25']], 0.3, True), wl([tuple(q) for q in v16['W26']], 0.3, True)] + r13a_inner
                w('')
                w(f'/// {k16}: Außenführung W25/W26 nur Punkte 18/19 geändert (Cortana R16), Innenwände R13A.')
                w(f'const neonV10{k16}GuideWalls = [' + ', '.join(g) + '];')
            # R17 (Cortana): Isolation P18 (A) bzw. P19 (B/C), Segment 16 und P17 unverändert
            g17 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r17_guides.json')))
            base17 = all(wl([tuple(q) for q in g17['variants']['base'][wn]], 0.3, True) == r09[i] for i, wn in ((0, 'W25'), (1, 'W26')))
            print('R17 Basis W25/W26 gleich R09B-Außenführung:', base17)
            for k17 in ('R17A', 'R17B', 'R17C'):
                v17 = g17['variants'][k17]
                g = [wl([tuple(q) for q in v17['W25']], 0.3, True), wl([tuple(q) for q in v17['W26']], 0.3, True)] + r13a_inner
                w('')
                w(f'/// {k17}: Außenführung W25/W26 isoliert geändert (Cortana R17), Innenwände R13A.')
                w(f'const neonV10{k17}GuideWalls = [' + ', '.join(g) + '];')
            # R18 (Cortana): nur P18 in drei Zwischenstufen
            g18 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r18_guides.json')))
            base18 = all(wl([tuple(q) for q in g18['variants']['base'][wn]], 0.3, True) == r09[i] for i, wn in ((0, 'W25'), (1, 'W26')))
            print('R18 Basis W25/W26 gleich R09B-Außenführung:', base18)
            for k18 in ('R18A', 'R18B', 'R18C'):
                v18 = g18['variants'][k18]
                g = [wl([tuple(q) for q in v18['W25']], 0.3, True), wl([tuple(q) for q in v18['W26']], 0.3, True)] + r13a_inner
                w('')
                w(f'/// {k18}: Außenführung W25/W26 nur P18 (Cortana R18), Innenwände R13A.')
                w(f'const neonV10{k18}GuideWalls = [' + ', '.join(g) + '];')
            # R20 (Cortana): Zwischenstütze zwischen P17/P18 (R20A) und zwei kollinear geteilte Kontrollen gleicher Segmentzahl
            g20 = json.load(open(os.path.join(ROOT, 'tool', 'data', 'neonstadt_v10_r20_guides.json')))
            base20 = all(wl([tuple(q) for q in g20['variants']['base'][wn]], 0.3, True) == r09[i] for i, wn in ((0, 'W25'), (1, 'W26')))
            r17a20 = all(wl([tuple(q) for q in g20['variants']['R17A'][wn]], 0.3, True) == wl([tuple(q) for q in g17['variants']['R17A'][wn]], 0.3, True) for wn in ('W25', 'W26'))
            print('R20 Basis W25/W26 gleich R09B-Außenführung:', base20, '| R20-R17A gleich R17A:', r17a20)
            for k20, c20 in (('R20A', 'R20A'), ('R20_CTRL_BasisSplit', 'R20KBasis'), ('R20_CTRL_R17ASplit', 'R20KR17A')):
                v20 = g20['variants'][k20]
                g = [wl([tuple(q) for q in v20['W25']], 0.3, True), wl([tuple(q) for q in v20['W26']], 0.3, True)] + r13a_inner
                w('')
                w(f'/// {k20}: Außenführung W25/W26 mit Stützpunkt bei x 2,682 (Cortana R20), Innenwände R13A.')
                w(f'const neonV10{c20}GuideWalls = [' + ', '.join(g) + '];')
            roof = g13['independent_G2G3_roof_trial']
            tr = [tuple(q[:2]) for q in roof['replace_only_G2G3_trenner_block']]
            gd = [tuple(q[:2]) for q in roof['replace_only_G3_schutzdreieck']]
            w('')
            w('/// G2/G3-Dachkandidat (Cortana R13, unabhängig): Trennerblock und G3-Schutzdreieck mit Gefälle nach G2.')
            w(f'const neonV10DachG2G3Trenner = {wl(tr, 0.4, True)};')
            w(f'const neonV10DachG3Schutz = {wl(gd, 0.4, True)};')
            # Dach-Nachtrag R13: O = offener Zug ohne Schienenkanten, B = geschlossen mit bounce 0,35
            w('')
            w('/// Dach-O (Cortana R13-Nachtrag): offener Zug (5,015/1,7) → (5,015/0,685) → (5,488/0,595), keine Kante auf der Skill-Schiene.')
            w(f'const neonV10DachOSchutz = {wl([gd[-2], gd[0], gd[1]], 0.4, True)};')
            w('/// Dach-B (Cortana R13-Nachtrag, Diagnose): bisheriges geschlossenes Schutzdreieck, bounce 0,35 wie die Schiene.')
            w(f'const neonV10DachBSchutz = {wl(gd, 0.35, True)};')
            w('/// Dach-O2 (Cortana): nur die Dachkante (5,015/0,685) → (5,488/0,595), Senkrechte nur vom Trenner.')
            w(f'const neonV10DachO2Schutz = {wl([gd[0], gd[1]], 0.4, True)};')
            # Dach-O3: Endpunkt auf der Schiene um 0,02/0,04 verschoben (oben = Richtung (5,591/0,506), unten = Richtung (5,393/0,694)),
            # volle Genauigkeit, damit der Punkt auf der Schienenlinie liegt (Abstand ≤ 1,4e-7).
            import math as _m
            _V, _A, _B = (5.488, 0.595), (5.591, 0.506), (5.393, 0.694)
            def _al(P, Q, d):
                L = _m.hypot(Q[0] - P[0], Q[1] - P[1])
                return (round(P[0] + (Q[0] - P[0]) / L * d, 6), round(P[1] + (Q[1] - P[1]) / L * d, 6))
            for _lab, _Q, _d in (('O3Oben02', _A, 0.02), ('O3Oben04', _A, 0.04), ('O3Unten02', _B, 0.02), ('O3Unten04', _B, 0.04)):
                _P = _al(_V, _Q, _d)
                w(f'/// Dach-{_lab}: nur Dachkante (5,015/0,685) → ({_P[0]}/{_P[1]}), Endpunkt auf der Schiene verschoben.')
                w(f'const neonV10Dach{_lab}Schutz = WallSpec([Pt(5.015, 0.685), Pt({_P[0]}, {_P[1]})], bounce: 0.4);')
            w('/// Dach-O4: Trenner und Dachkante als ein zusammenhängender Zug, ohne Trenner-Senkrechte x 5,015 (bounce 0,40 wie beide Teile).')
            w('const neonV10DachO4Zug = WallSpec([Pt(5.015, 1.7), Pt(4.935, 1.7), Pt(4.935, 0.7), Pt(5.015, 0.685), Pt(5.488, 0.595)], bounce: 0.4);')
            w('')
            w('/// Arbeitsbasis auf dem Testzweig (Nutzerfreigabe 07.12.2026 über Cortana): Außenführung R17A (nur P18 auf 14,818),')
            w('/// Innenwände R13A, Rampen R11A, G2/G3-Dach O4. Der Dachzug ersetzt den alten Trennerblock; das alte Schutzdreieck entfällt.')
            w('/// Vorher (05.12.2026): R13A+O4, bleibt als eingefrorene Kontrolle neonV10KontrolleGuideWalls.')
            w('const neonV10ArbeitsbasisGuideWalls = neonV10R17AGuideWalls;')
            w('const neonV10KontrolleGuideWalls = neonV10R13AGuideWalls;')
            w('const neonV10ArbeitsbasisDach = neonV10DachO4Zug;')
            w('/// Diagnose: R13A-Geometrie, Trenner und Schutzdreieck in umgekehrter Punktreihenfolge (gleiche Kanten, andere Fixture-Reihenfolge).')
            w('const neonV10DiagTrennerRev = WallSpec([Pt(4.935, 0.7), Pt(4.935, 1.7), Pt(5.015, 1.7), Pt(5.015, 0.7), Pt(4.935, 0.7)], bounce: 0.4);')
            w('const neonV10DiagSchutzRev = WallSpec([Pt(5.015, 0.7), Pt(5.015, 1.7), Pt(5.021, 1.564), Pt(5.039, 1.428), Pt(5.068, 1.298), Pt(5.11, 1.167), Pt(5.163, 1.041), Pt(5.228, 0.92), Pt(5.303, 0.806), Pt(5.387, 0.7), Pt(5.015, 0.7)], bounce: 0.4);')
            w('/// Diagnose: Dach-O2-Geometrie mit 9 unerreichbaren Füllkanten im geschlossenen Inneren, damit Fixture-Zahl und -Lage wie R13A (10 Kanten).')
            w('const neonV10DiagO2Fuell = WallSpec([Pt(5.015, 0.685), Pt(5.488, 0.595), Pt(5.03, 0.8), Pt(5.05, 0.85), Pt(5.03, 0.9), Pt(5.05, 0.95), Pt(5.03, 1.0), Pt(5.05, 1.05), Pt(5.03, 1.1), Pt(5.05, 1.15), Pt(5.03, 1.2)], bounce: 0.4);')
    open(OUT, 'w').write('\n'.join(lines) + '\n')
    print('geschrieben', OUT, len(walls), 'Wände')


if __name__ == '__main__':
    main()
