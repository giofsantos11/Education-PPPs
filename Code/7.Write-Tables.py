"""7.Write-Tables.py: write the tables of the paper.

Reads the estimation outputs in Temp/ and writes each table of the paper to
Tables/, one Excel file per table, in the layout that the paper prints:
caption, header, rows and note. Each cell holds the lines of the printed cell
(for example the estimate with its stars, the SE in parentheses, and the
numbers of estimates and papers).

Tables 2, 3, 4, 5, 7 and 8 and Appendices A and B follow the row definitions
in helpers/table_specs.json. Tables 6 and 9 to 13 and Appendix D are built
from the CSV files of steps 2 and 4 to 6. Captions and notes are in
helpers/table_text.json.

Rules for the cells:
- Stars: *** p < 0.01, ** p < 0.05, * p < 0.10. The p-values of the RCE test
  theta = 1 (parity with public provision); those of effect sizes test 0.
- A cell with no estimate prints "-".
- Confidence intervals: theta +/- t(0.975, papers - 1) x SE.
- A dagger marks fewer than four degrees of freedom (Tables 6, 12 and 13).
"""
import json

import pandas as pd
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, Side
from scipy import stats

from Paths import CODE_DIR, TABLE_DIR, TEMP_DIR

SPECS = json.loads((CODE_DIR / "helpers" / "table_specs.json").read_text(encoding="utf-8"))
TEXT = json.loads((CODE_DIR / "helpers" / "table_text.json").read_text(encoding="utf-8"))
WORKBOOK = {"ALL": "Pooled_Estimates_TestScores_ALL_BW.xlsx",
            "RELCOST": "Pooled_Estimates_TestScores_RELCOST_BW.xlsx"}
MISSING_CELL = "\n".join(["", "-", ""])


# ---------------------------------------------------------------------------
# Number formats
# ---------------------------------------------------------------------------

def f2(x):
    return "-" if pd.isna(x) else f"{x:.2f}".replace("-0.00", "0.00")


def stars(p):
    if p is None or pd.isna(p):
        return ""
    return "***" if p < 0.01 else "**" if p < 0.05 else "*" if p < 0.10 else ""


def ci(theta, se, df):
    if pd.isna(se) or pd.isna(df) or df < 1:
        return "[-, -]"
    t = stats.t.ppf(0.975, df)
    return f"[{f2(theta - t * se)}, {f2(theta + t * se)}]"


def dagger(df):
    return "†" if (not pd.isna(df) and df < 4) else ""


def read_csv(name):
    return pd.read_csv(TEMP_DIR / name, na_values=[".", "NA"])


# ---------------------------------------------------------------------------
# Tables from the pooled workbooks (row definitions in table_specs.json)
# ---------------------------------------------------------------------------

_sheets = {}


def sheet(workbook, name):
    key = (workbook, name)
    if key not in _sheets:
        df = pd.read_excel(TEMP_DIR / WORKBOOK[workbook], sheet_name=name)
        df.columns = [str(c).strip() for c in df.columns]
        _sheets[key] = df
    return _sheets[key]


def pooled_cell(rows):
    if rows.empty:
        return MISSING_CELL
    r = rows.iloc[0]
    return "\n".join([f2(r["Theta"]) + stars(r["pvalue"]), f"({f2(r['SE'])})",
                      f"N_e={int(r['N'])}, N_p={int(r['Distinct PaperID'])}"])


def from_spec(spec):
    df = sheet(spec["workbook"], spec["sheet"])
    rows = [list(spec["header"])]
    for g in spec["groups"]:
        gdf = df[df["Group"] == g["group"]]
        first = True
        for r in g["rows"]:
            match = next((c for c in r["candidates"] if (gdf["Subgroup"] == c).any()), None)
            if match is None:
                if r["omit_if_missing"]:
                    continue
                cells = [MISSING_CELL] * len(spec["subjects"])
            else:
                sdf = gdf[gdf["Subgroup"] == match]
                cells = []
                for names in spec["subjects"]:
                    hit = sdf.iloc[0:0]
                    for name in names:
                        if (sdf["Subject"] == name).any():
                            hit = sdf[sdf["Subject"] == name]
                            break
                    cells.append(pooled_cell(hit))
            label = match if (r["label_from_match"] and match) else r["label"]
            rows.append([g["label"] if first else "", label] + cells)
            first = False
    return rows


# ---------------------------------------------------------------------------
# Tables from the CSV files
# ---------------------------------------------------------------------------

def table9():
    d = read_csv("cluster_robust_se.csv")
    rows = [["Sample", "θ", "SE (baseline)", "SE (clustered)", "95% CI (clustered)", "N est.", "N papers"]]
    for label, sample in [("Full sample", "Full sample"), (" LMIC", "LMIC"), (" United States", "US"),
                          (" Other high-income", "Other HIC"), (" Vouchers", "Voucher"),
                          (" Charter schools", "Charter")]:
        r = d[d["sample"] == sample].iloc[0]
        rows.append([label, f2(r.theta), f"({f2(r.se_baseline)})", f"({f2(r.se_clustered)})",
                     ci(r.theta, r.se_clustered, r.n_papers - 1), str(int(r.n_estimates)), str(int(r.n_papers))])
    return rows


def sensitivity(name, key, labels, header):
    d = read_csv(name)
    rows = [header]
    for lab, v in labels:
        cells = [lab]
        for s in ["Full", "LMIC", "US", "Other HIC"]:
            r = d[(d[key].round(2) == v) & (d["sample"] == s)].iloc[0]
            cells.append(f"{f2(r.theta)}\n({f2(r.se)})")
        rows.append(cells)
    base = d[d[key].round(2) == (0.25 if key == "delta" else 0.0)]
    for lab, col in [("N (estimates)", "n_estimates"), ("N (programs)", "n_programs")]:
        rows.append([lab] + [str(int(base[base["sample"] == s].iloc[0][col])) for s in ["Full", "LMIC", "US", "Other HIC"]])
    return rows


def table10():
    labels = [("δ = 0.10", 0.10), ("δ = 0.15", 0.15), ("δ = 0.20", 0.20),
              ("δ = 0.25 (preferred)", 0.25), ("δ = 0.30", 0.30), ("δ = 0.33", 0.33)]
    return sensitivity("sensitivity_delta.csv", "delta", labels, ["δ", "Full Sample", "LMIC", "US", "Other HIC"])


def table11():
    labels = [("0% (baseline)", 0.0), ("+5%", 0.05), ("+10%", 0.10), ("+20%", 0.20), ("+30%", 0.30)]
    return sensitivity("sensitivity_overhead.csv", "overhead", labels,
                       ["PPP Overhead", "Full Sample", "LMIC", "US", "Other HIC"])


def baseline_cell(r):
    return "\n".join([f"{f2(r.theta)}{stars(r.p)}", f"({f2(r.se)})",
                      f"N_e={int(r.nest)}, N_p={int(r.npap)}", f"Programs={int(r.nprog)}"])


def student_cell(r):
    return "\n".join([f"{f2(r.theta)}{stars(r.p)}", f"({f2(r.se)}){dagger(r.df)}",
                      ci(r.theta, r.se, r.df), f"Eff. programs={r.neff:.1f}"])


SUBJECTS = ["All subjects", "Language", "Math"]
SCHEME_A, SCHEME_B = "(a) baseline weight", "(b) baseline weight x students"


def table12():
    d = read_csv("student_weights.csv")
    rows = [["Weighting", "PPP type", "Combined", "Language", "Math"]]
    for scheme, lab in [(SCHEME_A, "Baseline weight"), (SCHEME_B, "Student-weighted")]:
        for i, (g, glab) in enumerate([("Charter", "Charter"), ("Voucher", "Voucher"), ("All", "All programs")]):
            cells = [lab if i == 0 else "", glab]
            for s in SUBJECTS:
                r = d[(d.subgrp == g) & (d.subject == s) & (d.scheme == scheme)].iloc[0]
                cells.append(baseline_cell(r) if scheme == SCHEME_A else student_cell(r))
            rows.append(cells)
    return rows


def table13():
    d = read_csv("program_size.csv")
    rows = [["PPP type", "Program size (student population)"],
            ["", "Below 1,000", "1,000 to 9,999", "10,000 or more"]]
    for g, glab in [("Charter", "Charter"), ("Voucher", "Voucher"), ("All", "All programs")]:
        cells = [glab]
        for grp in ["Size <1,000", "Size 1,000-9,999", "Size 10,000+"]:
            r = d[(d.grp == grp) & (d.subgrp == g) & (d.subject == "All subjects") & (d.scheme == SCHEME_B)].iloc[0]
            cells.append("\n".join([f"{f2(r.theta)}{stars(r.p)}", f"({f2(r.se)}){dagger(r.df)}",
                                    ci(r.theta, r.se, r.df), f"N_e={int(r.nest)}, N_p={int(r.npap)}",
                                    f"Programs={int(r.nprog)}", f"Eff. programs={r.neff:.1f}"]))
        rows.append(cells)
    return rows


def table6():
    """Student-weighted RCE by the share of private provision (2019 rule)."""
    d = read_csv("private_share.csv")
    d = d[(d["rule"].astype(str) == "2019") & (d.subgrp == "All") & (d.scheme == SCHEME_B)]
    rows = [["Group", "Category", "Combined", "Language", "Math"]]
    for i, grp in enumerate(["Below 10%", "10% to 30%", "Above 30%"]):
        cells = ["Private share of primary enrollment" if i == 0 else "", grp]
        for s in SUBJECTS:
            cells.append(student_cell(d[(d.grp == grp) & (d.subject == s)].iloc[0]))
        rows.append(cells)
    return rows


def appendix_d():
    d = pd.read_csv(TEMP_DIR / "private_share_by_country.csv")
    names = {"UK": "United Kingdom", "US": "United States"}
    groups = {1: "Below 10%", 2: "10% to 30%", 3: "Above 30%"}
    d["name"] = d.country.map(lambda c: names.get(c, c))
    rows = [["Country", "Private share, 2019 (%)", "Latest available, % (year)", "Group (2019 share)"]]
    for r in d.sort_values("name").itertuples():
        y19 = "" if int(r.year_2019) == 2019 else f" ({int(r.year_2019)})"
        rows.append([r.name, f"{r.share_2019:.1f}{y19}", f"{r.share_latest:.1f} ({int(r.year_latest)})",
                     groups[int(r.group_2019)]])
    return rows


# ---------------------------------------------------------------------------
# Excel output
# ---------------------------------------------------------------------------

def write_xlsx(key, rows, path):
    wb = Workbook()
    ws = wb.active
    ws.title = key.replace(" ", "")[:31]
    text = TEXT[key]
    ws.append([text["caption"]])
    ws.cell(1, 1).font = Font(bold=True)
    thin = Side(style="thin")
    n_header = 2 if key == "Table 13" else 1
    for i, row in enumerate(rows):
        ws.append([c.replace("N_e", "Ne").replace("N_p", "Np") for c in row])
        for j in range(1, len(row) + 1):
            c = ws.cell(ws.max_row, j)
            c.alignment = Alignment(wrap_text=True, vertical="center",
                                    horizontal="left" if j == 1 else "center")
            if i < n_header:
                c.font = Font(bold=True)
            if i == 0:
                c.border = Border(top=thin)
            if i == n_header - 1:
                c.border = Border(top=c.border.top, bottom=thin)
            if i == len(rows) - 1:
                c.border = Border(bottom=thin)
    if text.get("note"):
        ws.append([text["note"]])
        ws.cell(ws.max_row, 1).alignment = Alignment(wrap_text=True, vertical="top")
        ws.merge_cells(start_row=ws.max_row, start_column=1, end_row=ws.max_row, end_column=max(len(r) for r in rows))
        ws.row_dimensions[ws.max_row].height = 15 * (1 + len(text["note"]) // 120)
    widths = [26, 30] + [18] * 6
    for j in range(max(len(r) for r in rows)):
        ws.column_dimensions[chr(65 + j)].width = widths[j] if j < len(widths) else 18
    wb.save(path)


def file_name(key):
    if key.startswith("Table"):
        return f"Table{int(key.split()[1]):02d}.xlsx"
    return key.replace(" ", "") + ".xlsx"


def build_all():
    tables = {s["table"]: from_spec(s) for s in SPECS}
    tables.update({"Table 6": table6(), "Table 9": table9(), "Table 10": table10(), "Table 11": table11(),
                   "Table 12": table12(), "Table 13": table13(), "Appendix D": appendix_d()})
    return tables


if __name__ == "__main__":
    tables = build_all()
    order = [f"Table {i}" for i in range(2, 14)] + ["Appendix A", "Appendix B", "Appendix D"]
    for key in order:
        write_xlsx(key, tables[key], TABLE_DIR / file_name(key))
        print(f"{key:11s} -> Tables/{file_name(key)} ({len(tables[key]) - 1} rows)")
    (TEMP_DIR / "tables.json").write_text(json.dumps({k: tables[k] for k in order}, ensure_ascii=False, indent=1),
                                          encoding="utf-8")
