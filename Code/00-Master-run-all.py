#!/usr/bin/env python3
# 00-Master-run-all.py
# Runs the full package: it builds the dataset, makes the estimates, writes
# the tables, the figures and the text numbers to Output/, and compares them
# with the paper.
#
# Run it with one command. The commands below start in the folder
# Education-PPPs. From another folder, give the full path of this file.
#     python3 Code/00-Master-run-all.py        (macOS and Linux)
#     python Code\00-Master-run-all.py         (Windows)

# =============================== SETTINGS ===================================
# Check these two lines. Usually you change nothing.
#
# PROJECT_DIR: the folder that holds Code/ and Data/. Empty means the folder
#              one level above Code/, so the package runs from any place.
# STATA_EXE:   the full path of the Stata executable. Empty means that the
#              script uses the environment variable STATA_EXE if it is set.
#              If the variable names a missing file, the script prints a note
#              and uses the automatic search. If the variable is missing or
#              empty, the script also uses the automatic search: it tests each
#              Stata in the usual install folders.
#              Example (macOS):   r"/Applications/StataNow/StataMP.app/Contents/MacOS/stata-mp"
#              Example (Windows): r"C:\Program Files\Stata19\StataMP-64.exe"
PROJECT_DIR = r""
STATA_EXE = r""
# ============================================================================

import sys

MIN_PYTHON = (3, 9)
if sys.version_info < MIN_PYTHON:
    sys.exit("This package needs Python %d.%d or later. This Python is %d.%d (%s)."
             % (MIN_PYTHON + tuple(sys.version_info[:2]) + (sys.executable,)))

import glob
import importlib
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

THIS_FILE = Path(__file__).resolve()

# Python packages and the lowest versions that requirements.txt allows.
PACKAGES = [("pandas", "2.0"), ("numpy", "1.24"), ("scipy", "1.10"), ("openpyxl", "3.1"), ("matplotlib", "3.5")]

# The files in Data/ that the code reads.
DATA_FILES = [
    "Database_Final.xlsx", "Database_Final_old.xlsx", "main_overrides.csv", "imputed_costs.csv",
    "program_units.csv", "imputed_program_info.csv", "program_eval_years.csv", "wdi_frozen.dta",
    "owid_private_primary_share.csv", "row_order.dta",
]

# The files in Code/ that the steps run or read.
CODE_FILES = [
    "Setup.do", "Paths.py", "helpers/pool.do", "helpers/costs.do", "helpers/select_main.do",
    "helpers/value_fixes.do", "helpers/table_generator.do", "helpers/table_specs.json",
    "helpers/table_text.json", "helpers/paper_values.json", "helpers/paper_text_values.json",
    "helpers/figure_values.json",
    "helpers/output_files.json",
]

# The outputs (helpers/output_files.json): tables in Output/Tables, figures in
# Output/Figures and the text numbers in Output/.
OUTPUT_FOLDERS = ["Output", "Output/Tables", "Output/Figures"]
try:
    _NAMES = json.loads((THIS_FILE.parent / "helpers" / "output_files.json").read_text(encoding="utf-8"))
    TABLE_FILES = ["Output/Tables/" + name for name in _NAMES["tables"].values()]
    FIGURE_FILES = ["Output/Figures/" + name for name in _NAMES["figures"].values()]
    TEXT_FILE = "Output/" + _NAMES["text_numbers"]
except (OSError, ValueError, KeyError, TypeError, AttributeError) as e:
    print("\nSTOPPED: The file Code/helpers/output_files.json is missing or cannot be read (" + str(e) + ").\n"
          "Unzip the package again, or copy the files from the original package.", file=sys.stderr, flush=True)
    sys.exit(1)
FIGURE_STATA = [f for f in FIGURE_FILES if f.split("/")[-1].startswith(("Figure3_", "Figure4_"))]
FIGURE_PYTHON = [f for f in FIGURE_FILES if f not in FIGURE_STATA]

# LEGACY_OUTPUTS holds the output names of the previous version and the log of
# its Figure 3 step. The clean-up removes these files, so that a folder with the
# previous version keeps no old outputs.
LEGACY_OUTPUTS = ([f"Output/Tables/Table{n:02d}.xlsx" for n in range(2, 14)]
                  + [f"Output/Tables/Appendix{a}.xlsx" for a in "ABD"]
                  + ["Output/Tables/Text_Numbers.xlsx", "Output/Figures/Figure_3.png", "logs/8.Figure-3.log"])

# (kind, file, what the step does, files that the step writes). The master
# deletes these files before the run and checks after each step that the
# step wrote them. It also deletes the logs of the steps and the files in
# LEGACY_OUTPUTS. It deletes no other file.
FILES = [
    ("stata", "1.Build-Dataset.do", "build the analysis dataset", ["Temp/Test Scores.dta"]),
    ("python", "2.Private-Share.py", "share of private provision by country and estimate",
     ["Temp/private_share_by_estimate.csv", "Temp/private_share_by_country.csv"]),
    ("stata", "3.Pooled-Estimates.do", "pooled estimates by group",
     ["Temp/Pooled_Estimates_TestScores_ALL_BW.xlsx", "Temp/Pooled_Estimates_TestScores_RELCOST_BW.xlsx",
      "Temp/headline.csv", "Temp/main_selection.csv"]),
    ("stata", "4.Cluster-Robust-SE.do", "cluster-robust standard errors", ["Temp/cluster_robust_se.csv"]),
    ("stata", "5.Sensitivity.do", "sensitivity to delta and overhead loads, leave one program out",
     ["Temp/sensitivity_delta.csv", "Temp/sensitivity_overhead.csv", "Temp/leave_one_out.csv"]),
    ("stata", "6.Student-Weights.do", "RCE weighted by student population",
     ["Temp/student_weights.csv", "Temp/program_size.csv", "Temp/private_share.csv",
      "Temp/program_weights.csv", "Temp/private_share_counts.csv"]),
    ("python", "7.Write-Tables.py", "write the tables and the text numbers",
     ["Temp/tables.json", "Temp/text_numbers.json"] + TABLE_FILES + [TEXT_FILE]),
    ("stata", "8.Figures.do", "Figures 3 and 4", ["Temp/figure3_data.csv"] + FIGURE_STATA),
    ("python", "8.Figure-1.py", "Figure 1 (conceptual figure)", FIGURE_PYTHON),
    ("check", "9.Check-Tables.py", "compare the outputs with the paper", []),
]

# The files with the same number form one step. Thus step 8 runs both
# 8.Figures.do and 8.Figure-1.py, in the order of FILES.
STEPS = []
for _f in FILES:
    if STEPS and STEPS[-1][0][1].split(".")[0] == _f[1].split(".")[0]:
        STEPS[-1].append(_f)
    else:
        STEPS.append([_f])
PASS_LINE = "All checks pass:"
FAIL_LINE = "The check found differences:"

# A Stata log line such as "r(601);" marks an error.
ERROR_LINE = re.compile(r"^r\(\d+\);", re.M)
# The batch flag is /e for Stata on Windows and -b on macOS and Linux.
BATCH_FLAG = "/e" if os.name == "nt" else "-b"
MIN_STATA = 16  # The meta command needs Stata 16 or later.
MAX_CANDIDATES = 8  # The automatic search tests at most this number of Stata executables.


class Stop(Exception):
    """A failure that ends the run with one clear message and no traceback."""


def say(text=""):
    print(text, flush=True)


def setting_line(name):
    """The line number of a setting in this file, for the error messages."""
    for n, line in enumerate(THIS_FILE.read_text(encoding="utf-8").splitlines(), 1):
        if line.startswith(name + " ="):
            return n
    return 0


def edit_hint(name):
    return f'line {setting_line(name)} of {THIS_FILE} ({name} = r"...")'


# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

def project_dir():
    root = Path(PROJECT_DIR).expanduser().resolve() if PROJECT_DIR.strip() else THIS_FILE.parent.parent
    if not (root / "Code" / "Setup.do").is_file() or not (root / "Data").is_dir():
        raise Stop(f"The folder {root} does not hold the package (Code/Setup.do and Data/).\n"
                   f"Write the folder of the package in {edit_hint('PROJECT_DIR')}, or leave it empty.")
    return root


def edition_rank(exe):
    name = Path(exe).name.lower()
    return 0 if "mp" in name else 1 if "se" in name else 2


def name_version(exe):
    """The version in a folder name such as Stata19 or "Stata 18", else 0.

    Only a number right after "Stata" (or "StataNow") counts, so a folder
    such as "Program Files (x86)" gives no version. The number only orders
    the candidates. The preflight reads the true version from Stata.
    """
    for part in reversed(Path(exe).parent.parts):
        m = re.match(r"(?i)stata(?:now)?[ _-]?(\d+)", part)
        if m:
            return int(m.group(1))
    return 0


def search_stata():
    """All Stata executables in the usual install folders (MP, SE, BE first)."""
    if sys.platform == "darwin":
        names = ["stata-mp", "stata-se", "stata-be", "stata"]
        folders = glob.glob("/Applications/Stata*/") + glob.glob("/Applications/Stata*/Stata*.app/Contents/MacOS/")
    elif os.name == "nt":
        names = ["StataMP-64.exe", "StataNowMP-64.exe", "StataSE-64.exe", "StataNowSE-64.exe",
                 "StataBE-64.exe", "StataNowBE-64.exe", "Stata-64.exe", "StataNow-64.exe"]
        roots = {"C:/Program Files", "C:/Program Files (x86)"}
        roots.update(os.environ[v] for v in ("ProgramFiles", "ProgramW6432", "ProgramFiles(x86)") if v in os.environ)
        folders = [f for r in sorted(roots) for f in glob.glob(os.path.join(r, "Stata*", ""))]
    else:
        names = ["stata-mp", "stata-se", "stata-be", "stata"]
        folders = glob.glob("/usr/local/stata*/")
    found = {}
    for folder in folders:
        for name in names:
            exe = os.path.join(folder, name)
            if os.path.isfile(exe) and os.access(exe, os.X_OK):
                found.setdefault(os.path.realpath(exe), exe)
    for name in names:
        exe = shutil.which(name)
        if exe:
            found.setdefault(os.path.realpath(exe), exe)
    return sorted(found.values(), key=lambda e: (edition_rank(e), -name_version(e), e))


def inside(path):
    """For a folder or a macOS .app bundle, the Stata executable inside it."""
    if os.path.isdir(path):
        for sub in ["", "Contents/MacOS"] + [os.path.relpath(p, path) for p in glob.glob(os.path.join(path, "Stata*.app", "Contents", "MacOS"))]:
            for name in ["stata-mp", "stata-se", "stata-be", "stata", "StataMP-64.exe", "StataSE-64.exe",
                         "StataBE-64.exe", "Stata-64.exe"]:
                exe = os.path.join(path, sub, name)
                if os.path.isfile(exe):
                    return exe
    return path


def stata_candidates():
    """Return (list of Stata executables to test, where they come from)."""
    if STATA_EXE.strip():
        exe = inside(os.path.expanduser(STATA_EXE.strip()))
        if not os.path.isfile(exe):
            raise Stop(f"STATA_EXE is {STATA_EXE}, but that file does not exist.\n"
                       f"Correct {edit_hint('STATA_EXE')}, or leave it empty for the automatic search.")
        return [exe], "the setting STATA_EXE"
    env = os.environ.get("STATA_EXE", "").strip().strip('"').strip("'")
    if env:
        exe = inside(os.path.expanduser(env))
        if os.path.isfile(exe):
            return [exe], "the environment variable STATA_EXE"
        # A variable that another program set can point to a Stata that is
        # gone. The script then uses the automatic search and says so.
        say(f"Note           : the environment variable STATA_EXE is {os.environ['STATA_EXE']}, but that file does "
            "not exist. The script ignores the variable and searches the usual install folders.")
    found = search_stata()
    if not found:
        raise Stop("Stata was not found in the usual install folders.\n"
                   f"Write the full path of the Stata executable in {edit_hint('STATA_EXE')}.\n"
                   r'Example (macOS):   STATA_EXE = r"/Applications/Stata/StataMP.app/Contents/MacOS/stata-mp"' "\n"
                   r'Example (Windows): STATA_EXE = r"C:\Program Files\Stata19\StataMP-64.exe"')
    return found[:MAX_CANDIDATES], "the automatic search"


def pick_stata():
    """Test the Stata candidates and return (exe, version, edition, source, note).

    The automatic search tests each Stata that it finds. It takes the newest
    version that passes the test, and MP before SE before BE for one version.
    A Stata that fails the test (for example Stata 15, or an expired license)
    does not stop the run if another Stata passes.
    """
    candidates, source = stata_candidates()
    if len(candidates) == 1:
        version, edition = check_stata(candidates[0])
        return candidates[0], version, edition, source, ""
    passed, failed = [], []
    for n, exe in enumerate(candidates):
        try:
            version, edition = check_stata(exe)
        except Stop as e:
            failed.append(f"{exe}: {str(e).splitlines()[0]}")
            continue
        passed.append((-version_tuple(version)[0], edition_rank(exe), n, exe, version, edition))
    if not passed:
        raise Stop("No Stata that the search found can run the package:\n    " + "\n    ".join(failed) + "\n"
                   f"Write the full path of Stata {MIN_STATA} or later in {edit_hint('STATA_EXE')}.")
    _, _, _, exe, version, edition = min(passed)
    note = f"tested {len(candidates)} Stata executables"
    if failed:
        note += "; not usable: " + "; ".join(failed)
    return exe, version, edition, source, note


# ---------------------------------------------------------------------------
# Preflight
# ---------------------------------------------------------------------------

def version_tuple(text):
    return tuple(int(n) for n in re.findall(r"\d+", str(text))[:2])


def check_packages(root):
    problems = []
    for name, lowest in PACKAGES:
        try:
            module = importlib.import_module(name)
        except ImportError:
            problems.append(f"{name} (missing)")
            continue
        have = getattr(module, "__version__", "0")
        if version_tuple(have) < version_tuple(lowest):
            problems.append(f"{name} {have} (needs {lowest} or later)")
    if problems:
        raise Stop("These Python packages are missing or too old: " + ", ".join(problems) + ".\n"
                   "Install them with this command, then run the master script again:\n"
                   f'    "{sys.executable}" -m pip install -r "{root / "requirements.txt"}"')


def check_files(root):
    missing = [f"Data/{f}" for f in DATA_FILES if not (root / "Data" / f).is_file()]
    missing += [f"Code/{f}" for f in CODE_FILES + [s[1] for s in FILES] if not (root / "Code" / f).is_file()]
    if missing:
        raise Stop("These files of the package are missing:\n    " + "\n    ".join(missing) + "\n"
                   "Unzip the package again, or copy the files from the original package.")


def check_stata(exe):
    """Run a one-line do-file in a temporary folder. Return the Stata version and edition.

    The temporary folder keeps the batch log of the test out of the package.
    """
    with tempfile.TemporaryDirectory() as tmp:
        Path(tmp, "preflight.do").write_text(
            'display "PREFLIGHT_VERSION " c(stata_version)\n'
            'capture noisily display "PREFLIGHT_EDITION " c(edition_real)\n', encoding="utf-8")
        try:
            subprocess.run([exe, BATCH_FLAG, "do", "preflight.do"], cwd=tmp, timeout=120,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except subprocess.TimeoutExpired:
            raise Stop(f"Stata did not finish a one-line test in 120 seconds: {exe}\n"
                       "Use the console executable (for example stata-mp on macOS, StataMP-64.exe on Windows).")
        except OSError as e:
            raise Stop(f"Stata cannot start: {exe} ({e}).\nCorrect {edit_hint('STATA_EXE')}.")
        log = Path(tmp, "preflight.log")
        text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
    version = re.search(r"^PREFLIGHT_VERSION (\S+)", text, re.M)
    if not version:
        raise Stop(f"Stata did not run a one-line test in batch mode: {exe}\n"
                   "Start Stata once by hand to check the license, or "
                   f"write the path of another Stata executable in {edit_hint('STATA_EXE')}.")
    edition = re.search(r"^PREFLIGHT_EDITION (\S+)", text, re.M)
    major = int(float(version.group(1)))
    if major < MIN_STATA:
        raise Stop(f"This package needs Stata {MIN_STATA} or later. {exe} is Stata {version.group(1)}.\n"
                   f"Write the full path of Stata {MIN_STATA} or later in {edit_hint('STATA_EXE')}.")
    return version.group(1), (edition.group(1) if edition else "")


# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

def clean_outputs(root):
    """Remove the outputs of an earlier run, so that every output comes from this run.

    The function removes only the files that the steps write (FILES) and the
    logs of the steps. It also removes the outputs with the names of the previous
    version (LEGACY_OUTPUTS). Other files in Temp/, Output/ and Logs/ stay.
    """
    for folder in ["Temp"] + OUTPUT_FOLDERS + ["Logs"]:
        try:
            (root / folder).mkdir(exist_ok=True)
        except OSError as e:
            raise Stop(f"The folder {root / folder} cannot be made ({e.strerror}).\n"
                       "The package folder must be writable. Copy the package to a folder where you can write.")
    targets = [root / o for step in FILES for o in step[3]] + [root / o for o in LEGACY_OUTPUTS]
    for step in FILES:
        stem = Path(step[1]).stem
        targets += [root / "Logs" / (stem + ".log"), root / "Code" / (stem + ".log"),
                    root / "Code" / (step[1].split(".")[0] + ".log")]
    for p in targets:
        if not p.exists():
            continue
        try:
            p.unlink()
        except OSError as e:
            raise Stop(f"The file {p} cannot be removed ({e.strerror}). Close it in Excel or Stata, then run again.")


def run_stata(root, exe, env, do_file):
    code, logs = root / "Code", root / "Logs"
    # Stata names the batch log after the do-file. On some systems the name
    # stops at the first dot ("3.Pooled-Estimates.do" writes "3.log").
    names = [do_file.split(".")[0] + ".log", Path(do_file).stem + ".log"]
    target = logs / names[1]
    for p in [code / n for n in names] + [target]:
        if p.exists():
            p.unlink()
    try:
        subprocess.run([exe, BATCH_FLAG, "do", do_file], cwd=code, env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError as e:
        raise Stop(f"Stata cannot start for {do_file}: {e}")
    written = [code / n for n in names if (code / n).is_file()]
    if not written:
        raise Stop(f"Stata did not write a log for {do_file}. Run Code/{do_file} by hand in Stata to see the error.")
    log = max(written, key=lambda p: p.stat().st_mtime)
    shutil.move(str(log), str(target))
    for p in written:
        if p.exists():
            p.unlink()
    text = target.read_text(encoding="utf-8", errors="replace")
    error = ERROR_LINE.search(text)
    if error:
        before = text[:error.start()].rstrip().splitlines()[-6:]
        raise Stop(f"Stata stopped with an error in {do_file}.\nThe last lines of the log are:\n    "
                   + "\n    ".join(before + [error.group(0)]) + f"\nThe full log is {target}.")
    return target


def run_python(root, env, py_file):
    """Run a Python step. Show its output and keep a copy in Logs/. Return (exit code, output lines)."""
    target = root / "Logs" / (Path(py_file).stem + ".log")
    lines = []
    with open(target, "w", encoding="utf-8") as log:
        proc = subprocess.Popen([sys.executable, str(root / "Code" / py_file)], cwd=root / "Code", env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, encoding="utf-8", errors="replace")
        for line in proc.stdout:
            print("      " + line, end="", flush=True)
            log.write(line)
            lines.append(line.rstrip("\n"))
        proc.wait()
    return proc.returncode, lines, target


def check_outputs(root, step, outputs, log):
    missing = [o for o in outputs if not (root / o).is_file()]
    if missing:
        raise Stop(f"{step} ended but did not write: " + ", ".join(missing) + f".\nSee the log {log}.")


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    start = time.time()
    root = project_dir()
    say("Education PPPs: reproduction of the tables and figures of the paper")
    say(f"Project folder : {root}")
    say(f"Python         : {sys.version.split()[0]} ({sys.executable})")

    # Preflight: every check runs before the first step.
    check_packages(root)
    check_files(root)
    exe, version, edition, source, note = pick_stata()
    say(f"Stata          : Stata {version} {edition} ({exe}, from {source})")
    if note:
        say(f"Stata search   : {note}")
    say("Preflight      : Python packages, input files and Stata are ready.")

    clean_outputs(root)
    env = os.environ.copy()
    env["REPRO_DIR"] = root.as_posix()
    env["PYTHONIOENCODING"] = "utf-8"
    # The check step uses the start time to test that Figure 3 comes from this run.
    env["REPRO_RUN_START"] = repr(start)

    times, check_line = [], ""
    for n, group in enumerate(STEPS, 1):
        step_name = ", ".join(f[1] for f in group)
        say()
        say(f"[{n}/{len(STEPS)}] {step_name}: " + "; ".join(f[2] for f in group))
        t0 = time.time()
        logs = []
        for kind, name, what, outputs in group:
            if kind == "stata":
                log = run_stata(root, exe, env, name)
            else:
                code, lines, log = run_python(root, env, name)
                if kind == "check":
                    check_line = next((l for l in reversed(lines) if l.startswith((PASS_LINE, FAIL_LINE))), "")
                    # Exit code 1 with the line of differences means that an output
                    # differs from the paper. Any other failure is an error of the check.
                    if code == 1 and check_line.startswith(FAIL_LINE):
                        times.append((step_name, time.time() - t0))
                        say()
                        say("RESULT: the outputs were written to " + str(root / "Output") + ",")
                        say("but they differ from the paper. The differences are above and in " + str(log) + ".")
                        say(check_line)
                        return 1
                if code != 0:
                    raise Stop(f"{name} stopped with an error. The error is above and in {log}.")
            check_outputs(root, name, outputs, log)
            logs.append(str(log.relative_to(root)))
        times.append((step_name, time.time() - t0))
        say(f"      done in {times[-1][1]:.1f} s. Log: " + ", ".join(logs))

    say()
    say("Summary")
    for name, t in times:
        say(f"    {name:30s} {t:6.1f} s")
    say(f"    {'Total (with preflight)':30s} {time.time() - start:6.1f} s")
    say(f"Tables : {root / 'Output' / 'Tables'} ({len(TABLE_FILES)} tables)")
    say(f"Figures: {root / 'Output' / 'Figures'} ({len(FIGURE_FILES)} figures)")
    say(f"Text   : {root / TEXT_FILE}")
    say(f"Logs   : {root / 'Logs'}")
    say("RESULT: " + check_line)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Stop as e:
        print("\nSTOPPED: " + str(e), file=sys.stderr, flush=True)
        sys.exit(1)
    except KeyboardInterrupt:
        print("\nSTOPPED: the run was stopped by the user.", file=sys.stderr, flush=True)
        sys.exit(130)
