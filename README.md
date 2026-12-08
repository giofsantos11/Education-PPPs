# Reproducibility Package
## Project: Education PPPs

---

## 1. Overview

This package contains the data and the code that produce the tables and Figure 3 of the paper:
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

One Python master script runs the package from start to end. The script checks the setup and calls Stata in batch mode for the dataset and the estimates. Then it writes the tables with Python and draws Figure 3 with Stata. As the last step, it compares the outputs with the paper: every table cell, every caption and note, and 24 numbers that the text cites. It also compares the 66 points of Figure 3 with the reference points of the package.

### Date of Production
October 2026. The authors added the master script and the check step in November 2026. In December 2026, they added the Figure 3 step and a fix for runs on Windows.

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
| `row_order.dta` | The row order of the dataset used for the paper (see Section 6) | Project team |

The two workbooks are copies of the project workbooks. The copies do not hold the comments or the names and e-mail addresses of the editors. They also do not hold the links to other files or the storage path of the originals. Each formula that used a link to another file now holds its last value. All cell values and all sheets are the same as in the originals. The package gives the same outputs with the copies and with the originals.

### Source
The project team built the database from the evaluation papers. The Database Construction section of the paper describes the search and the extraction. The macro data and the private-share data are public, and the package holds frozen copies.

**Statement about Rights**

- [x] I certify that the author(s) of the manuscript have legitimate access to and permission to use the data used in this manuscript.
- [ ] I certify that the author(s) of the manuscript have documented permission to redistribute/publish the data contained within this replication package. Appropriate permission are documented in the LICENSE.txt file.

**Data Access Note**
The project database is available from the authors on request. The data are in a private GitHub repository for authorized replicators.

---

## 3. Instructions for Replicators

### Prerequisites
1. Get the zip file `Education-PPPs_reproducibility_package.zip`. The private GitHub repository of the project can hold an older version. A clone is this version only if it has the file `Code/helpers/paper_text_values.json`.
2. Install Stata and Python (Section 5).

### Running the Package
Do these four steps.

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
1. The script first does the preflight checks. It checks the Python version, the four Python packages, the input files and the code files. It finds Stata and runs a one-line test in a temporary folder. If one check fails, the script stops before the first step and prints one message.
2. The script removes the outputs of an earlier run. It removes only the files that the steps write, for example `Output/Tables/Table02.xlsx` and `Temp/headline.csv`, and the logs of the steps. Your own files in `Temp/`, `Output/Tables/`, `Output/Figures/` and `logs/` stay. Thus every output comes from the current run.
3. The script runs the nine steps of Section 6 in order and prints the time of each step. It moves each Stata log to `logs/` and keeps the output of each Python step in `logs/`. It stops at the first error. A pooled cell with no estimates is not an error: the table shows "-" for it.
4. At the end, the script prints a summary. The summary gives the time of each step and the folders of the tables and the figure. It also gives the result of the check.

You can run the script again at any time, and it gives the same outputs.

### The Check Step
The last step, `9.Check-Tables.py`, does four checks:
1. **Table cells.** It compares the tables of the run (`Temp/tables.json`) with the values that the paper prints (`Code/helpers/paper_values.json`). It compares the full text of each cell. Thus it finds a change in an estimate, a star, a standard error or a count.
2. **Workbooks.** It reads each workbook in `Output/Tables/`. It compares the caption, the cells and the note of the workbook with the paper.
3. **Numbers in the text.** It compares 24 numbers that the text cites but no table prints (`Output/Tables/Text_Numbers.xlsx`) with the text of the paper (`Code/helpers/paper_text_values.json`). Examples are the sample counts, the range of the leave-one-program-out estimates and the weight shares of programs. Each number has a rule. For example, "about 1.7" passes if the value rounds to 1.7.
4. **Figure 3.** It compares the 66 points of Figure 3 (`Temp/figure3_data.csv`) with the reference points (`Code/helpers/figure_values.json`). Each point must be in the file once, in the same panel and with the same PPP type. The effect size can differ by at most 0.0005 and the cost saving by at most 1 dollar. The file must hold no other point. The image `Output/Figures/Figure_3.png` must exist. In a run of the master script, the image must also be newer than the start of the run.

The script prints one line for each table and each text number, and the lines of the Figure 3 check. The end of a correct run is:

```text
      4. Figure 3 (Temp/figure3_data.csv against helpers/figure_values.json, and the image)
      Figure 3   same (66 of 66 points)
      Figure 3   the image Figure_3.png exists and is newer than the start of the run.
      66 of 66 points of Figure 3 agree with figure_values.json.

      All checks pass: 849 of 849 table cells, 15 of 15 workbooks, 15 of 15 captions, 15 of 15 notes and 24 of 24 text numbers agree with the paper, and 66 of 66 points of Figure 3 agree with figure_values.json.
...
RESULT: All checks pass: 849 of 849 table cells, 15 of 15 workbooks, 15 of 15 captions, 15 of 15 notes and 24 of 24 text numbers agree with the paper, and 66 of 66 points of Figure 3 agree with figure_values.json.
```

If a value differs, the script prints the table, the row, the column, the value of the package and the value of the paper. The master script then reports that the run wrote the outputs but that they differ from the paper, and ends with exit code 1. The outputs are still in `Output/Tables/`.

The paper values come from the October 2026 paper (revision 2 of 2026-10-20) for Tables 2 to 13, Appendix B, Appendix D and the text. For Appendix A, the cells, the caption and the note come from the main-estimates version of 2026-10-16. Revision 2 still prints an older Appendix A that pools all estimates. That older table does not use one main estimate per paper, program, subject and sample type, so the package does not reproduce it.

The reference points of Figure 3 come from the package data. Revision 2 prints a Figure 3 that uses an older version of the dataset. The printed figure puts Chile in the panel "Developed countries" and SEF with the charter schools. It also shows a Toledo point with a cost, and it plots 226 rows of the database. `Output/Figures/Figure_3.png` corrects these points and plots only the 66 main estimates with a cost.

### Logs
**Warning: the Stata logs in `logs/` hold the serial number of your Stata license. Do not publish the folder `logs/`.** The zip file does not hold a `logs/` folder.

### Troubleshooting
- If the script prints "Stata was not found", write the full path of the Stata executable in the `STATA_EXE` line. The message gives the line number. Two examples are `/Applications/Stata/StataMP.app/Contents/MacOS/stata-mp` (macOS) and `C:\Program Files\Stata19\StataMP-64.exe` (Windows).
- The script can stop with "This package needs Stata 16 or later" or "No Stata that the search found can run the package". Then write the path of a newer Stata in the `STATA_EXE` line.
- The script can print a note that says "the environment variable STATA_EXE is ..., but that file does not exist". Then correct the variable or remove it.
- If the script prints "These Python packages are missing or too old", run the `pip` command that the message prints. The command uses the same Python that runs the master script. If pip stops with "externally-managed-environment", use the virtual environment of Step 2.
- If the script prints "Stata stopped with an error in ...", read the last lines of the Stata log in the message. The full log is in `logs/` and has the name of the do-file, for example `logs/3.Pooled-Estimates.log`. The output of each Python step is in `logs/` too, for example `logs/7.Write-Tables.log`.
- If the script prints "The file ... cannot be removed", a table or a dataset is open in Excel or Stata. Close it and run the script again.
- If the script prints "The folder ... cannot be made", the package folder is read-only. Copy the folder `Education-PPPs` to a place where you can write.

---

## 4. List of Exhibits

### Reproducibility Coverage

- [ ] All numbers provided in text in the paper
- [ ] All tables and figures in the paper
- [x] Selected tables and figures in the paper (as explained below)

### Outputs Generated by This Package

`7.Write-Tables.py` writes every table file in the table below to `Output/Tables/`. `8.Figure-3.do` draws Figure 3 in `Output/Figures/`. The third column gives the script that makes the estimates. `9.Check-Tables.py` then compares each output with the paper (Section 3).

| Exhibit | Output Filename | Estimates from | Content |
|---|---|---|---|
| Table 2 | `Table02.xlsx` | `3.Pooled-Estimates.do` | Effect sizes by PPP type |
| Table 3 | `Table03.xlsx` | `3.Pooled-Estimates.do` | RCE by PPP type |
| Table 4 | `Table04.xlsx` | `3.Pooled-Estimates.do` | RCE by PPP type and education level |
| Table 5 | `Table05.xlsx` | `3.Pooled-Estimates.do` | RCE by target population |
| Table 6 | `Table06.xlsx` | `2.Private-Share.py`, `6.Student-Weights.do` | RCE by the size of the private education sector |
| Table 7 | `Table07.xlsx` | `3.Pooled-Estimates.do` | RCE by publication status and methodology |
| Table 8 | `Table08.xlsx` | `3.Pooled-Estimates.do` | Effect sizes by publication status and methodology |
| Table 9 | `Table09.xlsx` | `4.Cluster-Robust-SE.do` | Cluster-robust standard errors |
| Table 10 | `Table10.xlsx` | `5.Sensitivity.do` | Sensitivity to the learning benchmark δ |
| Table 11 | `Table11.xlsx` | `5.Sensitivity.do` | Sensitivity to PPP overhead loads |
| Table 12 | `Table12.xlsx` | `6.Student-Weights.do` | RCE weighted by student population, by PPP type |
| Table 13 | `Table13.xlsx` | `6.Student-Weights.do` | RCE weighted by student population, by program size |
| Appendix A | `AppendixA.xlsx` | `3.Pooled-Estimates.do` | Effect sizes by country and program |
| Appendix B | `AppendixB.xlsx` | `3.Pooled-Estimates.do` | RCE by country and program |
| Appendix D | `AppendixD.xlsx` | `2.Private-Share.py` | Share of private provision by country |
| Figure 3 | `Figure_3.png` | `8.Figure-3.do` | Cost savings per student and effect sizes of the 66 main estimates of Table 3, in two panels: high-income countries and low- and middle-income countries |
| Text | `Text_Numbers.xlsx` | `3.Pooled-Estimates.do`, `5.Sensitivity.do`, `6.Student-Weights.do` | 24 numbers that the text cites and no table prints |

Each table file holds the caption, the table and the note of the paper. Each cell holds the printed lines of the cell. Examples are the estimate with its stars, the standard error, and the numbers of estimates (Ne) and papers (Np). `7.Write-Tables.py` also writes all tables to `Temp/tables.json` and the text numbers to `Temp/text_numbers.json` for the check step.

The package does not produce these exhibits:
- Table 1 and Appendix C describe the programs in words.
- The package does not draw Figures 1, 2 and 4. `Temp/leave_one_out.csv` holds the estimates that Figure 4 shows.

The text also cites numbers that need data outside the package, for example the results of the literature search. The package does not produce these numbers.

---

## 5. Requirements

### Computational Requirements

- Operating system: macOS 26 (tested). The master script also has the Stata search and the batch flag for Windows and Linux. The tests ran only on macOS.
- Internet access: not required.
- Storage: about 3 MB, with the outputs.

### Software Requirements

- **Stata 16 or later.** The package uses only official Stata commands. The `meta` command needs Stata 16 or later, and the preflight checks the version.
  - The tests of the exact match with the paper used only Stata/MP 19.0. After a sort, the order of tied rows can depend on the Stata version (see `Setup.do`). With an older Stata, the check step shows any difference.
  - The option to download the current WDI series (Section 6) needs the Stata package `wbopendata`.
- **Python 3.9 or later.** The full run was tested with Python 3.12.

**Python Packages**
- pandas 2.0 or later (2.2.3 tested)
- numpy 1.24 or later (1.26.4 tested)
- scipy 1.10 or later (1.13.1 tested)
- openpyxl 3.1 or later (3.1.5 tested)

`requirements.txt` lists these packages. Section 3 gives the install command.

### Runtime

- The full run takes less than one minute on a laptop. On the test machine, a full run with the preflight takes 17 to 23 seconds.
- Memory use is small.

---

## 6. Code Description

### Master Script

- `00-Master-run-all.py` runs the package from start to end. The settings block at the top holds the two settings `PROJECT_DIR` and `STATA_EXE`. The script finds Stata, does the preflight checks and removes the outputs of an earlier run. Then it runs the nine steps below in order. It runs each Stata do-file in batch mode, checks the log for an error and moves the log to `logs/`.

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

### Tables, Figure 3 and Check

- `7.Write-Tables.py` writes the tables and the text numbers of Section 4 to `Output/Tables/`, `Temp/tables.json` and `Temp/text_numbers.json`.
- `8.Figure-3.do` draws Figure 3 (`Output/Figures/Figure_3.png`). The points are the main estimates of Table 3 with a cost after `helpers/costs.do`. The x axis is the public cost minus the government cost of the program, and the y axis is the effect size. For Andhra Pradesh (paper 1) and Dayton PACE (paper 12), the cost of the program is the funder cost that the database records. The do-file stops if the points differ from the main estimates with an RCE in `Temp/main_selection.csv`. It also writes the points to `Temp/figure3_data.csv`.
- `9.Check-Tables.py` does the four checks of Section 3. It prints one line per table and per text number, and a total line. It returns exit code 1 if a value differs. You can also run it alone: `python3 Code/9.Check-Tables.py`.

### Helper Files (`Code/helpers/`)

- `pool.do` holds the pooling programs.
  - `bw_pool` pools the estimates. The weight is the random-effects weight 1/(SE² + τ²), divided by the number of estimates that the paper and program contribute to the cell. τ² is the REML estimate of the cell. The standard error is clustered by paper. The RCE tests θ = 1 (parity with public provision), and the effect sizes test θ = 0.
  - `bw_cpool` pools one cell of a table with `bw_pool`. It skips a cell with no estimates and stops the run for any other error.
- `costs.do` sets the government cost of each program.
- `select_main.do` applies the rules that select the main estimates. The rules use the design of each estimate, and never its value or its p-value.
- `value_fixes.do` corrects database values that do not match the papers. Each fix cites the table of the paper.
- `table_generator.do` writes the pooled estimates by group to the two workbooks in `Temp/`.
- `table_specs.json` and `table_text.json` hold the rows, captions and notes of the tables.
- `paper_values.json` holds the 849 table cells, the 15 captions and the 15 notes as the paper prints them. Its `source` entry names the version of the paper for each table (Section 3).
- `paper_text_values.json` holds the 24 text numbers: the sentence of the paper, the value and the rule of each number.
- `figure_values.json` holds the 66 reference points of Figure 3. Each point has the paper, the program, the subject, the panel and the PPP type. It also has the effect size and the cost saving. The file stores the full values of the run, so the tolerance of the check is the same in both directions.

### Two Notes on Exact Reproduction

- **Frozen WDI series.** The World Bank revises the WDI series, so `Data/wdi_frozen.dta` holds the values that the paper used. To download the current series, set the global `refresh_wdi` to 1 in `1.Build-Dataset.do`. The results can then differ slightly from the paper.
- **Row order.** Stata puts tied observations in random order after a sort. Some steps find rows by their position in the dataset (`Data/main_overrides.csv` and `helpers/value_fixes.do`). For this reason, `1.Build-Dataset.do` restores the row order of the paper from `Data/row_order.dta`. `1.Build-Dataset.do` also uses `Data/row_order.dta` to choose which copy of a duplicate row it keeps.

---

## 7. Folder Structure

The zip file holds `README.md`, `requirements.txt`, `Code/` and `Data/`. The master script makes `Temp/`, `Output/Tables/`, `Output/Figures/` and `logs/` when it runs.

The GitHub repository also holds `Output/` with the outputs of the last run. A new run replaces these files.

```text
Education-PPPs/
  ├─ README.md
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
  │   ├─ 8.Figure-3.do
  │   ├─ 9.Check-Tables.py
  │   └─ helpers/
  │       ├─ costs.do
  │       ├─ pool.do
  │       ├─ select_main.do
  │       ├─ table_generator.do
  │       ├─ value_fixes.do
  │       ├─ table_specs.json
  │       ├─ table_text.json
  │       ├─ paper_values.json
  │       ├─ paper_text_values.json
  │       └─ figure_values.json
  ├─ Data/
  │   └─ Input files (Section 2)
  ├─ Temp/      (made by the run) intermediate datasets, workbooks, CSV and JSON files
  ├─ Output/    (made by the run) the outputs of the last run
  │   ├─ Tables/    the tables and the text numbers of Section 4
  │   └─ Figures/   Figure 3 (Figure_3.png)
  └─ logs/      (made by the run) the log of each step
```
