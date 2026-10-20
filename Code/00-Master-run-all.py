"""Run the full reproduction: build the dataset, estimate, and write the tables.

Set STATA_EXE to the Stata executable before you run this script, for example

    export STATA_EXE="/Applications/Stata/StataMP.app/Contents/MacOS/stata-mp"   (macOS)
    $env:STATA_EXE="C:\\Program Files\\Stata18\\StataMP-64.exe"                   (Windows)

Then, from the project root:

    python Code/00-Master-run-all.py
"""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CODE_DIR = REPO_ROOT / "Code"
LOG_DIR = REPO_ROOT / "logs"
LOG_DIR.mkdir(exist_ok=True)

env = os.environ.copy()
env["REPRO_DIR"] = str(REPO_ROOT)
stata_exe = env.get("STATA_EXE")
if not stata_exe:
    sys.exit("STATA_EXE is not set. Set it to the full path of your Stata executable (see the README).")

# The batch flag is /e for Stata on Windows and -b on macOS and Linux.
BATCH_FLAG = "/e" if os.name == "nt" else "-b"
ERROR_LINE = re.compile(r"^r\(\d+\);", re.M)


def run_stata(do_file):
    print("Stata :", do_file, flush=True)
    subprocess.run([stata_exe, BATCH_FLAG, "do", do_file], check=True, env=env, cwd=CODE_DIR)
    # Stata names the batch log after the file name up to the first dot,
    # so "3.Pooled-Estimates.do" writes "3.log".
    log = CODE_DIR / (do_file.split(".")[0] + ".log")
    target = LOG_DIR / log.name
    shutil.move(str(log), str(target))
    if ERROR_LINE.search(target.read_text(encoding="utf-8", errors="replace")):
        sys.exit(f"Stata stopped with an error in {do_file}. See {target}.")


def run_py(py_file):
    print("Python:", py_file, flush=True)
    subprocess.run([sys.executable, str(CODE_DIR / py_file)], check=True, env=env, cwd=CODE_DIR)


if __name__ == "__main__":
    # Data
    run_stata("1.Build-Dataset.do")
    run_py("2.Private-Share.py")

    # Estimation (intermediate files in Temp/)
    run_stata("3.Pooled-Estimates.do")
    run_stata("4.Cluster-Robust-SE.do")
    run_stata("5.Sensitivity.do")
    run_stata("6.Student-Weights.do")

    # Tables (in Tables/)
    run_py("7.Write-Tables.py")

    print("Done. The tables are in", REPO_ROOT / "Tables")
