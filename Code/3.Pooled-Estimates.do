/*******************************************************************************
* 3.Pooled-Estimates.do: pooled effect sizes and RCE by group
*
* Pools the main estimates with the baseline weight (helpers/pool.do) by each
* grouping of the paper. Output in Temp/:
* - Pooled_Estimates_TestScores_ALL_BW.xlsx      effect sizes (Tables 2 and 8,
*                                                Appendix A)
* - Pooled_Estimates_TestScores_RELCOST_BW.xlsx  RCE (Tables 3, 4, 5 and 7,
*                                                Appendix B)
* - headline.csv                                 full sample, PPP type, country
*                                                group and type by group
* - main_selection.csv                           the main estimate of each unit
*******************************************************************************/

do "Setup.do"
set varabbrev off
global bw_write_log "1"
global filename "Pooled_Estimates_TestScores"

* Delete the old workbooks first. putexcel does not clear rows from an earlier
* run, so a sheet with fewer rows would keep old rows at the bottom.
capture erase "${temp}/${filename}_ALL_BW.xlsx"
capture erase "${temp}/${filename}_RELCOST_BW.xlsx"

do "${code}/helpers/pool.do"

use "${temp}/Test Scores.dta", clear
do "${code}/helpers/costs.do"
replace Yearlevel = "" if Yearlevel == "Primary and Secondary"
gen studyid = PaperID

tempfile original
save `original', replace

*-------------------------------------------------------------------------------
* Headline cells: full sample, PPP type, country group, and type x group
*-------------------------------------------------------------------------------
capture program drop bw_headline
program define bw_headline
    syntax , metric(string) fh(string)
    preserve
    keep if inlist(Sampletype, "All", "Male", "Female")
    gen str20 __type = PPPtype
    gen str30 __grp  = countrygroup
    local subjects `" "All subjects" "Language" "Math" "'
    foreach subj of local subjects {
        if "`subj'" == "All subjects" local sc "1"
        else local sc `"Typeofsubjectcombinedspecif=="`subj'""'
        foreach t in "All PPPs" "Charter" "Voucher" {
            if "`t'" == "All PPPs" local tc "1"
            else local tc `"__type=="`t'""'
            foreach g in "All countries" "US only" "Other high inc." "Low & middle inc." {
                if "`g'" == "All countries" local gc "1"
                else local gc `"__grp=="`g'""'
                capture bw_pool eff_size std_error if `sc' & `tc' & `gc', null(${bw_null})
                if _rc continue
                file write `fh' `""`metric'","`subj'","`t'","`g'",`r(theta)',`r(se)',`r(p)',`r(N)',`r(npapers)',`r(tau2)'"' _n
            }
        }
    }
    restore
end

tempname fh
file open `fh' using "${temp}/headline.csv", write replace
file write `fh' "metric,subject,ppp_type,country_group,theta,se,p,n_estimates,n_papers,tau2" _n

*-------------------------------------------------------------------------------
* Effect sizes (SD)
*-------------------------------------------------------------------------------
use `original', clear
gen eff_size  = EffectsizeinSD
gen std_error = SEstd
keep if !missing(eff_size) & !missing(std_error)
* Stars test theta = 0 for effect sizes
global bw_null 0
global suffix "ALL"
do "${code}/helpers/table_generator.do"
bw_headline, metric("ES") fh(`fh')

*-------------------------------------------------------------------------------
* Relative cost-effectiveness
*-------------------------------------------------------------------------------
use `original', clear
keep if !missing(relcost)
gen eff_size  = relcost
gen std_error = relcost_se
* Stars test theta = 1 (parity with public provision) for the RCE
global bw_null 1
global suffix "RELCOST"
do "${code}/helpers/table_generator.do"
bw_headline, metric("RCE") fh(`fh')

file close `fh'
di as result "Done"
