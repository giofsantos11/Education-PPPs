/*******************************************************************************
* Setup.do
*
* Defines the project folders from one root path, so that every do-file runs
* without edits to file paths. The Python master script (00-Master-run-all.py)
* passes the root in the environment variable REPRO_DIR. When a do-file is run
* by hand from the Code folder, the root is the parent of the Code folder.
*
* Every do-file in this package runs this file first.
*******************************************************************************/

clear all
set more off
set varabbrev off
* The paper was produced with Stata 19 (StataNow). Row order after sorts
* with ties depends on the Stata version, so the package sets no version.

local repro : env REPRO_DIR
if "`repro'" == "" {
    local repro = c(pwd)
    local repro = subinstr("`repro'", "\", "/", .)
    if substr("`repro'", -5, .) == "/Code" {
        local repro = substr("`repro'", 1, length("`repro'") - 5)
    }
}

global dir    "`repro'"
global code   "${dir}/Code"
global data   "${dir}/Data"
global temp   "${dir}/Temp"
global logs   "${dir}/logs"
global output "${dir}/Output"
global tables "${output}/Tables"
global figures "${output}/Figures"

* Stata mkdir makes no parent folders, so the loop makes Output before
* Tables and Figures.
foreach f in temp logs output tables figures {
    capture mkdir "${`f'}"
}

* The analysis sample: one main estimate per paper, program, subject and
* sample type (see helpers/select_main.do).
global bw_sample "main"
