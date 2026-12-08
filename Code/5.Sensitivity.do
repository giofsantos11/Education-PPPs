/*******************************************************************************
* 5.Sensitivity.do: Tables 10 and 11
*
* Table 10: the pooled RCE for other values of the learning benchmark delta,
*           RCE = ((delta + ES) / PPP cost) / (delta / public cost) and
*           SE = (SE_ES / PPP cost) / (delta / public cost), for delta in 0.10,
*           0.15, 0.20, 0.25, 0.30 and 0.33.
* Table 11: the same with delta = 0.25 and the PPP cost raised by an overhead
*           load L of 0, 5, 10, 20 and 30 percent. The public cost does not
*           change.
* Groups: full sample, LMIC, US and other high-income countries. n_programs is
* the number of distinct program names in the cell. Output:
* Temp/sensitivity_delta.csv and Temp/sensitivity_overhead.csv. A check makes
* sure that delta = 0.25 and L = 0 give the main RCE.
* Leave one program out: the pooled RCE of the main sample without one
* program at a time (the text of Section 7 and Figure 4). Output:
* Temp/leave_one_out.csv.
*******************************************************************************/

do "Setup.do"
set varabbrev off

do "${code}/helpers/pool.do"

* The cells of each table. The order is the order of the original CSV files.
local groups `" "Full" "LMIC" "US" "Other HIC" "'

*-------------------------------------------------------------------------------
* bw_sens_data: load the data and rebuild the estimate-level RCE
*-------------------------------------------------------------------------------
* delta() is the public-sector learning benchmark. load() is the PPP overhead.
* The program leaves eff_size_relcost, std_error_relcost and sample_group in
* memory, with the same sample as the originals.
capture program drop bw_sens_data
program define bw_sens_data
    syntax , delta(real) load(real)
    set type float
    use "${temp}/Test Scores.dta", clear
    do "${code}/helpers/costs.do"

    * The variables are float, as in the originals. At delta = 0.25 and load = 0
    * they then equal the database variables relcost and relcost_se exactly.
    gen ppp_cost_loaded = ppp_cost_comp * (1 + `load')
    gen eff_size_relcost = ///
        ((`delta' + EffectsizeinSD) / ppp_cost_loaded) / (`delta' / public_cost_comp)
    gen std_error_relcost = ///
        (SEstd / ppp_cost_loaded) / (`delta' / public_cost_comp)

    * NYSCSP: government cost not defined, so no RCE
    replace eff_size_relcost  = . if inlist(PaperID, 16, 17, 18, 20)
    replace std_error_relcost = . if inlist(PaperID, 16, 17, 18, 20)

    keep if !missing(eff_size_relcost) & !missing(std_error_relcost)
    keep if inlist(Sampletype, "All", "Male", "Female")

    * Country groups as in the originals
    gen sample_group = "LMIC" if IncomeClassification == "Developing"
    replace sample_group = "US"        if Country1 == "US"
    replace sample_group = "Other HIC" if missing(sample_group) & ///
                                          IncomeClassification == "Developed"
end

*-------------------------------------------------------------------------------
* bw_sens_cell: pool one cell and write one CSV row
*-------------------------------------------------------------------------------
* The cell is the full sample if group() is "Full". Otherwise it is the rows with
* sample_group equal to group(). The program returns theta and se for the check.
capture program drop bw_sens_cell
program define bw_sens_cell, rclass
    syntax , fh(string) param(string) group(string)
    if "`group'" == "Full" local cond "1"
    else local cond `"sample_group == "`group'""'

    local th = .
    local s  = .
    local np = .
    local df = .
    bw_cpool eff_size_relcost std_error_relcost if `cond'
    if !r(empty) {
        local th = r(theta)
        local s  = r(se)
        local np = r(npapers)
        local df = r(df)
    }
    local lo = `th' - invttail(`df', 0.025) * `s'
    local hi = `th' + invttail(`df', 0.025) * `s'

    quietly count if `cond'
    local nest = r(N)
    quietly levelsof Programname if `cond', local(__progs)
    local nprog : word count `__progs'

    file write `fh' `"`param',`group',`th',`s',`lo',`hi',`nest',`nprog'"' _n
    di as txt "  `group':" _col(16) "theta = " %7.3f `th' "  SE = " %7.3f `s' ///
        "  N estimates = " `nest' "  papers = " `np' "  programs = " `nprog'

    return scalar theta = `th'
    return scalar se    = `s'
    return scalar N     = `nest'
end

*-------------------------------------------------------------------------------
* Table 10: sensitivity to delta
*-------------------------------------------------------------------------------
tempname fh
file open `fh' using "${temp}/sensitivity_delta.csv", write replace
file write `fh' "delta,sample,theta,se,lci_95,uci_95,n_estimates,n_programs" _n

foreach d in 0.10 0.15 0.20 0.25 0.30 0.33 {
    bw_sens_data, delta(`d') load(0)
    di _n as txt "{hline 70}" _n "delta = `d'" _n "{hline 70}"
    local i = 0
    foreach grp of local groups {
        local ++i
        bw_sens_cell, fh(`fh') param(`d') group("`grp'")
        if "`d'" == "0.25" {
            local d_th`i' = r(theta)
            local d_se`i' = r(se)
            local d_n`i'  = r(N)
        }
    }
}
file close `fh'
di as result "CSV saved: ${temp}/sensitivity_delta.csv"

*-------------------------------------------------------------------------------
* Table 11: sensitivity to the PPP overhead load (delta = 0.25)
*-------------------------------------------------------------------------------
file open `fh' using "${temp}/sensitivity_overhead.csv", write replace
file write `fh' "overhead,sample,theta,se,lci_95,uci_95,n_estimates,n_programs" _n

foreach L in 0 0.05 0.10 0.20 0.30 {
    bw_sens_data, delta(0.25) load(`L')
    di _n as txt "{hline 70}" _n "Overhead load = `L' (delta = 0.25)" _n "{hline 70}"
    local i = 0
    foreach grp of local groups {
        local ++i
        bw_sens_cell, fh(`fh') param(`L') group("`grp'")
        if "`L'" == "0" {
            local o_th`i' = r(theta)
            local o_se`i' = r(se)
            local o_n`i'  = r(N)
        }
    }
}
file close `fh'
di as result "CSV saved: ${temp}/sensitivity_overhead.csv"

*-------------------------------------------------------------------------------
* Check: delta = 0.25 and load = 0 equal bw_pool on relcost
*-------------------------------------------------------------------------------
* The reference uses the database variables relcost and relcost_se, the NYSCSP
* rule and the sample of 3.Pooled-Estimates.do, and the database variable countrygroup.
use "${temp}/Test Scores.dta", clear
do "${code}/helpers/costs.do"
replace relcost    = . if inlist(PaperID, 16, 17, 18, 20)
replace relcost_se = . if inlist(PaperID, 16, 17, 18, 20)
keep if !missing(relcost)
keep if inlist(Sampletype, "All", "Male", "Female")

di _n as txt "{hline 70}" _n "Check against bw_pool on relcost" _n "{hline 70}"
local refgroups `" "1" `"countrygroup == "Low & middle inc.""' `"countrygroup == "US only""' `"countrygroup == "Other high inc.""' "'
local i = 0
foreach cond of local refgroups {
    local ++i
    quietly bw_pool relcost relcost_se if `cond'
    local r_th = r(theta)
    local r_se = r(se)
    local r_n  = r(N)
    di as txt "  cell `i': relcost theta = " %9.6f `r_th' "  se = " %9.6f `r_se' ///
        "  N = " `r_n' "  | delta 0.25: " %9.6f `d_th`i'' " " %9.6f `d_se`i'' ///
        "  | load 0: " %9.6f `o_th`i'' " " %9.6f `o_se`i''
    assert `r_n' == `d_n`i'' & `r_n' == `o_n`i''
    assert reldif(`r_th', `d_th`i'') < 1e-8 & reldif(`r_th', `o_th`i'') < 1e-8
    assert reldif(`r_se', `d_se`i'') < 1e-8 & reldif(`r_se', `o_se`i'') < 1e-8
}
di as result "Check passed: delta = 0.25 and load = 0 equal bw_pool on relcost."

*-------------------------------------------------------------------------------
* Leave one program out
*-------------------------------------------------------------------------------
* The sample is the main RCE sample of the check above. The first row
* ("(none)") pools the full sample. Each other row drops the estimates of one
* program (Programname) and pools the rest with bw_pool. The 95% CI uses the
* SE clustered by paper and a t distribution with (papers - 1) degrees of
* freedom, as in Table 9. Figure 4 shows these rows; the package writes no
* chart.
tempfile rce_main loo
save `rce_main'
quietly levelsof Programname, local(progs)

tempname L
postfile `L' str80 dropped double(theta se df lci_95 uci_95) long(n_estimates n_papers) ///
    using `loo', replace
quietly bw_pool relcost relcost_se, null(1)
local t = invttail(r(df), 0.025)
post `L' ("(none)") (r(theta)) (r(se)) (r(df)) (r(theta) - `t' * r(se)) ///
    (r(theta) + `t' * r(se)) (r(N)) (r(npapers))
foreach pg of local progs {
    use `rce_main', clear
    drop if Programname == `"`pg'"'
    quietly bw_pool relcost relcost_se, null(1)
    local t = invttail(r(df), 0.025)
    post `L' (`"`pg'"') (r(theta)) (r(se)) (r(df)) (r(theta) - `t' * r(se)) ///
        (r(theta) + `t' * r(se)) (r(N)) (r(npapers))
}
postclose `L'

use `loo', clear
format theta se lci_95 uci_95 %12.6f
list, noobs abbreviate(12) clean
export delimited using "${temp}/leave_one_out.csv", replace
di as result "CSV saved: ${temp}/leave_one_out.csv"
di as result "Done"
