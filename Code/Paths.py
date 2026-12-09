"""Project folders and output file names for the Python scripts.

The master script passes the project root in REPRO_DIR. When a script is run
by hand, the root is the parent of the Code folder.

The outputs go to Output/: the tables to Output/Tables, the figures to
Output/Figures and the text numbers to Output/ itself. The file names are in
helpers/output_files.json.
"""
import json
import os
from pathlib import Path

CODE_DIR = Path(__file__).resolve().parent
BASE_DIR = Path(os.environ.get("REPRO_DIR", CODE_DIR.parent))

CODE_DIR = BASE_DIR / "Code"
DATA_DIR = BASE_DIR / "Data"
TEMP_DIR = BASE_DIR / "Temp"
OUTPUT_DIR = BASE_DIR / "Output"
TABLE_DIR = OUTPUT_DIR / "Tables"
FIGURE_DIR = OUTPUT_DIR / "Figures"
LOG_DIR = BASE_DIR / "Logs"

for d in (TEMP_DIR, OUTPUT_DIR, TABLE_DIR, FIGURE_DIR, LOG_DIR):
    d.mkdir(parents=True, exist_ok=True)

OUTPUT_FILES = json.loads((CODE_DIR / "helpers" / "output_files.json").read_text(encoding="utf-8"))
TABLE_FILES = OUTPUT_FILES["tables"]
FIGURE_FILES = OUTPUT_FILES["figures"]
TEXT_NUMBERS_FILE = OUTPUT_DIR / OUTPUT_FILES["text_numbers"]
