"""Project folders for the Python scripts.

The master script passes the project root in REPRO_DIR. When a script is run
by hand, the root is the parent of the Code folder.
"""
import os
from pathlib import Path

CODE_DIR = Path(__file__).resolve().parent
BASE_DIR = Path(os.environ.get("REPRO_DIR", CODE_DIR.parent))

CODE_DIR = BASE_DIR / "Code"
DATA_DIR = BASE_DIR / "Data"
TEMP_DIR = BASE_DIR / "Temp"
TABLE_DIR = BASE_DIR / "Tables"
LOG_DIR = BASE_DIR / "logs"
FIG_DIR = BASE_DIR / "Figures"

for d in (TEMP_DIR, TABLE_DIR, LOG_DIR, FIG_DIR):
    d.mkdir(exist_ok=True)
