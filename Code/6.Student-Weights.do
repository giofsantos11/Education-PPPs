/*******************************************************************************
* 6.Student-Weights.do: Tables 6, 12 and 13
*
* Pools the main RCE estimates with two weights: (a) the baseline weight of the
* other tables, and (b) the baseline weight multiplied by the number of
* students in the program (Data/program_units.csv). The SE is clustered by
* paper and the p-value tests theta = 1 with a t distribution with (papers - 1)
* degrees of freedom.
* Table 12: by PPP type (Temp/student_weights.csv).
* Table 13: by program size, below 1,000, 1,000 to 9,999 and 10,000 or more
*           students (Temp/program_size.csv).
* Table 6:  by the share of primary enrollment in private institutions in
*           2019, below 10, 10 to 30 and above 30 percent
*           (Temp/private_share.csv; the shares come from 2.Private-Share.py).
* The effective number of programs is the inverse of the sum of squared
* program weight shares.
* The file also writes two inputs for the text of the paper:
* - Temp/program_weights.csv: the share of each program in weights (a) and
*   (b), in the voucher cell and in the cell of all programs (Section 6.5).
* - Temp/private_share_counts.csv: the main RCE estimates and papers in each
*   country, with the group of the private share.
*******************************************************************************/

do "Setup.do"
set varabbrev off

do "${code}/helpers/pool.do"

*-------------------------------------------------------------------------------
* Inputs: program units and sizes, and the private share per estimate
*-------------------------------------------------------------------------------
import delimited using "${data}/program_units.csv", varnames(1) clear ///
    stringcols(2 3 4 5 7) encoding("utf-8")
rename paperid PaperID
rename programname Programname
keep PaperID Programname program_paper_id program_unit n_for_weighting
* Paper 12 has the label Dayton PACE (helpers/value_fixes.do)
replace Programname = "Dayton PACE" if PaperID == 12
tempfile units
save `units'
* Papers 108 and 110 get imputed government costs in helpers/costs.do. Their
* program size comes from Data/imputed_program_info.csv.
import delimited using "${data}/imputed_program_info.csv", varnames(1) clear ///
    encoding("utf-8") stringcols(2 3 4 6 7)
rename paperid PaperID
rename programname Programname
keep PaperID Programname program_paper_id program_unit n_for_weighting
append using `units'
save `units', replace

* Columns 2 to 4 are Programname, countrycode and program_paper_id.
import delimited using "${temp}/private_share_by_estimate.csv", varnames(1) clear ///
    encoding("utf-8") stringcols(2 3 4)
rename paperid PaperID
rename programname Programname
keep PaperID Programname share_2019 group_2019
replace Programname = "Dayton PACE" if PaperID == 12
tempfile shares
save `shares'
import delimited using "${data}/imputed_program_info.csv", varnames(1) clear ///
    encoding("utf-8") stringcols(2 3 4 6 7)
rename paperid PaperID
rename programname Programname
keep PaperID Programname share_2019 group_2019
append using `shares'
save `shares', replace

*-------------------------------------------------------------------------------
* Sample: the RCE sample of 3.Pooled-Estimates.do
*-------------------------------------------------------------------------------
use "${temp}/Test Scores.dta", clear
do "${code}/helpers/costs.do"

* NYSCSP: government cost not defined, so no RCE
replace relcost    = . if inlist(PaperID, 16, 17, 18, 20)
replace relcost_se = . if inlist(PaperID, 16, 17, 18, 20)

keep if !missing(relcost)
keep if inlist(Sampletype, "All", "Male", "Female")
assert !missing(relcost_se)

capture drop _merge
merge m:1 PaperID Programname using `units', keep(master match)
assert _merge == 3
drop _merge
merge m:1 PaperID Programname using `shares', keep(master match)
assert _merge == 3
drop _merge
assert !missing(n_for_weighting, group_2019)

encode program_unit, gen(prog)

* Size groups: below 1,000, 1,000 to 9,999 and 10,000 or more students
gen byte sizegrp = cond(n_for_weighting < 1000, 1, cond(n_for_weighting < 10000, 2, 3))
label define sg 1 "<1,000" 2 "1,000-9,999" 3 "10,000+"
label values sizegrp sg

quietly count
display as text "RCE estimates in the sample: " r(N)
tempfile base
save `base'

*-------------------------------------------------------------------------------
* Result file
*-------------------------------------------------------------------------------
tempfile res
postfile H str12 table str10 rule str20 grp str15 subgrp str15 subject str40 scheme ///
    double(theta se df p) str45 setype int(nest npap nprog ncty) ///
    double(neff neff_pap tau2 se_model) str60 countries using `res', replace

*-------------------------------------------------------------------------------
* Helper programs
*-------------------------------------------------------------------------------
capture program drop effn
program define effn, rclass
    * Effective number of units for a weight: 1 / sum of squared unit shares.
    syntax varname(numeric), by(varname)
    tempvar tot tag sh
    bysort `by': egen double `tot' = total(`varlist')
    egen byte `tag' = tag(`by')
    quietly summarize `varlist'
    gen double `sh' = (`tot' / r(sum))^2 if `tag'
    quietly summarize `sh'
    return scalar neff = 1 / r(sum)
end

capture program drop wstats
program define wstats, rclass
    * Weighted mean, SE clustered by PaperID and t-based p for one weight.
    * The p-value tests theta = 1, parity with public provision.
    * The same estimator as bw_pool, for a weight that is already built.
    syntax varname(numeric), tau2(real) npap(integer)
    local w `varlist'
    quietly summarize relcost [aweight = `w'], meanonly
    return scalar theta = r(mean)

    tempvar wn
    quietly summarize `w', meanonly
    local sumw = r(sum)
    quietly gen double `wn' = (`w' / `sumw')^2 * (relcost_se^2 + `tau2')
    quietly summarize `wn', meanonly
    return scalar se_model = sqrt(r(sum))

    local se = .
    local df = .
    local p  = .
    if `npap' >= 2 {
        quietly regress relcost [aweight = `w'], vce(cluster PaperID)
        local se = _se[_cons]
        local df = e(df_r)
        local p  = 2 * ttail(`df', abs((_b[_cons] - 1) / `se'))
    }
    return scalar se = `se'
    return scalar df = `df'
    return scalar p  = `p'
end

capture program drop bwcell
program define bwcell
    * Pools the cell in memory with (a) and, if students(yes), also with (b).
    syntax, table(string) grp(string) subgrp(string) subject(string) ///
        [rule(string) students]
    quietly count
    local nest = r(N)
    if `nest' == 0 exit
    quietly levelsof PaperID
    local npap = r(r)
    quietly levelsof prog
    local nprog = r(r)
    quietly levelsof countrycode, local(clist) clean
    local ncty : word count `clist'
    local clist : subinstr local clist " " ", ", all
    local setype = cond(`npap' >= 2, "clustered by PaperID, t(papers - 1)", "none (one paper)")

    * (a) Baseline weight from the shared program
    bw_pool relcost relcost_se, null(1)
    local thA  = r(theta)
    local seA  = r(se)
    local dfA  = r(df)
    local pA   = r(p)
    local tau2 = r(tau2)
    local smA  = r(se_model)
    assert r(N) == `nest' & r(npapers) == `npap'

    * Rebuild the weight of (a) with the tau^2 of the cell. The check below
    * makes sure that it is the same weight that bw_pool uses.
    bysort PaperID Programname: gen double k_pp = _N
    gen double w_a = 1 / (relcost_se^2 + `tau2') / k_pp
    wstats w_a, tau2(`tau2') npap(`npap')
    assert reldif(r(theta), `thA') < 1e-9
    assert reldif(r(se_model), `smA') < 1e-9
    if `npap' >= 2 assert reldif(r(se), `seA') < 1e-9

    effn w_a, by(prog)
    local neffA = r(neff)
    effn w_a, by(PaperID)
    local neffpA = r(neff)

    if "`students'" != "" {
        * (b) Baseline weight x students of the program
        gen double w_b = w_a * n_for_weighting
        wstats w_b, tau2(`tau2') npap(`npap')
        local thB = r(theta)
        local seB = r(se)
        local dfB = r(df)
        local pB  = r(p)
        local smB = r(se_model)
        effn w_b, by(prog)
        local neffB = r(neff)
        effn w_b, by(PaperID)
        local neffpB = r(neff)
        post H ("`table'") ("`rule'") ("`grp'") ("`subgrp'") ("`subject'") ///
            ("(b) baseline weight x students") (`thB') (`seB') (`dfB') (`pB') ("`setype'") ///
            (`nest') (`npap') (`nprog') (`ncty') (`neffB') (`neffpB') (`tau2') (`smB') ("`clist'")
    }
    post H ("`table'") ("`rule'") ("`grp'") ("`subgrp'") ("`subject'") ///
        ("(a) baseline weight") (`thA') (`seA') (`dfA') (`pA') ("`setype'") ///
        (`nest') (`npap') (`nprog') (`ncty') (`neffA') (`neffpA') (`tau2') (`smA') ("`clist'")
end

*-------------------------------------------------------------------------------
* Cells
*-------------------------------------------------------------------------------
local subjects `""All subjects" "Language" "Math""'

* Table 12: PPP type and full sample, (a) and (b)
foreach g in Voucher Charter All {
    foreach s of local subjects {
        use `base', clear
        if "`g'" != "All" keep if PPPtype == "`g'"
        if "`s'" != "All subjects" keep if Typeofsubjectcombinedspecif == "`s'"
        bwcell, table("T11") grp("PPP type") subgrp("`g'") subject("`s'") students
    }
}

* Table 13: size group x PPP type, (b) and (a)
forvalues k = 1/3 {
    local kl : label sg `k'
    foreach g in Voucher Charter All {
        foreach s of local subjects {
            use `base', clear
            keep if sizegrp == `k'
            if "`g'" != "All" keep if PPPtype == "`g'"
            if "`s'" != "All subjects" keep if Typeofsubjectcombinedspecif == "`s'"
            bwcell, table("T12") grp("Size `kl'") subgrp("`g'") subject("`s'") students
        }
    }
}

* Table 6: share group (2019 rule) x PPP type, (a), plus all groups together
forvalues k = 1/3 {
    local kl = cond(`k' == 1, "Below 10%", cond(`k' == 2, "10% to 30%", "Above 30%"))
    foreach g in All Voucher Charter {
        foreach s of local subjects {
            use `base', clear
            keep if group_2019 == `k'
            if "`g'" != "All" keep if PPPtype == "`g'"
            if "`s'" != "All subjects" keep if Typeofsubjectcombinedspecif == "`s'"
            * The pooled row of each group also gets the student-weighted scheme (b)
            if "`g'" == "All" bwcell, table("D") rule("2019") grp("`kl'") subgrp("`g'") subject("`s'") students
            else bwcell, table("D") rule("2019") grp("`kl'") subgrp("`g'") subject("`s'")
        }
    }
}
foreach s of local subjects {
    use `base', clear
    if "`s'" != "All subjects" keep if Typeofsubjectcombinedspecif == "`s'"
    bwcell, table("D") rule("all") grp("All groups") subgrp("All") subject("`s'")
}
postclose H

*-------------------------------------------------------------------------------
* Export
*-------------------------------------------------------------------------------
use `res', clear
* Flag the cells with fewer than 4 estimates
gen byte small_cell = nest < 4

preserve
keep if table == "T11"
keep grp subgrp subject scheme theta se df p setype nest npap nprog neff neff_pap tau2 se_model small_cell
export delimited using "${temp}/student_weights.csv", replace
restore

preserve
keep if table == "T12"
keep grp subgrp subject scheme theta se df p setype nest npap nprog neff neff_pap tau2 se_model small_cell
export delimited using "${temp}/program_size.csv", replace
restore

preserve
keep if table == "D"
keep rule grp subgrp subject scheme theta se df p setype nest npap nprog ncty neff countries ///
    small_cell neff_pap tau2 se_model
order rule grp subgrp subject scheme theta se df p setype nest npap nprog ncty neff countries ///
    small_cell neff_pap tau2 se_model
export delimited using "${temp}/private_share.csv", replace
restore

* Show the main rows in the log
list grp subgrp scheme theta se p nest npap nprog neff if subject == "All subjects" & table != "D", ///
    noobs sepby(grp subgrp) abbreviate(12)
list grp subgrp theta se p nest npap nprog ncty small_cell if subject == "All subjects" & table == "D", ///
    noobs abbreviate(12)

*-------------------------------------------------------------------------------
* Weight shares by program (text of Section 6.5)
*-------------------------------------------------------------------------------
* The two blocks below run after all cells. Their sorts then cannot change
* the order of tied rows in the cells above.
* For the voucher cell and the cell of all programs (all subjects), the share
* of each program in weight (a) and in weight (b). tau^2 is the REML estimate
* of the cell, as in bwcell below.
tempfile pw
local first = 1
foreach g in Voucher All {
    use `base', clear
    if "`g'" != "All" keep if PPPtype == "`g'"
    quietly bw_pool relcost relcost_se, null(1)
    local tau2 = r(tau2)
    bysort PaperID Programname: gen double k_pp = _N
    gen double w_a = 1 / (relcost_se^2 + `tau2') / k_pp
    gen double w_b = w_a * n_for_weighting
    bysort program_unit (n_for_weighting): assert n_for_weighting[1] == n_for_weighting[_N]
    gen long n_estimates = 1
    collapse (sum) w_a w_b n_estimates (first) PPPtype n_for_weighting, by(program_unit)
    quietly summarize w_a
    gen double share_baseline = w_a / r(sum)
    quietly summarize w_b
    gen double share_students = w_b / r(sum)
    gen str10 cell = "`g'"
    gen double tau2 = `tau2'
    if `first' == 0 append using `pw'
    save `pw', replace
    local first = 0
}
use `pw', clear
keep cell program_unit PPPtype n_for_weighting n_estimates share_baseline share_students tau2
order cell program_unit PPPtype n_for_weighting n_estimates share_baseline share_students tau2
gsort cell -share_students
export delimited using "${temp}/program_weights.csv", replace
list cell program_unit n_for_weighting share_baseline share_students, noobs abbreviate(14) clean

*-------------------------------------------------------------------------------
* Main RCE estimates and papers by country
*-------------------------------------------------------------------------------
use `base', clear
egen byte paper_tag = tag(countrycode PaperID)
gen long n_estimates = 1
bysort countrycode (group_2019): assert group_2019[1] == group_2019[_N]
collapse (sum) n_estimates n_papers = paper_tag (first) group_2019, by(countrycode)
export delimited using "${temp}/private_share_counts.csv", replace
quietly summarize n_estimates
display as text "Main RCE estimates by country: " r(sum) " estimates in " _N " countries"

display as text "Done"
