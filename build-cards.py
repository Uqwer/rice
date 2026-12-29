#!/usr/bin/env python3
"""Typesets the floating theorem/proof cards (source: math.grazer.net, Analysis 1) as pixel-art PNGs."""
import json, pathlib, re, shutil, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent
OUT = ROOT / "ui" / "MathIntro" / "cards"
WORK = ROOT / "build"

S, B = "Satz", "Beweis"
CARDS = [
    (S, "Eindeutigkeit des Grenzwerts", r"Eine konvergente Folge hat genau einen Grenzwert."),
    (B, "Eindeutigkeit des Grenzwerts", r"\[\abs{a-b}\le\abs{a-a_n}+\abs{a_n-b}<2\eps=\abs{a-b}\] Das ist ein Widerspruch. \qed"),
    (S, "Die fünf Grenzwerte", r"\[n^{-s}\to0,\quad a^{1/n}\to1,\quad n^{1/n}\to1\]\[q^n\to0,\quad n^kq^n\to0\quad(\abs q<1)\]"),
    (B, r"$n^{1/n}\to1$", r"\[n=(1+x_n)^n\ge1+\frac{n(n-1)}2x_n^2\]\[\implies 0\le x_n\le\sqrt{2/n}\to0\]"),
    (S, "2.1 Rechnen mit Grenzwerten", r"\[a_n+b_n\to a+b,\quad a_nb_n\to ab,\quad \frac{a_n}{b_n}\to\frac ab\]"),
    (B, "2.1 Multiplikation", r"\[\abs{a_nb_n-ab}\le\abs{a_n}\abs{b_n-b}+\abs b\abs{a_n-a}<\eps\]"),
    (S, "2.2 Monotone Konvergenz", r"Jede monotone beschränkte reelle Folge konvergiert."),
    (B, "2.2 Monotone Konvergenz", r"\[n\ge N\implies s-\eps<a_N\le a_n\le s\]\[\implies 0\le s-a_n<\eps\]"),
    (S, "2.3 Einzwicksatz", r"\[a_n\le b_n\le c_n,\quad a_n,c_n\to a\implies b_n\to a\]"),
    (B, "2.3 Einzwicksatz", r"\[a-\eps<a_n\le b_n\le c_n<a+\eps\]\[\implies\abs{b_n-a}<\eps\]"),
    (S, r"2.4 Bolzano--Weierstraß", r"Jede beschränkte reelle Folge besitzt einen Häufungspunkt."),
    (B, r"2.4 Bolzano--Weierstraß", r"\[I_0\supseteq I_1\supseteq\cdots,\quad \abs{I_k}=2M\,2^{-k}\to0\]\[\bigcap_k I_k=\{a\}\]"),
    (S, "2.10 Cauchy-Kriterium", r"Eine Folge konvergiert genau dann, wenn sie eine Cauchy-Folge ist."),
    (B, "2.10 Cauchy-Kriterium", r"\[\abs{a_n-a}\le\abs{a_n-a_{n_k}}+\abs{a_{n_k}-a}<\eps\]"),
    (S, "2.13 Quotientenkriterium", r"\[\limsup\frac{a_{n+1}}{a_n}<1\implies\sum a_n\text{ konvergiert}\]"),
    (S, "2.14 Wurzelkriterium", r"\[\limsup a_n^{1/n}<1\implies\sum a_n\text{ konvergiert}\]"),
    (B, "2.14 Wurzelkriterium", r"\[a_n^{1/n}\le Q<1\implies a_n\le Q^n\] Die geometrische Majorante konvergiert. \qed"),
    (S, "2.22 Riemannscher Umordnungssatz", r"Für $\sum a_n$ bedingt konvergent und $\alpha\in\R$ gibt es $\sigma:\N_0\to\N_0$ bijektiv mit \[\sum_{n=0}^\infty a_{\sigma(n)}=\alpha\]"),
    (S, "2.23 Leibniz-Kriterium", r"\[a_n\searrow0\implies\sum_{n=0}^\infty(-1)^na_n\text{ konvergiert}\]\[\abs{S-S_n}\le a_{n+1}\]"),
    (B, "2.23 Leibniz-Kriterium", r"\[S_1\le S_3\le S_5\le\cdots\le S\le\cdots\le S_4\le S_2\le S_0\]"),
    (S, "2.24 Konvergenzkreis", r"$\sum a_nx^n$ konvergiert absolut für $\abs x<R$ und divergiert für $\abs x>R$."),
    (S, "3.1 Folgenkriterium", r"\[f\bigl(\lim_{n\to\infty}x_n\bigr)=\lim_{n\to\infty}f(x_n)\]"),
    (S, "3.3 Gleichmäßiger Grenzwert", r"$f_n$ stetig, $f_n\to f$ gleichmäßig $\implies f$ stetig."),
    (B, "3.3 Gleichmäßiger Grenzwert", r"\[\abs{f(x)-f(x_0)}<\frac\eps3+\frac\eps3+\frac\eps3=\eps\]"),
    (S, r"3.4 Weierstraßscher Majorantentest", r"\[\abs{f_n(x)}\le a_n,\ \sum a_n<\infty\]\[\implies\sum f_n\text{ konvergiert gleichmäßig}\]"),
    (S, "3.5 Nullstellensatz", r"\[f\text{ stetig},\ f(a)\cdot f(b)<0\]\[\implies\exists\,\xi\in(a,b):\ f(\xi)=0\]"),
    (B, "3.5 Nullstellensatz", r"\[f(\xi)=\underbrace{\lim_{n\to\infty}f(a_n)}_{\le0}=\underbrace{\lim_{n\to\infty}f(b_n)}_{\ge0}\implies f(\xi)=0\]"),
    (S, "3.6 Zwischenwertsatz", r"\[f\text{ stetig},\ f(a)\le y\le f(b)\]\[\implies\exists\,\xi\in[a,b]:\ f(\xi)=y\]"),
    (B, "3.6 Zwischenwertsatz", r"\[g(x)=f(x)-y,\quad g(a)\cdot g(b)<0\]\[\implies\exists\,\xi:\ g(\xi)=0\iff f(\xi)=y\]"),
    (S, "3.8 Minimum und Maximum", r"$K\neq\emptyset$ kompakt, $f:K\to\R$ stetig: \[f(x_{\min})\le f(x)\le f(x_{\max})\quad\forall x\in K\]"),
    (B, "3.8 Minimum und Maximum", r"\[s^*\ge f(x_n)>s^*-\frac1n\]\[f(\xi)=\lim_{k\to\infty}f(x_{n_k})=s^*\]"),
    (S, "3.9 Gleichmäßige Stetigkeit", r"$K$ kompakt, $f$ stetig auf $K$ $\implies f$ gleichmäßig stetig."),
    (S, "3.10 Fundamentalsatz der Algebra", r"\[P\in\C[z],\ \deg P\ge1\implies\exists\,\xi\in\C:\ P(\xi)=0\]"),
    (S, "3.12 Exponentialfunktion", r"\[f(s+t)=f(s)f(t),\quad\lim_{s\to0}\frac{f(s)-1}s=c\]\[\implies f(z)=\sum_{n=0}^\infty\frac{(cz)^n}{n!}\]"),
    ("Bemerkung", "Eulersche Zahl", r"\[e=\lim_{n\to\infty}\Bigl(1+\frac1n\Bigr)^n=\sum_{k=0}^\infty\frac1{k!}\]"),
    ("Formel", "Eulersche Formel", r"\[e^{ix}=\cos(x)+i\sin(x)\]"),
    (S, "Binomischer Lehrsatz", r"\[(1+x)^n=\sum_{k=0}^n\binom nk x^k\]"),
    (S, r"1.6 Dichtheit von $\Q$", r"\[x<y\implies\exists\,r\in\Q:\ x<r<y\]"),
    (B, r"1.6 Dichtheit von $\Q$", r"\[x<\frac mn\le x+\frac1n<y\]"),
    (S, "1.7 Schröder--Bernstein", r"Aus Injektionen $f:A\to B$ und $g:B\to A$ folgt eine Bijektion $F:A\to B$."),
    (S, r"1.8 Überabzählbarkeit", r"\[\abs\R=\abs{[0,1]}=\abs{\{0,1\}^\N}=\abs{\Pot(\N)}\]"),
    ("Definition", "Stetigkeit", r"\[\forall\eps>0\ \exists\delta>0:\ \abs{x-x_0}<\delta\]\[\implies\abs{f(x)-f(x_0)}<\eps\]"),
]

# (border, title, text) per card, 16-bit console style
PALETTE = [
    ("FFFFFF", "FFFFFF", "DCDCDC"), ("C8C8C8", "FFFFFF", "D8D8D8"), ("9E9E9E", "F2F2F2", "D0D0D0"),
    ("7A7A7A", "FFFFFF", "C8C8C8"), ("B4B4B4", "FFFFFF", "E0E0E0"), ("E6E6E6", "FFFFFF", "D4D4D4"),
    ("8C8C8C", "FFFFFF", "DCDCDC"),
]
DPI = 88

PRE = r"""\documentclass[varwidth=8.2cm,border=1pt,multi=card]{standalone}
\usepackage[utf8]{inputenc}\usepackage[T1]{fontenc}\usepackage{lmodern}
\usepackage[ngerman]{babel}\usepackage[fleqn]{amsmath}\setlength{\mathindent}{0pt}\usepackage{amssymb,mathtools,xcolor}
\newcommand{\N}{\mathbb N}\newcommand{\Q}{\mathbb Q}\newcommand{\R}{\mathbb R}\newcommand{\C}{\mathbb C}
\newcommand{\eps}{\varepsilon}\newcommand{\abs}[1]{\lvert #1\rvert}\newcommand{\Pot}{\mathcal P}
\newcommand{\qed}{\hfill$\square$}
\setlength{\parindent}{0pt}\raggedright
\newenvironment{card}{\begin{varwidth}{8.2cm}\raggedright}{\end{varwidth}}
\AtBeginDocument{\setlength{\abovedisplayskip}{3pt}\setlength{\belowdisplayskip}{3pt}%
\setlength{\abovedisplayshortskip}{3pt}\setlength{\belowdisplayshortskip}{3pt}}
\begin{document}\boldmath\bfseries
"""


COOL = [PALETTE[0], PALETTE[2], PALETTE[6], PALETTE[4]]
WARM = [PALETTE[1], PALETTE[3], PALETTE[5]]


def render(cards, colors, out):
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    WORK.mkdir(exist_ok=True)
    for old in WORK.glob("c-*.png"):
        old.unlink()
    body = ""
    for (kind, title, text), (_, head, ink) in zip(cards, colors):
        body += ("\\begin{card}\\color[HTML]{%s}{\\sffamily\\bfseries\\color[HTML]{%s}%s\\enspace %s}\\par\\smallskip %s\\end{card}\n"
                 % (ink, head, kind, title, text))
    (WORK / "cards.tex").write_text(PRE + body + "\\end{document}\n", encoding="utf-8")
    run = subprocess.run(["pdflatex", "-interaction=nonstopmode", "-halt-on-error", "cards.tex"],
                         cwd=WORK, capture_output=True, text=True, errors="replace")
    if run.returncode:
        sys.exit(run.stdout[-3000:])
    subprocess.run(["pdftocairo", "-png", "-transp", "-r", str(DPI), "cards.pdf", "c"], cwd=WORK, check=True)
    files = sorted(WORK.glob("c-*.png"))
    if len(files) != len(cards):
        sys.exit(f"expected {len(cards)} cards, got {len(files)}")
    for i, (f, color) in enumerate(zip(files, colors)):
        edge = "#" + color[0]
        w, h = map(int, subprocess.check_output(["magick", str(f), "-trim", "-format", "%w %h", "info:"], text=True).split())
        w, h = w + 18, h + 16
        subprocess.run([
            "magick", "-size", f"{w}x{h}", "xc:none", "+antialias",
            "-fill", "#000000", "-draw", f"rectangle 2,2 {w-1},{h-1}",
            "-fill", edge, "-draw", f"rectangle 1,0 {w-4},{h-3} rectangle 0,1 {w-3},{h-4}",
            "-fill", "#0A0A0A", "-draw", f"rectangle 2,2 {w-5},{h-5}",
            "-fill", "#1A1A1A", "-draw", f"rectangle 2,2 {w-5},4",
            "(", str(f), "-trim", "+repage", "(", "+clone", "-alpha", "extract", "-level", "8%,72%", "-posterize", "4", ")",
            "-alpha", "off", "-compose", "CopyOpacity", "-composite", "-compose", "Over", ")", "-geometry", "+8+7", "-composite",
            "PNG32:" + str(out / f"{i}.png"),
        ], check=True)
    print(len(files), "cards in", out.name)


def tex(title):
    """Titles are plain text with some Unicode maths."""
    for char, code in {"−": "-", "π": r"\pi", "ε": r"\varepsilon", "δ": r"\delta", "∞": r"\infty", "→": r"\to", "ℝ": r"\mathbb R", "ℂ": r"\mathbb C"}.items():
        title = title.replace(char, f"${code}$")
    return title.replace(r"\(", "$").replace(r"\)", "$").replace("&", r"\&").replace("%", r"\%")


def game():
    """Desktop game: the Anki cards from math.grazer.net, shortened in anki/karten.py."""
    sys.path.insert(0, str(ROOT / "anki"))
    from karten import KARTEN
    source = {item["id"]: item for item in json.loads((ROOT / "anki" / "altfragen-anki.json").read_text(encoding="utf-8"))}
    missing = [k for k in KARTEN if f"anki-{k}" not in source]
    if missing:
        sys.exit(f"not in the Anki export: {missing}")
    ids = sorted(KARTEN)
    titles = [source[f"anki-{k}"]["title"] for k in ids]
    render([("Frage", tex(t), KARTEN[k][0]) for k, t in zip(ids, titles)], [COOL[i % 4] for i in range(len(ids))], OUT.parent / "questions")
    render([("Antwort", "???", KARTEN[k][1]) for k in ids], [WARM[(i * 2 + 1) % 3] for i in range(len(ids))], OUT.parent / "answers")
    names = [re.sub(r"\\[()]", "", t) for t in titles]
    groups = [KARTEN[k][2] for k in ids]
    (OUT.parent / "pairs.js").write_text(
        ".pragma library\n\n// Built by build-cards.py. Pairs of one group are too similar to share the table.\n"
        f"var names = {json.dumps(names, ensure_ascii=False, indent=4)};\n\nvar groups = {json.dumps(groups, indent=4)};\n", encoding="utf-8")


def main():
    render(CARDS, [PALETTE[i % len(PALETTE)] for i in range(len(CARDS))], OUT)
    game()


main()
