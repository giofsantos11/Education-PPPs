"""8.Figure-1.py: Figure 1 of the paper.

Figure 1. Conceptual Gains from Competition in the Delivery of Educational
Services (source: based on Friedman 1955).

The figure is a stylized illustration and uses no data. It draws an education
production frontier (learning outcomes against cost per student, both as
indexes from 0 to 1), a public monopoly below the frontier and a PPP with
competition closer to the frontier at the same cost per student. The frontier
is y = 0.40 + 0.55 x^0.8. The script saves the figure as a PNG file in
Output/Figures (file name in helpers/output_files.json).
"""
import matplotlib

matplotlib.use("Agg")  # No screen is needed.
import matplotlib.pyplot as plt
import numpy as np

from Paths import FIGURE_DIR, FIGURE_FILES

RED, BLUE = "#b22222", "#1f77b4"


def frontier(x):
    return 0.40 + 0.55 * x ** 0.8


def main():
    cost = 0.60
    y_ppp = frontier(cost) - 0.02   # close to the frontier
    y_public = 0.62                 # below the frontier

    fig, ax = plt.subplots(figsize=(8.2, 5.6), dpi=200)
    x = np.linspace(0, 1, 400)
    ax.plot(x, frontier(x), "k--", lw=1.6, label="Education production frontier")
    ax.plot([cost, cost], [y_public + 0.012, y_ppp - 0.012], color="gray", lw=2.2, zorder=2)
    ax.scatter([cost], [y_public], s=170, color=RED, zorder=3, label="Public monopoly (weak incentives)")
    ax.scatter([cost], [y_ppp], s=170, color=BLUE, zorder=3, label="PPP / competition (higher productivity)")
    ax.text(cost + 0.06, y_ppp - 0.01, "PPP / competition\ncloser to frontier", color=BLUE, fontsize=9, va="center")
    ax.text(cost + 0.06, y_public - 0.035, "Public monopoly\nbelow frontier", color=RED, fontsize=9, va="center")
    ax.text(0.05, 0.91, "Given similar public spending per student,\ncompetition can raise learning outcomes",
            fontsize=10.5, va="center")

    ax.set_xlim(0, 1)
    ax.set_ylim(0, 1)
    ax.set_xticks(np.arange(0, 1.01, 0.2))
    ax.set_yticks(np.arange(0, 1.01, 0.2))
    ax.tick_params(labelsize=8.5)
    ax.grid(True, color="0.93", lw=0.8)
    ax.set_xlabel("Cost per student (index: 0–1)", fontsize=10)
    ax.set_ylabel("Learning outcomes (index: 0–1)", fontsize=10)
    ax.set_title("Friedman (1955) — Competition Raises Productivity at Given Cost", fontsize=11)
    ax.legend(loc="lower right", fontsize=8.5, framealpha=1)

    path = FIGURE_DIR / FIGURE_FILES["Figure 1"]
    fig.savefig(path, bbox_inches=None)
    plt.close(fig)
    print(f"Figure 1 -> Output/Figures/{path.name}")


if __name__ == "__main__":
    main()
