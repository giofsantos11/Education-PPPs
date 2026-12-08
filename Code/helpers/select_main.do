/*******************************************************************************
* helpers/select_main.do: one main estimate per paper, program, subject and sample type
*
* helpers/costs.do runs this file. The rules use only the design of each
* estimate, never its value, SE or p-value. They apply in this order:
* R0 The paper's own main estimate. Data/main_overrides.csv lists values read
*    from the papers (and checked by a second reader): ITT values that the
*    paper prints but the database lacks, and the paper's pooled or primary
*    estimate where the database holds only its parts or a robustness column.
*    When a unit has such values, only they are kept. The rows of paper 117 are
*    ITT values with the label LATE; they get the label ITT.
* R1 Sample and timing. Drop test waves taken less than 6 months after the
*    program starts (papers 1, 18 and 22).
* R2 Subject. Language and math are separate units. A composite score is used
*    only if the paper-program pair and sample type report neither.
* R3 Estimand. Keep the ITT (the effect of the offer) if the unit has one, else
*    the estimate of the effect of attending.
* R4 Follow-up round. Keep the latest round in the papers whose rows are
*    follow-up rounds of the same pupils (papers 1, 11, 18, 22, 23, 110, 144).
* R5 Remaining rows (grade bands, cohorts, cities, school types): their mean.
*    The SE of a mean of k rows uses a correlation of 0.5:
*    SE = sqrt(0.5 * sum(se^2) + 0.5 * (sum se)^2) / k.
* With the global bw_sample set to "all", the file keeps every estimate instead
* (a composite next to its own language or math estimate is still dropped).
* With the global bw_write_log set to 1, it writes Temp/main_selection.csv.
*******************************************************************************/

assert inlist("${bw_sample}", "main", "all")

* __row (the row order of Test Scores.dta) comes from helpers/costs.do
confirm variable __row

*-------------------------------------------------------------------------------
* Robustness sample: every estimate, no composite next to its components
*-------------------------------------------------------------------------------
if "${bw_sample}" == "all" {
    gen byte __lm = inlist(strtrim(Typeofsubjectcombinedspecif), "Language", "Math")
    bysort PaperID Programname Sampletype: egen byte __pair_lm = max(__lm)
    drop if __pair_lm == 1 & __lm == 0
    drop __lm __pair_lm
    sort __row
    exit
}

*-------------------------------------------------------------------------------
* Main sample
*-------------------------------------------------------------------------------
* R0: the paper's own main estimate (main_overrides.csv)
preserve
import delimited using "${data}/main_overrides.csv", ///
    varnames(1) clear stringcols(3 5 8 9 10) encoding("utf-8")
rename template_row __row
rename paperid __ov_paper
keep __row __ov_paper new_subject new_programage new_yearlevel es se label
destring new_programage, replace force
tempfile __ov
save `__ov'
restore

preserve
joinby __row using `__ov'
assert PaperID == __ov_paper
assert Sampletype == "All"
replace Typeofsubjectcombinedspecif = strtrim(new_subject)
replace Programage = new_programage if !missing(new_programage)
replace Yearlevel = strtrim(new_yearlevel) if strtrim(new_yearlevel) != ""
replace EffectsizeinSD = es
replace SEstd = se
replace Effectlabel = "ITT" if label == "ITT"
replace relcost    = ((0.25 + EffectsizeinSD) / ppp_cost_comp) / (0.25 / public_cost_comp)
replace relcost_se = (SEstd / ppp_cost_comp) / (0.25 / public_cost_comp)
gen byte __itt_added = 1
drop __ov_paper new_subject new_programage new_yearlevel es se label
tempfile __add
save `__add'
restore
append using `__add'
replace __itt_added = 0 if missing(__itt_added)

gen str10 __subj = strtrim(Typeofsubjectcombinedspecif)
bysort PaperID Programname Sampletype __subj: egen byte __unit_ov = max(__itt_added)
drop if __unit_ov == 1 & __itt_added == 0

* Paper 117 reports ITT values under the label LATE
replace Effectlabel = "ITT" if PaperID == 117 & strtrim(Effectlabel) == "LATE"

* R1: no test wave earlier than 6 months after the start
drop if inlist(PaperID, 1, 18, 22) & Programage < 0.5

* R2: subject units; a composite only if the unit reports no language or math
gen byte __lm = inlist(__subj, "Language", "Math")
bysort PaperID Programname Sampletype: egen byte __pair_lm = max(__lm)
drop if __pair_lm == 1 & __lm == 0

* R3: the ITT if the unit has one
gen byte __itt = strtrim(Effectlabel) == "ITT"
bysort PaperID Programname Sampletype __subj: egen byte __unit_itt = max(__itt)
drop if __unit_itt == 1 & __itt == 0

* R4: the latest round in the papers whose rows are follow-up rounds
gen byte __round_paper = inlist(PaperID, 1, 11, 18, 22, 23, 110, 144)
bysort PaperID Programname Sampletype __subj: egen double __last = max(Programage) if __round_paper == 1
drop if __round_paper == 1 & Programage != __last

* R5: the mean of the remaining rows
bysort PaperID Programname Sampletype __subj: gen int __k = _N
foreach v in EffectsizeinSD relcost {
    bysort PaperID Programname Sampletype __subj: egen double __m_`v' = mean(`v')
}
foreach v in SEstd relcost_se {
    bysort PaperID Programname Sampletype __subj: egen double __s1_`v' = total(`v'), missing
    bysort PaperID Programname Sampletype __subj: egen double __s2_`v' = total(`v'^2), missing
}
bysort PaperID Programname Sampletype __subj (Yearlevel): gen byte __yl_mixed = Yearlevel[1] != Yearlevel[_N]
bysort PaperID Programname Sampletype __subj: egen byte __yl_any = max(__yl_mixed)
replace Yearlevel = "Primary and Secondary" if __yl_any == 1
bysort PaperID Programname Sampletype __subj: egen byte __n_added = total(__itt_added)

replace EffectsizeinSD = __m_EffectsizeinSD
replace relcost        = __m_relcost
replace SEstd          = sqrt(0.5 * __s2_SEstd + 0.5 * __s1_SEstd^2) / __k
replace relcost_se     = sqrt(0.5 * __s2_relcost_se + 0.5 * __s1_relcost_se^2) / __k
bysort PaperID Programname Sampletype __subj (__row): keep if _n == 1

if "${bw_write_log}" == "1" {
    preserve
    gen str20 estimand_kept = cond(__unit_itt == 1, "ITT", "per participant")
    keep PaperID Programname countrycode Sampletype __subj estimand_kept __k __n_added Yearlevel ///
        EffectsizeinSD SEstd relcost relcost_se
    rename (__subj __k __n_added) (subject rows_averaged values_from_papers)
    order PaperID Programname countrycode Sampletype subject estimand_kept rows_averaged values_from_papers
    sort PaperID Programname Sampletype subject
    export delimited using "${temp}/main_selection.csv", replace
    restore
}

drop __subj __unit_ov __lm __pair_lm __itt __unit_itt __round_paper __last __k __m_* __s1_* __s2_* ///
    __yl_mixed __yl_any __n_added __itt_added
sort __row
