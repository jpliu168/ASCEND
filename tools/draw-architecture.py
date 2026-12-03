#!/usr/bin/env python3
"""Draw docs/images/architecture.png — the ASCEND trust/execution boundary diagram.

Edit the SITES list to add or change bottom-row execution sites, then run:
    python3 draw_architecture.py [output.png]
"""
import sys
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch

ORANGE, ORANGE_F = "#E67E22", "#FDF2E2"
BLUE, BLUE_F = "#2E86C1", "#AED6F1"
BLUE_LT = "#EBF5FB"
PURPLE, PURPLE_F = "#8E44AD", "#F4ECF7"
GREEN, GREEN_F = "#27AE60", "#E9F7EF"
GRAY = "#777777"

W, H = 14.0, 7.3
fig = plt.figure(figsize=(W, H), dpi=100)
ax = fig.add_axes([0, 0, 1, 1])
ax.set_xlim(0, W)
ax.set_ylim(0, H)
ax.axis("off")


def box(cx, cy, w, h, edge, face, title, lines, dashed=False, title_size=16,
        line_size=11.5, lw=2.2):
    ax.add_patch(FancyBboxPatch(
        (cx - w / 2, cy - h / 2), w, h,
        boxstyle="round,pad=0.02,rounding_size=0.12",
        linewidth=lw, edgecolor=edge, facecolor=face,
        linestyle=(0, (5, 3)) if dashed else "solid"))
    n = len(lines)
    ty = cy + (0.16 * n if n else 0)
    ax.text(cx, ty, title, ha="center", va="center",
            fontsize=title_size, fontweight="bold", color="black")
    for i, ln in enumerate(lines):
        ax.text(cx, ty - 0.34 - 0.30 * i, ln, ha="center", va="center",
                fontsize=line_size, color="black")


def arrow(p0, p1, color, lw=2.2, style="-|>", dashed=False, rad=0.0, ms=16):
    ax.add_patch(FancyArrowPatch(
        p0, p1, arrowstyle=style, mutation_scale=ms, linewidth=lw,
        color=color, linestyle=(0, (5, 3)) if dashed else "solid",
        connectionstyle=f"arc3,rad={rad}", shrinkA=2, shrinkB=2))


# ---------------------------------------------------------------- title
ax.text(W / 2, 7.00, "ASCEND architecture: the trust and execution boundary",
        ha="center", va="center", fontsize=19, fontweight="bold")

# ------------------------------------------------------------- top tier
box(6.75, 6.15, 4.4, 1.05, BLUE, BLUE_LT, "Cloud LLM",
    ["Claude models, Anthropic API:", "reasoning only, no cluster access"],
    dashed=True, title_size=16)
# little cloud icon
for dx, dy, r in [(-0.18, 0.00, 0.16), (0.02, 0.10, 0.20), (0.22, 0.00, 0.15)]:
    ax.add_patch(plt.Circle((4.25 + dx, 6.35 + dy), r, fill=False,
                            color=BLUE, linewidth=2))

box(1.9, 4.95, 2.6, 0.95, ORANGE, ORANGE_F, "Researcher",
    ["Goal and authorization"])
box(6.3, 4.95, 3.1, 0.95, BLUE, BLUE_F, "ASCEND coordinating agent",
    ["plan   •   inspect   •   revise"], title_size=15)
box(10.4, 4.95, 3.8, 0.95, PURPLE, PURPLE_F, "Execution knowledge",
    ["lessons from prior runs"])

arrow((6.75, 5.62), (6.75, 5.44), BLUE, style="<|-|>", lw=2.4)
arrow((3.22, 4.95), (4.73, 4.95), ORANGE)
arrow((7.87, 4.95), (8.48, 4.95), PURPLE, style="<|-|>")

# ------------------------------------------------------- tools + checks
box(6.1, 3.72, 5.5, 0.95, PURPLE, PURPLE_F, "Shared command-line tools",
    ["hpcrun: prepare and submit    |    hpcrepro: diagnose"])
arrow((6.2, 4.46), (6.2, 4.22), PURPLE)

box(6.1, 2.55, 5.8, 0.95, GREEN, GREEN_F, "Site adapters and execution checks",
    ["environment    •    resource request    •    launch path"])
arrow((6.1, 3.22), (6.1, 3.05), GREEN)

ax.text(9.25, 2.55, "checks govern submission requests;\n"
                    "workload containment is a separate concern",
        ha="left", va="center", fontsize=11.5, style="italic")

ax.text(0.7, 3.5, "status and logs\nreturn to the agent",
        ha="left", va="center", fontsize=11.5, style="italic")
arrow((3.6, 2.45), (1.75, 4.44), GRAY, dashed=True, rad=-0.25, lw=1.8)

# ------------------------------------------------------------ site row
SITES = [
    ("Hazel", ["submission environment", "Slurm → compute nodes"], False),
    ("NCShare", ["local agent → SSH proxy", "Slurm → compute nodes"], False),
    ("Anvil (ACCESS)", ["laptop-driven over ssh", "Slurm → compute nodes"], False),
    ("Google Colab", ["local agent → colab ssh", "ephemeral GPU runtime"], False),
    ("Your own site", ["any HPC or workstation", "linked with  install.sh add"], True),
]
n = len(SITES)
bw, gap = 2.52, 0.24
total = n * bw + (n - 1) * gap
x0 = (W - total) / 2 + bw / 2
fan_src = (6.1, 2.06)
for i, (title, lines, dashed) in enumerate(SITES):
    cx = x0 + i * (bw + gap)
    box(cx, 0.85, bw, 1.15, ORANGE, ORANGE_F, title, lines,
        dashed=dashed, title_size=14, line_size=10.5)
    arrow(fan_src, (cx, 1.52), ORANGE, lw=2.0)

fig.savefig(sys.argv[1] if len(sys.argv) > 1 else "architecture.png")
print("saved")
