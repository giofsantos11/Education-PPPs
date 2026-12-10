"""9.Check-Tables.py: compare the outputs with the values that the paper prints.

The script does five checks.
1. Table cells. It compares Temp/tables.json, which 7.Write-Tables.py writes,
   with helpers/paper_values.json cell by cell. A cell holds the printed lines
   of the cell joined by newlines. The check compares the full text of the
   cell, so it finds a change in an estimate, a star, a standard error or a
   count.
2. Workbooks. It reads each workbook in Output/Tables/ and compares its caption,
   its cells and its note with the paper (helpers/paper_values.json). The
   workbooks show Ne and Np where Temp/tables.json has N_e and N_p.
3. Numbers in the text. It compares Temp/text_numbers.json with
   helpers/paper_text_values.json. Each number has a rule, for example
   "round to 1 decimal and compare with 1.7".
4. Figures. It checks that each figure of helpers/output_files.json is in
   Output/Figures/ and is a PNG file. When the master script gives the start
   time of the run (REPRO_RUN_START), each figure must also be newer than that
   time. The values that Figure 4 shows are
   checked in step 3 (the leave-one-program-out numbers L1 to L9).
5. Figure 3 points. It compares the points in Temp/figure3_data.csv, which
   8.Figures.do writes, with helpers/figure_values.json. Each point must be
   in the file once, with the same panel and PPP type. The effect size can
   differ by at most 0.0005 and the cost saving by at most 1 dollar. The file
   must hold no other point. When the master script gives the start time of
   the run (REPRO_RUN_START), the image of Figure 3 must also be newer than
   that time.

The "source" entries of the helper files name the version of the paper or of
the data.

Exit codes:
    0  all checks pass
    1  one or more values differ from the paper, or an output is missing
    2  an input file is missing or cannot be read

Usage (from any folder):
    python Code/9.Check-Tables.py
    python Code/9.Check-Tables.py --tables OTHER.json    (check another file)
"""
import argparse
import csv
import json
import os
import sys
from pathlib import Path

from openpyxl import load_workbook

from Paths import BASE_DIR, CODE_DIR, FIGURE_DIR, FIGURE_FILES, TABLE_DIR, TABLE_FILES, TEMP_DIR

MAX_SHOWN = 5  # The script prints the first differences of each table.
PASS_LINE = "All checks pass:"
FAIL_LINE = "The check found differences:"


def cells(n):
    return f"{n} cell" if n == 1 else f"{n} cells"


def show(cell):
    """One printable line for a cell: the printed lines joined by " / "."""
    if cell is None:
        return "(no cell)"
    return '"' + str(cell).replace("\n", " / ") + '"'


def label(rows, i, j):
    """A short name for cell (i, j): row and column numbers with their labels."""
    row = rows[i] if i < len(rows) else []
    row_name = next((c.strip() for c in row[:2] if isinstance(c, str) and c.strip()), "")
    header = rows[0] if rows else []
    col_name = header[j].strip() if j < len(header) and isinstance(header[j], str) else ""
    text = f"row {i + 1}"
    if row_name and i > 0:
        text += f" ({row_name})"
    text += f", column {j + 1}"
    if col_name and i > 0:
        text += f" ({col_name})"
    return text


def compare(made, paper):
    """Return (equal, total, differences) for one table.

    total is the number of cells that the paper prints. A cell that the
    package writes but the paper does not print is also a difference.
    """
    equal, total, diffs = 0, 0, []
    for i in range(max(len(made), len(paper))):
        row_m = made[i] if i < len(made) else []
        row_p = paper[i] if i < len(paper) else []
        for j in range(max(len(row_m), len(row_p))):
            cm = row_m[j] if j < len(row_m) else None
            cp = row_p[j] if j < len(row_p) else None
            if cp is not None:
                total += 1
            if cm == cp:
                equal += 1
            else:
                diffs.append((i, j, cm, cp))
    return equal, total, diffs


def load(path, what):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        print(f"The {what} file {path} does not exist.")
    except (OSError, ValueError) as e:
        print(f"The {what} file {path} cannot be read: {e}")
    sys.exit(2)


def file_name(key):
    """The workbook of a table, as 7.Write-Tables.py names it (helpers/output_files.json)."""
    return TABLE_FILES[key]


# ---------------------------------------------------------------------------
# 1. Table cells
# ---------------------------------------------------------------------------

def check_cells(made_all, paper_all):
    n_equal = n_total = n_diff = 0
    for key, paper in paper_all.items():
        made = made_all.get(key)
        if made is None:
            n = sum(len(r) for r in paper)
            print(f"{key:11s} MISSING: the package did not write this table ({cells(n)}).")
            n_total += n
            n_diff += n
            continue
        equal, total, diffs = compare(made, paper)
        n_equal += equal
        n_total += total
        n_diff += len(diffs)
        if not diffs:
            print(f"{key:11s} same ({total} of {total} cells)")
            continue
        print(f"{key:11s} DIFFERENT: {len(diffs)} of {total} cells differ from the paper")
        for i, j, cm, cp in diffs[:MAX_SHOWN]:
            print(f"    {label(paper if i < len(paper) else made, i, j)}")
            print(f"        package: {show(cm)}")
            print(f"        paper:   {show(cp)}")
        if len(diffs) > MAX_SHOWN:
            print(f"    ... and {len(diffs) - MAX_SHOWN} more")
    extra = sorted(set(made_all) - set(paper_all))
    if extra:
        print("The package also writes tables that paper_values.json does not hold: " + ", ".join(extra))
    print(f"{n_equal} of {n_total} table cells equal the paper.")
    return n_equal, n_total, n_diff


# ---------------------------------------------------------------------------
# 2. Workbooks: caption, note and cells
# ---------------------------------------------------------------------------

def text(v):
    return "" if v is None else str(v)


def check_workbooks(paper):
    keys = list(paper["tables"])
    ok_cap = ok_note = ok_cells = 0
    for key in keys:
        path = TABLE_DIR / file_name(key)
        try:
            ws = load_workbook(path, read_only=True).active
            rows = [[text(v) for v in r] for r in ws.iter_rows(values_only=True)]
        except Exception as e:  # A missing or damaged workbook is a failed check, not a crash.
            print(f"{key:11s} MISSING: {path} cannot be read ({e}).")
            continue
        problems = []
        cells_p = paper["tables"][key]
        caption = rows[0][0] if rows else ""
        note = rows[len(cells_p) + 1][0] if len(rows) > len(cells_p) + 1 else ""
        if caption == paper["captions"][key]:
            ok_cap += 1
        else:
            problems.append(("caption", caption, paper["captions"][key]))
        if note == paper["notes"][key]:
            ok_note += 1
        else:
            problems.append(("note", note, paper["notes"][key]))
        body = rows[1:len(cells_p) + 1]
        want = [[c.replace("N_e", "Ne").replace("N_p", "Np") for c in r] for r in cells_p]
        same = len(body) == len(want) and all(
            b[:len(w)] == w and not any(b[len(w):]) for b, w in zip(body, want))
        if same:
            ok_cells += 1
        else:
            bad = sum(1 for b, w in zip(body, want) for j, c in enumerate(w) if (b[j] if j < len(b) else None) != c)
            bad += abs(len(body) - len(want))
            problems.append(("cells", f"cells or rows that differ from the paper: {bad}", ""))
        if not problems:
            print(f"{key:11s} same (caption, cells and note)")
            continue
        print(f"{key:11s} DIFFERENT in {path.name}:")
        for what, got, exp in problems:
            if what == "cells":
                print(f"    {got}")
            else:
                print(f"    {what} of the workbook: {show(got)}")
                print(f"    {what} of the paper:    {show(exp)}")
    n = len(keys)
    print(f"{ok_cells} of {n} workbooks hold the cells, {ok_cap} of {n} the captions and "
          f"{ok_note} of {n} the notes of the paper.")
    return (ok_cap, n), (ok_note, n), (ok_cells, n)


# ---------------------------------------------------------------------------
# 3. Numbers in the text
# ---------------------------------------------------------------------------

def apply_rule(item, value):
    """Return (passes, value as the rule shows it, what the paper says)."""
    rule = item["rule"]
    if rule == "round":
        d = item["decimals"]
        shown = f"{value:,.{d}f}" if d >= 0 else f"{round(value, d):,.0f}"
        return shown == item["expected"], shown, item["expected"]
    if rule == "text":
        return str(value) == item["expected"], str(value), item["expected"]
    if rule == "range":
        return item["min"] <= value < item["max"], f"{value:.4f}", f"from {item['min']} to below {item['max']}"
    if rule == "above":
        return value > item["min"], f"{value:.4f}", f"above {item['min']}"
    raise ValueError(f"unknown rule {rule} for {item['id']}")


def check_text(made, paper):
    values = {m["id"]: m for m in made}
    ok = 0
    for item in paper["items"]:
        m = values.get(item["id"])
        if m is None:
            print(f"{item['id']:3s} MISSING  the package did not compute this number. Paper: \"{item['paper']}\"")
            continue
        passes, shown, expected = apply_rule(item, m["value"])
        ok += passes
        status = "same     " if passes else "DIFFERENT"
        print(f"{item['id']:3s} {status} {m['quantity']}: package {shown}, paper {expected}")
        if not passes:
            print(f"              Paper ({item['where']}): \"{item['paper']}\"")
    n = len(paper["items"])
    print(f"{ok} of {n} text numbers agree with the paper.")
    return ok, n


# ---------------------------------------------------------------------------
# 4. Figures
# ---------------------------------------------------------------------------

PNG_SIGNATURE = bytes([0x89]) + b"PNG" + bytes([0x0D, 0x0A, 0x1A, 0x0A])


def check_figures(run_start):
    ok = 0
    for key, name in FIGURE_FILES.items():
        path = FIGURE_DIR / name
        try:
            with open(path, "rb") as f:
                is_png = f.read(8) == PNG_SIGNATURE
        except OSError:
            print(f"{key:11s} MISSING: {path} does not exist.")
            continue
        if not is_png:
            print(f"{key:11s} NOT A PNG FILE: {path}")
        # Some file systems store the time in steps of 2 seconds.
        elif run_start is not None and path.stat().st_mtime < run_start - 2:
            print(f"{key:11s} OLD: {name} is older than the start of this run.")
        else:
            ok += 1
            print(f"{key:11s} written ({name}, {path.stat().st_size // 1024} KB)")
    print(f"{ok} of {len(FIGURE_FILES)} figures are in Output/Figures.")
    return ok, len(FIGURE_FILES)


# ---------------------------------------------------------------------------
# 5. Figure 3 points
# ---------------------------------------------------------------------------

TEXT_FIELDS = ("panel", "PPPtype")
NUMBER_FIELDS = ("EffectsizeinSD", "cost_savings")
SLACK = 1e-9  # The slack absorbs the float error of a value at the tolerance.


def point_name(key):
    return f"paper {key[0]}, {key[1]}, {key[2]}"


def number(text):
    """Return the value of a CSV field. Return None if the field is empty or holds no number."""
    try:
        return float(text)
    except (TypeError, ValueError):
        return None


def reference_points(ref):
    """Return the points of helpers/figure_values.json by key. Exit with code 2 if the file is inconsistent."""
    points = {}
    for p in ref["points"]:
        key = (int(p["PaperID"]), p["Programname"], p["subject"])
        if key in points:
            print(f"figure_values.json holds the point {point_name(key)} twice.")
            sys.exit(2)
        points[key] = p
    counts = ref["counts"]
    papers = {k[0] for k in points}
    panels = [p["panel"] for p in points.values()]
    if (counts["points"] != len(points) or counts["papers"] != len(papers)
            or any(counts[name] != panels.count(name) for name in set(panels))):
        print("The counts in figure_values.json do not agree with its points.")
        sys.exit(2)
    return points


def read_figure_data(path):
    """Return (points by key, keys that occur more than once), or (None, []) if the file is missing."""
    try:
        with open(path, newline="", encoding="utf-8") as f:
            rows = list(csv.DictReader(f))
    except FileNotFoundError:
        return None, []
    needed = ("PaperID", "Programname", "subject") + TEXT_FIELDS + NUMBER_FIELDS
    lacking = [c for c in needed if rows and c not in rows[0]]
    if lacking:
        print(f"Figure 3   {path.name} has no column " + ", ".join(lacking) + ".")
        return {}, []
    points, twice = {}, []
    for r in rows:
        key = (int(number(r["PaperID"]) or 0), r["Programname"], r["subject"])
        if key in points:
            twice.append(key)
        points[key] = r
    return points, twice


def check_figure_image(path, run_start):
    """Return a list of problems with the image of Figure 3."""
    try:
        name = path.resolve().relative_to(BASE_DIR.resolve()).as_posix()
    except ValueError:
        name = str(path)
    if not path.is_file():
        return [f"the image {name} does not exist"]
    with open(path, "rb") as f:
        if f.read(8) != PNG_SIGNATURE:
            return [f"the image {name} is not a PNG file"]
    # Some file systems store the time in steps of 2 seconds.
    if run_start is not None and path.stat().st_mtime < run_start - 2:
        return [f"the image {name} is older than the start of this run"]
    return []


def check_figure3_points(data_path, ref, image_path, run_start):
    """Return (points that agree, points of the reference, extra points, problems with the image)."""
    want = reference_points(ref)
    tol = ref["tolerance"]
    made, twice = read_figure_data(data_path)
    if made is None:
        print(f"Figure 3   MISSING: {data_path} does not exist.")
        made = {}
    ok, diffs = 0, []
    for key, p in want.items():
        m = made.get(key)
        if m is None:
            diffs.append(f"{point_name(key)}: missing in the figure data")
            continue
        bad = [f"{f} {m[f]} (reference {p[f]})" for f in TEXT_FIELDS if m[f] != p[f]]
        bad += [f"{f} {m[f] or '(empty)'} (reference {p[f]})" for f in NUMBER_FIELDS
                if number(m[f]) is None or abs(number(m[f]) - p[f]) > tol[f] + SLACK]
        if bad or key in twice:
            diffs.append(f"{point_name(key)}: " + ("; ".join(bad) if bad else "the file holds it twice"))
        else:
            ok += 1
    extra = sorted(set(made) - set(want))
    for key in extra:
        m = made[key]
        diffs.append(f"{point_name(key)}: extra point (panel {m['panel']}, EffectsizeinSD {m['EffectsizeinSD']}, "
                     f"cost_savings {m['cost_savings']}) that figure_values.json does not hold")
    if not diffs:
        print(f"Figure 3   same ({ok} of {len(want)} points)")
    else:
        print(f"Figure 3   DIFFERENT: {len(diffs)} {'difference' if len(diffs) == 1 else 'differences'} "
              f"in {data_path.name}")
        for d in diffs[:MAX_SHOWN]:
            print(f"    {d}")
        if len(diffs) > MAX_SHOWN:
            print(f"    ... and {len(diffs) - MAX_SHOWN} more")
    image = check_figure_image(image_path, run_start)
    for problem in image:
        print(f"Figure 3   IMAGE: {problem}.")
    if not image:
        when = " and is newer than the start of the run" if run_start is not None else ""
        print(f"Figure 3   the image {image_path.name} exists{when}.")
    line = f"{ok} of {len(want)} points of Figure 3 agree with figure_values.json"
    if extra:
        line += f", and the figure data hold {len(extra)} other {'point' if len(extra) == 1 else 'points'}"
    print(line + ".")
    return ok, len(want), len(extra), image


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    parser = argparse.ArgumentParser(description="Compare the outputs with the values that the paper prints.")
    parser.add_argument("--tables", default=str(TEMP_DIR / "tables.json"),
                        help="tables that the package writes (default: Temp/tables.json)")
    parser.add_argument("--paper", default=str(CODE_DIR / "helpers" / "paper_values.json"),
                        help="values that the paper prints (default: Code/helpers/paper_values.json)")
    parser.add_argument("--text", default=str(TEMP_DIR / "text_numbers.json"),
                        help="text numbers that the package writes (default: Temp/text_numbers.json)")
    parser.add_argument("--paper-text", default=str(CODE_DIR / "helpers" / "paper_text_values.json"),
                        help="text numbers of the paper (default: Code/helpers/paper_text_values.json)")
    parser.add_argument("--figure", default=str(TEMP_DIR / "figure3_data.csv"),
                        help="points of Figure 3 that the package writes (default: Temp/figure3_data.csv)")
    parser.add_argument("--figure-values", default=str(CODE_DIR / "helpers" / "figure_values.json"),
                        help="reference points of Figure 3 (default: Code/helpers/figure_values.json)")
    args = parser.parse_args()
    # The master script gives the start time of the run in seconds since the epoch.
    start = os.environ.get("REPRO_RUN_START", "").strip()
    run_start = float(start) if start else None

    made_all = load(Path(args.tables), "table")
    paper = load(Path(args.paper), "paper-value")
    made_text = load(Path(args.text), "text-number")
    paper_text = load(Path(args.paper_text), "paper text-number")
    figure_ref = load(Path(args.figure_values), "Figure 3 reference")

    print("1. Table cells (Temp/tables.json against the paper)")
    c_equal, c_total, c_diff = check_cells(made_all, paper["tables"])
    print()
    print("2. Workbooks in Output/Tables/ (caption, cells and note against the paper)")
    cap, note, wb = check_workbooks(paper)
    print()
    print("3. Numbers in the text (Temp/text_numbers.json against the paper)")
    t_ok, t_n = check_text(made_text, paper_text)
    print()
    print("4. Figures in Output/Figures/")
    f_ok, f_n = check_figures(run_start)
    print()
    print("5. Figure 3 points (Temp/figure3_data.csv against helpers/figure_values.json, and the image)")
    p_ok, p_n, p_extra, p_image = check_figure3_points(Path(args.figure), figure_ref,
                                                       FIGURE_DIR / FIGURE_FILES["Figure 3"], run_start)
    print()

    parts = (f"{c_equal} of {c_total} table cells, {wb[0]} of {wb[1]} workbooks, {cap[0]} of {cap[1]} captions, "
             f"{note[0]} of {note[1]} notes and {t_ok} of {t_n} text numbers agree with the paper; "
             f"{f_ok} of {f_n} figures written; {p_ok} of {p_n} points of Figure 3 agree with figure_values.json.")
    if p_extra:
        parts += f" The figure data also hold {p_extra} {'point' if p_extra == 1 else 'points'} that figure_values.json does not hold."
    if p_image:
        parts += " Figure 3: " + "; ".join(p_image) + "."
    passed = (c_diff == 0 and cap[0] == cap[1] and note[0] == note[1] and wb[0] == wb[1] and t_ok == t_n
              and f_ok == f_n and p_ok == p_n and p_extra == 0 and not p_image)
    print((PASS_LINE if passed else FAIL_LINE) + " " + parts)
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
