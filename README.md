# Reproducibility Package
## Project: Education PPPs

---

## 1. Overview

This package contains the data and the code that produce the tables and figures of the paper:
**"Cost-Effectiveness of Charter Schools and Voucher Programs: A Review of Global Evidence"** (October 2026).

### Collaborators
- Diego Angel-Urdinola¹
- Narae Lee¹
- Angelo Santos¹²
- Maurice Kugler²
- Harry Anthony Patrinos³
- Olzhas Zhorayev¹²

¹ World Bank
² George Mason University
³ University of Arkansas

### Software
- Stata
- Python

### Objective
The paper measures the cost-effectiveness of charter schools and voucher programs relative to public provision. It pools the effect sizes on test scores and the relative cost-effectiveness (RCE) of 68 evaluations. The RCE compares the learning per dollar of a program with the learning per dollar of public schools.

One Python master script runs the package from start to end. The script checks the setup and calls Stata in batch mode for the dataset and the estimates. Then it writes the tables with Python and draws the figures with Stata and Python. All outputs go to the folder `Output/`: the tables to `Output/Tables/` and the figures to `Output/Figures/`, with file names that start with the exhibit number of the manuscript.

### Date of Production
October 2026. The authors added the master script in November 2026. In December 2026, they added the figure steps, a fix for runs on Windows and the descriptive names of the outputs.

---

## 2. Data Availability

### Data Availability Statement
- [ ] All data are publicly available.
- [x] Some data cannot be made publicly available.
- [ ] No data can be made publicly available.

### Data Files Used
All input files are in `Data/`.

| File | Content | Source |
|---|---|---|
| `Database_Final.xlsx` | The project database: effect sizes, standard errors, paper metadata and costs (sheets "Test scores", "Equity", "List of papers" and "Costs") | Project team, from the evaluation papers |
| `Database_Final_old.xlsx` | The earlier version of the database. The build reads the rows of six papers (96, 98, 100, 104, 109 and 131) that are only in this file. | Project team |
| `main_overrides.csv` | Main estimates that the papers print but the database does not hold, with the page and table of each value | Project team, from the papers |
| `imputed_costs.csv` | Government costs per pupil for programs that the database does not cost | Project team, from the papers and official statistics (source in each row) |
| `program_units.csv`, `imputed_program_info.csv` | The number of students in each program, for the student weights | Project team, from the papers (source in each row) |
| `program_eval_years.csv` | The evaluation years of each program | Project team, from the papers |
| `wdi_frozen.dta` | The PPP deflator (GDP in constant 2017 PPP dollars divided by GDP in current US dollars) and GDP per capita, for the 51 country-years of the dataset | World Bank, World Development Indicators |
| `owid_private_primary_share.csv` and its metadata file | The share of primary enrollment in private institutions, by country and year | UNESCO Institute for Statistics, through Our World in Data (downloaded on 2026-10-09) |
| `row_order.dta` | The row order of the dataset used for the paper (see `1.Build-Dataset.do`) | Project team |

The two workbooks are copies of the project workbooks. The copies do not hold the comments or the names and e-mail addresses of the editors. They also do not hold the links to other files or the storage path of the originals. Each formula that used a link to another file now holds its last value. All cell values and all sheets are the same as in the originals. The package gives the same outputs with the copies and with the originals.

### Source
The project team built the database from the evaluation papers. The Database Construction section of the paper describes the search and the extraction. The macro data and the private-share data are public, and the package holds frozen copies.

**Statement about Rights**

- [x] I certify that the author(s) of the manuscript have legitimate access to and permission to use the data used in this manuscript.
- [ ] I certify that the author(s) of the manuscript have documented permission to redistribute/publish the data contained within this replication package. Appropriate permission are documented in the LICENSE.txt file.

**Data Access Note:**
The project database is available from the authors on request. The data are in a private GitHub repository for authorized replicators.

---

## 3. Instructions for Replicators

### Prerequisites
1. Get the zip file `Education-PPPs_reproducibility_package.zip`. The private GitHub repository of the project can hold an older version. A clone is this version only if it has the file `Code/helpers/output_files.json`.
2. Install Stata and Python (Section 5).

### Running the Package
Do the following four steps:

**Step 1. Unzip the package.** The zip holds one folder, `Education-PPPs`. You can put this folder in any place.

**Step 2. Install the Python packages.** Open a terminal in the folder `Education-PPPs` and run this command:

```bash
python3 -m pip install -r requirements.txt
```

On Windows, write `python` in place of `python3`. On Windows, the command `py` also starts Python if `python` is not found.

Some systems do not let pip install into the system Python, for example Homebrew Python on macOS and the Python of many Linux systems. Then pip stops with the message "externally-managed-environment". In that case, make a virtual environment in the folder `Education-PPPs` and use its Python for the install and for Step 4:

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python Code/00-Master-run-all.py
```

On Windows, the two last commands are `.venv\Scripts\python -m pip install -r requirements.txt` and `.venv\Scripts\python Code\00-Master-run-all.py`.

**Step 3. Check the two settings lines.** Open `Code/00-Master-run-all.py`. The settings block is at the top of the file:

```python
PROJECT_DIR = r""
STATA_EXE = r""
```

Usually you change nothing.
- `PROJECT_DIR` is the folder that holds `Code/` and `Data/`. If it is empty, the script uses the folder above `Code/`.
- `STATA_EXE` is the full path of the Stata executable. If it is empty, the script uses the environment variable `STATA_EXE` when it is set. Else it searches the usual install folders on macOS, Windows and Linux. The script removes quotes from the value of the variable. If the variable names a missing file, the script prints a note and uses the search.
- The search tests each Stata that it finds with a one-line do-file. It takes the newest version that passes, and Stata/MP before Stata/SE before Stata/BE. Write a path between the quotes only if the script does not find a usable Stata.

**Step 4. Run one command.** Run the master script in a terminal. You can run it from any folder.

macOS and Linux:
```bash
python3 /path/to/Education-PPPs/Code/00-Master-run-all.py
```

Windows (Command Prompt or PowerShell):
```powershell
python C:\path\to\Education-PPPs\Code\00-Master-run-all.py
```

Start the script from a terminal. On Windows, a double click on the file also starts it, but the window closes at the end and you cannot read the result.

### What the Master Script Does
The script first checks Python, the Python packages, the input files and Stata. Then it removes the outputs of an earlier run and runs the eight steps of Section 6 in order. It removes only the files that the steps write, so your own files stay. It stops at the first error and keeps the log of each step in `Logs/`. A table shows "-" for a cell with no estimates. At the end, it prints the time of each step and the folders of the tables and the figures.

### Logs
**Warning: the Stata logs in `Logs/` hold the serial number of your Stata license. Do not publish the folder `Logs/`.** The zip file does not hold a `Logs/` folder, and the file `.gitignore` keeps `Logs/` and all `.log` files out of the GitHub repository.

### Troubleshooting
- If the script prints "Stata was not found", write the full path of the Stata executable in the `STATA_EXE` line. The message gives the line number. Two examples are `/Applications/Stata/StataMP.app/Contents/MacOS/stata-mp` (macOS) and `C:\Program Files\Stata19\StataMP-64.exe` (Windows).
- The script can stop with "This package needs Stata 16 or later" or "No Stata that the search found can run the package". Then write the path of a newer Stata in the `STATA_EXE` line.
- The script can print a note that says "the environment variable STATA_EXE is ..., but that file does not exist". Then correct the variable or remove it.
- If the script prints "These Python packages are missing or too old", run the `pip` command that the message prints. The command uses the same Python that runs the master script. If pip stops with "externally-managed-environment", use the virtual environment of Step 2.
- If the script prints "Stata stopped with an error in ...", read the last lines of the Stata log in the message. The full log is in `Logs/` and has the name of the do-file, for example `Logs/3.Pooled-Estimates.log`. The output of each Python step is in `Logs/` too, for example `Logs/7.Write-Tables.log`.
- If the script prints "The file ... cannot be removed", a table or a dataset is open in Excel or Stata. Close it and run the script again.
- If the script prints "The folder ... cannot be made", the package folder is read-only. Copy the folder `Education-PPPs` to a place where you can write.

---

## 4. List of Exhibits

### Reproducibility Coverage

- [ ] All numbers provided in text in the paper
- [ ] All tables and figures in the paper
- [x] Selected tables and figures in the paper (as explained below)

### Outputs Generated by This Package

All outputs are in the folder `Output/`. Each file name starts with the exhibit number of the manuscript, followed by a short form of its caption. The names are in `Code/helpers/output_files.json`. `7.Write-Tables.py` writes the tables to `Output/Tables/`. `8.Figures.do` and `8.Figure-1.py` draw the figures in `Output/Figures/`. The third column gives the script that makes the estimates or draws the figure.

| Exhibit | Output Filename | Estimates from | Content |
|---|---|---|---|
| Table 2 | `Table2_Effect-Sizes-on-Test-Scores.xlsx` | `3.Pooled-Estimates.do` | Effect sizes on test scores, by country group |
| Table 3 | `Table3_RCE-of-Charter-Schools-and-Voucher-Programs.xlsx` | `3.Pooled-Estimates.do` | RCE by country group |
| Table 4 | `Table4_RCE-by-PPP-Type-and-Education-Level.xlsx` | `3.Pooled-Estimates.do` | RCE by PPP type and education level |
| Table 5 | `Table5_RCE-by-Target-Population.xlsx` | `3.Pooled-Estimates.do` | RCE by target population |
| Table 6 | `Table6_RCE-by-Size-of-Private-Education-Sector.xlsx` | `2.Private-Share.py`, `6.Student-Weights.do` | RCE by the size of the private education sector |
| Table 7 | `Table7_RCE-by-Publication-Status-and-Methodology.xlsx` | `3.Pooled-Estimates.do` | RCE by publication status and methodology |
| Table 8 | `Table8_Effect-Sizes-by-Publication-Status-and-Methodology.xlsx` | `3.Pooled-Estimates.do` | Effect sizes by publication status and methodology |
| Table 9 | `Table9_Cluster-Robust-Standard-Errors.xlsx` | `4.Cluster-Robust-SE.do` | Cluster-robust standard errors |
| Table 10 | `Table10_Sensitivity-to-Learning-Benchmark-Delta.xlsx` | `5.Sensitivity.do` | Sensitivity to the learning benchmark δ |
| Table 11 | `Table11_Sensitivity-to-PPP-Overhead-Loads.xlsx` | `5.Sensitivity.do` | Sensitivity to PPP overhead loads |
| Table 12 | `Table12_RCE-Weighted-by-Student-Population-by-PPP-Type.xlsx` | `6.Student-Weights.do` | RCE weighted by student population, by PPP type |
| Table 13 | `Table13_RCE-Weighted-by-Student-Population-by-Program-Size.xlsx` | `6.Student-Weights.do` | RCE weighted by student population, by program size |
| Appendix A | `AppendixA_Effect-Sizes-by-Country-and-Program.xlsx` | `3.Pooled-Estimates.do` | Effect sizes by country and program |
| Appendix B | `AppendixB_RCE-by-Country-and-Program.xlsx` | `3.Pooled-Estimates.do` | RCE by country and program |
| Appendix D | `AppendixD_Share-of-Private-Provision-by-Country.xlsx` | `2.Private-Share.py` | Share of private provision by country |
| Figure 1 | `Figure1_Conceptual-Gains-from-Competition.png` | `8.Figure-1.py` | Conceptual gains from competition in the delivery of educational services (a stylized illustration with no data) |
| Figure 3 | `Figure3_Cost-Savings-and-Learning-Gains.png` | `8.Figures.do` | Cost savings per student and effect sizes of the 66 main estimates of Table 3, in two panels: high-income countries and low- and middle-income countries |
| Figure 4 | `Figure4_Leave-One-Program-Out.png` | `5.Sensitivity.do`, `8.Figures.do` | Leave-one-program-out robustness check of the pooled RCE |

Each table file holds the caption, the table and the note of the paper. Each cell holds the printed lines of the cell. Examples are the estimate with its stars, the standard error, and the numbers of estimates (Ne) and papers (Np).

### Exhibits Not Produced

- Table 1 and Appendix C describe the programs in words.
- Figure 2 (PRISMA chart) reports the results of the literature search, which are not data of this package.

---

## 5. Requirements

### Computational Requirements

- Operating system: macOS 26 and Windows 11 (tested). The master script also has the Stata search and the batch flag for Linux, but Linux was not tested.
- Internet access: not required.
- Storage: about 3 MB, with the outputs.

### Software Requirements

- **Stata 16 or later.** The package uses only official Stata commands. The `meta` command needs Stata 16 or later, and the preflight checks the version.
  - The authors tested the package with Stata/MP 19.0 on macOS and Stata/SE 19.0 on Windows. After a sort, Stata can put tied rows in a different order on another version, edition or operating system. For this reason, `1.Build-Dataset.do` restores a fixed row order from `Data/row_order.dta` (see `Setup.do`).
  - `Data/wdi_frozen.dta` holds a frozen copy of the WDI series. To download the current series, set the global `refresh_wdi` to 1 in `1.Build-Dataset.do`. This option needs the Stata package `wbopendata` and an internet connection. The results can then differ slightly from the paper.
- **Python 3.9 or later.** The full run was tested with Python 3.12.

**Python Packages**
- pandas 2.0 or later (2.2.3 tested)
- numpy 1.24 or later (1.26.4 tested)
- scipy 1.10 or later (1.13.1 tested)
- openpyxl 3.1 or later (3.1.5 tested)
- matplotlib 3.5 or later (3.9.2 and 3.10.0 tested), for Figure 1

`requirements.txt` lists these packages. Section 3 gives the install command.

### Runtime

- The full run takes a few minutes or less on a laptop. With the preflight, it takes about 20 to 25 seconds on the macOS test machine and about 3 minutes on the Windows test machine.
- Memory use is small.

---

## 6. Code Description

### Master Script

- `00-Master-run-all.py` runs the package from start to end. The settings block at the top holds the two settings `PROJECT_DIR` and `STATA_EXE`. The script finds Stata, does the preflight checks and removes the outputs of an earlier run. Then it runs the eight steps below in order. The files with the same number form one step, so step 8 runs `8.Figures.do` and then `8.Figure-1.py`. It runs each Stata do-file in batch mode, checks the log for an error and moves the log to `Logs/`.

### Setup Files

- `Setup.do` defines the project folders from one root path. Every do-file runs it first, so no file path needs an edit.
- `Paths.py` defines the same folders for the Python scripts.

### Data Preparation

- `1.Build-Dataset.do` builds the analysis dataset `Temp/Test Scores.dta` from the project database. It harmonizes the identifiers and the categories, and merges the paper metadata and the costs. Then it converts the costs to 2017 PPP dollars and computes the RCE.
- `2.Private-Share.py` finds the share of primary enrollment in private institutions in 2019, the last year before COVID-19. It writes the share and its group for each country and for each estimate.

### Estimation

- `3.Pooled-Estimates.do` selects one main estimate per paper, program, subject and sample type, and pools the estimates by each grouping of the paper. It writes the list of main estimates to `Temp/main_selection.csv`.
- `4.Cluster-Robust-SE.do` compares the baseline standard error with the standard error clustered by paper (Table 9).
- `5.Sensitivity.do` repeats the pooled RCE for other values of δ and for PPP overhead loads (Tables 10 and 11). It also drops one program at a time from the RCE sample (`Temp/leave_one_out.csv`).
- `6.Student-Weights.do` pools the RCE with weights for the number of students in each program (Tables 6, 12 and 13). It also writes the weight share of each program (`Temp/program_weights.csv`). It also counts the main RCE estimates and papers in each country (`Temp/private_share_counts.csv`).

### Tables and Figures

- `7.Write-Tables.py` writes the tables to `Output/Tables/`.
- `8.Figures.do` draws Figures 3 and 4 and saves them to `Output/Figures/`. The points of Figure 3 are the main estimates of Table 3 with a cost after `helpers/costs.do`. The x axis is the public cost minus the government cost of the program, and the y axis is the effect size. For Andhra Pradesh (paper 1) and Dayton PACE (paper 12), the cost of the program is the funder cost that the database records. Figure 4 shows the leave-one-program-out estimates of `Temp/leave_one_out.csv`.
- `8.Figure-1.py` draws Figure 1 (a stylized illustration with no data) and saves it to `Output/Figures/`.

### Helper Files (`Code/helpers/`)

- `pool.do` holds the pooling programs.
  - `bw_pool` pools the estimates. The weight is the random-effects weight 1/(SE² + τ²), divided by the number of estimates that the paper and program contribute to the cell. τ² is the REML estimate of the cell. The standard error is clustered by paper. The RCE tests θ = 1 (parity with public provision), and the effect sizes test θ = 0.
  - `bw_cpool` pools one cell of a table with `bw_pool`. It skips a cell with no estimates and stops the run for any other error.
- `costs.do` sets the government cost of each program.
- `select_main.do` applies the rules that select the main estimates. The rules use the design of each estimate, and never its value or its p-value.
- `value_fixes.do` corrects database values that do not match the papers. Each fix cites the table of the paper.
- `table_generator.do` writes the pooled estimates by group to the two workbooks in `Temp/`.
- `table_specs.json` and `table_text.json` hold the rows, captions and notes of the tables.
- `output_files.json` holds the file names of the tables and the figures.

---

## 7. Folder Structure

The zip file holds `README.md`, `requirements.txt`, `Code/` and `Data/`. The master script makes `Temp/`, `Output/` (with `Tables/` and `Figures/`) and `Logs/` when it runs.

The GitHub repository also holds `Output/` with the outputs of the last run. A new run replaces these files. Its file `.gitignore` keeps `Temp/` and `Logs/` out of the repository.

```text
Education-PPPs/
  ├─ README.md
  ├─ .gitignore  (GitHub repository only)
  ├─ requirements.txt
  ├─ Code/
  │   ├─ 00-Master-run-all.py
  │   ├─ Paths.py
  │   ├─ Setup.do
  │   ├─ 1.Build-Dataset.do
  │   ├─ 2.Private-Share.py
  │   ├─ 3.Pooled-Estimates.do
  │   ├─ 4.Cluster-Robust-SE.do
  │   ├─ 5.Sensitivity.do
  │   ├─ 6.Student-Weights.do
  │   ├─ 7.Write-Tables.py
  │   ├─ 8.Figures.do
  │   ├─ 8.Figure-1.py
  │   └─ helpers/
  │       ├─ costs.do
  │       ├─ pool.do
  │       ├─ select_main.do
  │       ├─ table_generator.do
  │       ├─ value_fixes.do
  │       ├─ table_specs.json
  │       ├─ table_text.json
  │       └─ output_files.json
  ├─ Data/
  │   └─ Input files (Section 2)
  ├─ Temp/    (made by the run) intermediate datasets, workbooks and CSV files
  ├─ Output/  (made by the run)
  │   ├─ Tables/  the tables of Section 4
  │   └─ Figures/ the figures of Section 4
  └─ Logs/    (made by the run) the log of each step
```
