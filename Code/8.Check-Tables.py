"""8.Check-Tables.py: compare the outputs with the values that the paper prints.

The script does three checks.
1. Table cells. It compares Temp/tables.json, which 7.Write-Tables.py writes,
   with helpers/paper_values.json cell by cell. A cell holds the printed lines
   of the cell joined by newlines. The check compares the full text of the
   cell, so it finds a change in an estimate, a star, a standard error or a
   count.
2. Workbooks. It reads each workbook in Tables/ and compares its caption,
   its cells and its note with the paper (helpers/paper_values.json). The
   workbooks show Ne and Np where Temp/tables.json has N_e and N_p.
3. Numbers in the text. It compares Temp/text_numbers.json with
   helpers/paper_text_values.json. Each number has a rule, for example
   "round to 1 decimal and compare with 1.7".

The "source" entries of the two helper files name the version of the paper.

Exit codes:
    0  all checks pass
    1  one or more values differ from the paper, or an output is missing
    2  an input file is missing or cannot be read

Usage (from any folder):
    python Code/8.Check-Tables.py
    python Code/8.Check-Tables.py --tables OTHER.json    (check another file)
"""
import argparse
import json
import sys
from pathlib import Path

from openpyxl import load_workbook

from Paths import CODE_DIR, TABLE_DIR, TEMP_DIR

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
    """The workbook of a table, as 7.Write-Tables.py names it."""
    if key.startswith("Table"):
        return f"Table{int(key.split()[1]):02d}.xlsx"
    return key.replace(" ", "") + ".xlsx"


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
    args = parser.parse_args()

    made_all = load(Path(args.tables), "table")
    paper = load(Path(args.paper), "paper-value")
    made_text = load(Path(args.text), "text-number")
    paper_text = load(Path(args.paper_text), "paper text-number")

    print("1. Table cells (Temp/tables.json against the paper)")
    c_equal, c_total, c_diff = check_cells(made_all, paper["tables"])
    print()
    print("2. Workbooks in Tables/ (caption, cells and note against the paper)")
    cap, note, wb = check_workbooks(paper)
    print()
    print("3. Numbers in the text (Temp/text_numbers.json against the paper)")
    t_ok, t_n = check_text(made_text, paper_text)
    print()

    parts = (f"{c_equal} of {c_total} table cells, {wb[0]} of {wb[1]} workbooks, {cap[0]} of {cap[1]} captions, "
             f"{note[0]} of {note[1]} notes and {t_ok} of {t_n} text numbers agree with the paper.")
    passed = (c_diff == 0 and cap[0] == cap[1] and note[0] == note[1] and wb[0] == wb[1] and t_ok == t_n)
    print((PASS_LINE if passed else FAIL_LINE) + " " + parts)
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
