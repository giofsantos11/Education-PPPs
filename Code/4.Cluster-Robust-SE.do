/*******************************************************************************
* 4.Cluster-Robust-SE.do: Table 9
*
* The pooled RCE for the full sample, the country groups and the PPP types,
* with two SEs: the baseline SE, which treats the estimates as independent,
* and the SE clustered by paper. Output: Temp/cluster_robust_se.csv. Table 9
* prints the 95 percent confidence interval from the clustered SE with a t
* distribution with (papers - 1) degrees of freedom.
*******************************************************************************/

do "Setup.do"
set varabbrev off

do "${code}/helpers/pool.do"

*-------------------------------------------------------------------------------
* 1. Load the data and make the RCE sample
*-------------------------------------------------------------------------------
use "${temp}/Test Scores.dta", clear
do "${code}/helpers/costs.do"

* NYSCSP: government cost not defined, so no RCE
replace relcost    = . if inlist(PaperID, 16, 17, 18, 20)
replace relcost_se = . if inlist(PaperID, 16, 17, 18, 20)

gen eff_size  = relcost
gen std_error = relcost_se
keep if !missing(eff_size) & !missing(std_error)

* Keep the main sample rows, as in the paper's headline tables
keep if inlist(Sampletype, "All", "Male", "Female")

* Country groups: LMIC, US and other high-income countries
gen sample_group = "LMIC" if IncomeClassification == "Developing"
replace sample_group = "US"        if Country1 == "US"
replace sample_group = "Other HIC" if missing(sample_group) & ///
                                      IncomeClassification == "Developed"
gen ppp_group = PPPtype

* Trimmed names of the program, the country and the PPP type
gen str program_clean = strtrim(Programname)
gen str country_clean = strtrim(Country1)
gen str ppptype_clean = strtrim(PPPtype)

tempfile rce
save `rce', replace

*-------------------------------------------------------------------------------
* 2. Helper: pool the active sample with bw_pool
*-------------------------------------------------------------------------------
* Returns r(theta) r(se_b) r(se_c) r(lci) r(uci) r(nn_e) r(nn_p).
* se_b is the SE that treats the estimates as independent (r(se_model)).
* se_c is the SE clustered by PaperID (r(se)). It is missing for one paper.
* The 95% CI uses the clustered SE and a t distribution with (papers - 1)
* degrees of freedom, the same rule as the p-values (lead author, 2026-10-16).
capture program drop bw_both
program define bw_both, rclass
    bw_cpool eff_size std_error
    if r(empty) {
        foreach s in theta se_b se_c lci uci nn_e nn_p {
            return scalar `s' = .
        }
        exit
    }
    local theta = r(theta)
    local se_b  = r(se_model)
    local se_c  = r(se)
    local df    = r(df)
    local nn_e  = r(N)
    local nn_p  = r(npapers)
    return scalar theta = `theta'
    return scalar se_b  = `se_b'
    return scalar se_c  = `se_c'
    * t critical value with (papers - 1) degrees of freedom, as for the stars
    return scalar lci   = `theta' - invttail(`df', 0.025) * `se_c'
    return scalar uci   = `theta' + invttail(`df', 0.025) * `se_c'
    return scalar nn_e  = `nn_e'
    return scalar nn_p  = `nn_p'
end

*-------------------------------------------------------------------------------
* 3. Table 9: cluster-robust SEs for the pooled RCE
*-------------------------------------------------------------------------------
capture program drop write_row
program define write_row
    syntax , panel(string) sample(string) fh(string)
    local th  = r(theta)
    local sb  = r(se_b)
    local sc  = r(se_c)
    local ne  = r(nn_e)
    local npr = r(nn_p)
    local wf  = `sc' / `sb'
    file write `fh' `""`panel'","`sample'",`th',`sb',`sc',`ne',`npr',`wf'"' _n
    di as txt `"  `sample': theta = "' %6.3f `th' "  SE (indep.) = " %6.3f `sb' ///
        "  SE (clustered) = " %6.3f `sc' "  ratio = " %6.3f `wf' ///
        "  N = " `ne' "  papers = " `npr'
end

tempname fh
file open `fh' using "${temp}/cluster_robust_se.csv", write replace
file write `fh' "panel,sample,theta,se_baseline,se_clustered,n_estimates,n_papers,widening_factor" _n

* Panel A: full sample
di _n as txt "{hline 70}" _n "Table 9, baseline weight" _n "{hline 70}"
use `rce', clear
bw_both
write_row, panel("A. Full sample") sample("Full sample") fh("`fh'")

* Panel B: country group
foreach grp in LMIC US "Other HIC" {
    use `rce', clear
    keep if sample_group == "`grp'"
    bw_both
    write_row, panel("B. By income group") sample("`grp'") fh("`fh'")
}

* Panel C: PPP type
foreach grp in Voucher Charter {
    use `rce', clear
    keep if ppp_group == "`grp'"
    bw_both
    write_row, panel("C. By PPP type") sample("`grp'") fh("`fh'")
}

* Panel D: program. A program with one paper has no clustered SE.
use `rce', clear
quietly levelsof Programname, local(progs)
foreach pg of local progs {
    use `rce', clear
    keep if Programname == `"`pg'"'
    bw_both
    write_row, panel("D. By program") sample(`"`pg'"') fh("`fh'")
}

file close `fh'
di as result "Saved: ${temp}/cluster_robust_se.csv"

