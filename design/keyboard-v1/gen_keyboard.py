#!/usr/bin/env python3
"""Generate PaperCalc keyboard v1 layout diagrams (SVG + index.html) for 3 iPhone sizes.

Run:  python gen_keyboard.py        (writes into this folder)
No third-party deps. Single source of truth for key layout = PAGES / PERSISTENT / OPROW below.
Thumb-zone numbers are heuristics (see README in layout.md), not measured data.
"""
import math, html, pathlib

OUT = pathlib.Path(__file__).parent

# ---- device specs (points). kb_key_h = key height used for the keyboard ----
DEVICES = {
    "iphone-se":      dict(name="iPhone SE (3rd gen)", w=375, h=667, status=20, bottom_safe=0,  key_h=44, gap=5, pad=5, tab_h=30),
    "iphone-16":      dict(name="iPhone 16",           w=393, h=852, status=54, bottom_safe=34, key_h=50, gap=6, pad=6, tab_h=34),
    "iphone-16-pro-max": dict(name="iPhone 16 Pro Max", w=440, h=956, status=59, bottom_safe=34, key_h=54, gap=6, pad=6, tab_h=34),
}
COLS = 6
TABS = ["基础", "函数", "微积分", "矩阵·统计", "变量"]

# key = (label, kind, variants)   kind: num op struct fn var ctl eq lock empty
def K(l, kind="fn", v=""): return (l, kind, v)
E = K("", "empty")
PAGES = {
    "基础": [
        [K("▭/▭","struct"), K("xⁿ","struct"), K("x²","struct"), K("7","num"), K("8","num"), K("9","num")],
        [K("√","struct"), K("ⁿ√","struct"), K("|x|","struct"), K("4","num"), K("5","num"), K("6","num")],
        [K("π","fn"), K("e","fn"), K("%","fn"), K("1","num"), K("2","num"), K("3","num")],
        [K("×10ⁿ","fn"), K("x⁻¹","fn"), K("n!","fn"), K("0","num"), K(".","num"), K("(−)","num")],
    ],
    "函数": [
        [K("sin","fn","sin⁻¹ sinh sinh⁻¹"), K("cos","fn","cos⁻¹ cosh cosh⁻¹"), K("tan","fn","tan⁻¹ tanh tanh⁻¹"), K("log","fn","ln logₐ log₂"), K("logₐ","struct"), K("eˣ","fn")],
        [K("10ˣ","fn"), K("nPr","fn"), K("nCr","fn"), K("mod","fn"), K("|x|","struct"), K("n!","fn")],
        [K("π","fn"), K("e","fn"), K("%","fn"), K("x⁻¹","fn"), K("×10ⁿ","fn"), K("Rand","lock")],
        [K("⌊x⌋","lock"), K("⌈x⌉","lock"), K("gcd","lock"), K("lcm","lock"), E, E],
    ],
    "微积分": [
        [K("∫ₐᵇ","struct"), K("∫","struct"), K("Σ","struct"), K("d/dx","struct"), K("lim","lock"), K("∞","fn")],
        [K("x","var"), K("y","var"), K("z","var"), K("t","var"), K("θ","var"), K("dx","fn")],
        [E, E, E, E, E, E],
        [E, E, E, E, E, E],
    ],
    "矩阵·统计": [
        [K("[ ]","lock"), K("det","lock"), K("Aᵀ","lock"), K("x̄","lock"), K("σ","lock"), K("n","lock")],
        [E]*6, [E]*6, [E]*6,
    ],
    "变量": [
        [K("A","var"), K("B","var"), K("C","var"), K("D","var"), K("E","var"), K("F","var")],
        [K("x","var"), K("y","var"), K("z","var"), K("STO→","ctl"), K("RCL","ctl"), K("Clr","ctl")],
        [E]*6, [E]*6,
    ],
}
OPROW = [K("(","op"), K(")","op"), K("+","op"), K("−","op"), K("×","op"), K("÷","op")]
PERSIST = [K("←","ctl"), K("→","ctl"), K("ANS","ctl"), K("⌫","ctl","长按连删"), K("AC","ctl"), K("=","eq")]

# which tabs are locked in M1 (shown dimmed)
M1_LOCKED_TABS = {"矩阵·统计"}

COLORS = dict(
    num="#FFFFFF", op="#E9ECF2", struct="#E6F0FF", fn="#F4F4F6", var="#F4F4F6", ctl="#DDE1E9",
    eq="#2F6BFF", lock="#F0F0F0", empty="none",
)
TEXT = dict(eq="#FFFFFF", lock="#B0B0B6")
FREQ_A = {"num", "op", "eq"}   # must sit in the easy-reach zone (digits, operators, =)
FREQ_A_LABELS = {"⌫", "(−)"}


def r(x): return f"{x:.1f}"


def build(dev_id, d, page="基础"):
    W, H = d["w"], d["h"]
    kh, gap, pad, tab_h = d["key_h"], d["gap"], d["pad"], d["tab_h"]
    rows = 4 + 1 + 1
    kb_h = tab_h + pad + rows * kh + (rows - 1) * gap + pad + d["bottom_safe"]
    kb_top = H - kb_h
    kw = (W - 2 * pad - (COLS - 1) * gap) / COLS
    # thumb pivot (right hand): bottom-right, 28pt in from edge, 60pt up from the bottom edge
    px, py = W - 28, H - 60
    r_easy, r_stretch = 1.00 * W, 1.40 * W

    s = []
    s.append(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" font-family="-apple-system,\'PingFang SC\',\'Segoe UI\',sans-serif">')
    s.append(f'<title>PaperCalc keyboard v1 — {html.escape(d["name"])} — page {html.escape(page)}</title>')
    s.append(f'<rect width="{W}" height="{H}" rx="28" fill="#FAFAFC" stroke="#999" stroke-width="1"/>')
    # thumb zones (clip to screen)
    s.append(f'<defs><clipPath id="scr"><rect width="{W}" height="{H}" rx="28"/></clipPath></defs>')
    s.append(f'<g clip-path="url(#scr)">')
    s.append(f'<circle cx="{px}" cy="{py}" r="{r_stretch}" fill="#FFE9A8" opacity=".35"/>')
    s.append(f'<circle cx="{px}" cy="{py}" r="{r_easy}" fill="#B8F0C8" opacity=".45"/>')
    s.append('</g>')
    # status + display area
    s.append(f'<text x="{W/2}" y="{d["status"]-6}" font-size="11" text-anchor="middle" fill="#888">状态栏</text>')
    s.append(f'<text x="14" y="{d["status"]+22}" font-size="12" fill="#2F6BFF" font-weight="600">DEG</text>')
    s.append(f'<text x="{W-14}" y="{d["status"]+22}" font-size="12" text-anchor="end" fill="#666">↶ ↷ 历史</text>')
    disp_top = d["status"] + 34
    s.append(f'<rect x="10" y="{disp_top}" width="{W-20}" height="{(kb_top-disp_top)*0.55:.0f}" rx="10" fill="#fff" stroke="#D5D8E0"/>')
    s.append(f'<text x="{W/2}" y="{disp_top+ (kb_top-disp_top)*0.27:.0f}" font-size="13" text-anchor="middle" fill="#9AA">编辑框（MathEditorView）</text>')
    s.append(f'<text x="{W-18}" y="{disp_top + (kb_top-disp_top)*0.55 + 22:.0f}" font-size="13" text-anchor="end" fill="#9A9AA4">实时预览（灰色小字）</text>')
    # keyboard bg
    s.append(f'<rect x="0" y="{kb_top}" width="{W}" height="{kb_h}" fill="#D1D5DB" opacity=".55"/>')
    # tabs
    tw = (W - 2 * pad) / len(TABS)
    for i, t in enumerate(TABS):
        x = pad + i * tw
        act = (t == page)
        locked = t in M1_LOCKED_TABS
        fill = "#fff" if act else "none"
        col = "#B0B0B6" if locked else ("#2F6BFF" if act else "#555")
        s.append(f'<rect x="{r(x+2)}" y="{r(kb_top+4)}" width="{r(tw-4)}" height="{tab_h-6}" rx="8" fill="{fill}"/>')
        s.append(f'<text x="{r(x+tw/2)}" y="{r(kb_top+4+(tab_h-6)/2+4)}" font-size="{12 if d["w"]<400 else 13}" text-anchor="middle" fill="{col}" font-weight="{600 if act else 400}">{html.escape(t)}</text>')
    # key rows
    y0 = kb_top + tab_h + pad
    grid = PAGES[page] + [OPROW, PERSIST]
    report = []
    for ri, row in enumerate(grid):
        for ci, (lab, kind, var) in enumerate(row):
            x = pad + ci * (kw + gap)
            y = y0 + ri * (kh + gap)
            cx, cy = x + kw / 2, y + kh / 2
            dist = math.hypot(cx - px, cy - py)
            zone = "easy" if dist <= r_easy else ("stretch" if dist <= r_stretch else "hard")
            if kind == "empty":
                s.append(f'<rect x="{r(x)}" y="{r(y)}" width="{r(kw)}" height="{kh}" rx="7" fill="none" stroke="#C0C4CC" stroke-dasharray="3 3"/>')
                continue
            s.append(f'<rect x="{r(x)}" y="{r(y)}" width="{r(kw)}" height="{kh}" rx="7" fill="{COLORS[kind]}" stroke="#B9BEC8" stroke-width=".7"/>')
            fs = 17 if len(lab) <= 2 else (14 if len(lab) <= 4 else 12)
            s.append(f'<text x="{r(cx)}" y="{r(cy+5)}" font-size="{fs}" text-anchor="middle" fill="{TEXT.get(kind,"#111")}">{html.escape(lab)}</text>')
            if var:
                s.append(f'<circle cx="{r(x+kw-7)}" cy="{r(y+7)}" r="2.2" fill="#2F6BFF"/>')
            report.append((lab, kind, zone, dist))
    # persistent row marker
    py_row = y0 + 5 * (kh + gap)
    s.append(f'<text x="{W-6}" y="{r(py_row-2)}" font-size="9" text-anchor="end" fill="#2F6BFF">常驻行</text>')
    # pivot + legend
    s.append(f'<circle cx="{px}" cy="{py}" r="4" fill="#E0412F"/>')
    s.append(f'<text x="{px-8}" y="{py-8}" font-size="9" text-anchor="end" fill="#E0412F">右手拇指支点</text>')
    s.append(f'<text x="10" y="{H-8 if d["bottom_safe"]==0 else H-12}" font-size="9" fill="#555">绿=轻松区(r≤1.0W) 黄=够得着(r≤1.4W) ·蓝点=有长按变体 ·灰=M1 锁定/预留</text>')
    s.append('</svg>')
    return "\n".join(s), report, dict(kb_h=kb_h, kb_top=kb_top, key_w=kw)


def main():
    summary = []
    for dev_id, d in DEVICES.items():
        for page in TABS:
            svg, rep, geo = build(dev_id, d, page)
            fn = OUT / f"{dev_id}-{'basic' if page=='基础' else TABS.index(page)}.svg"
            fn.write_text(svg, encoding="utf-8")
            if page == "基础":
                bad = [(l, z) for l, k, z, _ in rep if (k in FREQ_A or l in FREQ_A_LABELS) and z != "easy"]
                summary.append((d["name"], geo, bad, [(l, z) for l, k, z, _ in rep if z != "easy"]))
    # index.html
    cards = []
    for dev_id, d in DEVICES.items():
        cards.append(f"<h2>{html.escape(d['name'])} · {d['w']}×{d['h']} pt</h2><div class='row'>")
        for page in TABS:
            fn = f"{dev_id}-{'basic' if page=='基础' else TABS.index(page)}.svg"
            cards.append(f"<figure><img src='{fn}' height='{min(d['h'],700)}'><figcaption>{html.escape(page)}</figcaption></figure>")
        cards.append("</div>")
    (OUT / "index.html").write_text(
        "<!doctype html><meta charset=utf-8><title>PaperCalc 键盘布局 v1</title>"
        "<style>body{font-family:system-ui,'PingFang SC',sans-serif;margin:20px;background:#f2f3f6}.row{display:flex;gap:16px;overflow-x:auto;padding-bottom:12px}figure{margin:0;text-align:center;font-size:13px}</style>"
        "<h1>PaperCalc 键盘布局 v1（三尺寸 × 五页）</h1><p>由 gen_keyboard.py 生成；说明见 layout.md</p>" + "".join(cards), encoding="utf-8")
    for name, geo, bad, notEasy in summary:
        print(name, {k: round(v, 1) for k, v in geo.items()}, "| 高频键不在轻松区:", bad or "无")
        print("   不在轻松区的键:", notEasy)

if __name__ == "__main__":
    main()
