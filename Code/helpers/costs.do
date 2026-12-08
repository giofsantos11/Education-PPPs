/*******************************************************************************
* helpers/costs.do: government costs, value fixes and the main estimates
*
* Runs after the analysis dataset is loaded. It sets the costs that enter the
* RCE, which counts government spending only:
* - NYSCSP (papers 16, 17, 18 and 20): a private foundation paid the
*   scholarships, so the government cost is not defined and the RCE is missing.
*   The effect sizes stay in the effect-size tables.
* - Liberia (papers 22 and 140): the government payment per pupil (about US$70
*   in the first year and US$50 later, the same as for a public school).
* - NYC Promise Academy (paper 68): public funding of US$12,443 per pupil out of
*   the total of US$19,272.
* - Quebec private school subsidies (paper 108) and Academies in England (paper
*   110): government costs from official sources (Data/imputed_costs.csv),
*   converted with the same PPP deflator as all other costs.
* All other costs stay as recorded in the database. The RCE and its SE are then
* recomputed: RCE = ((0.25 + ES) / PPP cost) / (0.25 / public cost) and
* SE(RCE) = (SE / PPP cost) / (0.25 / public cost).
*
* The file then runs helpers/value_fixes.do and helpers/select_main.do.
*******************************************************************************/

capture drop __row
gen long __row = _n - 1

capture drop ppp_cost_database
gen double ppp_cost_database = ppp_cost_comp
label var ppp_cost_database "PPP cost as coded in the database (before government-cost rule)"

* 1. NYSCSP: no government cost
replace ppp_cost_comp = . if inlist(PaperID, 16, 17, 18, 20)

* 2. Liberia: government cost relative to the public cost
replace ppp_cost_comp = public_cost_comp * 70 / 50 if PaperID == 22
replace ppp_cost_comp = public_cost_comp * 50 / 50 if PaperID == 140

* 3. NYC Promise Academy: public funding only
replace ppp_cost_comp = ppp_cost_database * 12443 / 19272 if PaperID == 68

* Recompute the RCE for the changed rows
capture drop __cost_changed
gen byte __cost_changed = inlist(PaperID, 16, 17, 18, 20, 22, 140, 68)
replace relcost    = ((0.25 + EffectsizeinSD) / ppp_cost_comp) / (0.25 / public_cost_comp) if __cost_changed
replace relcost_se = (SEstd / ppp_cost_comp) / (0.25 / public_cost_comp) if __cost_changed
drop __cost_changed

* 4. Imputed government costs for papers with no cost data in the database
*    (Data/imputed_costs.csv, with the source of each value in the file). The
*    costs in US dollars are converted to 2017 PPP dollars with gdp_deflator,
*    the deflator of all other costs (1.Build-Dataset.do).
*    - Quebec (108): r = 6,913 / 3,695 = 1.87 (CAD, 2004-05).
*    - UK academies (110): r = 5,954.4 / 7,095.4 = 0.84 (GBP, 2011-12).
preserve
import delimited using "${data}/imputed_costs.csv", ///
    varnames(1) clear encoding("utf-8")
keep paperid ppp_cost_usd public_cost_usd
rename paperid PaperID
tempfile __imp
save `__imp'
restore
merge m:1 PaperID using `__imp', keep(master match) nogen
assert !missing(gdp_deflator) if !missing(ppp_cost_usd)
replace ppp_cost_database = ppp_cost_comp if !missing(ppp_cost_usd)
replace ppp_cost_comp    = ppp_cost_usd    * gdp_deflator if !missing(ppp_cost_usd)
replace public_cost_comp = public_cost_usd * gdp_deflator if !missing(public_cost_usd)
replace relcost    = ((0.25 + EffectsizeinSD) / ppp_cost_comp) / (0.25 / public_cost_comp) if !missing(ppp_cost_usd)
replace relcost_se = (SEstd / ppp_cost_comp) / (0.25 / public_cost_comp) if !missing(ppp_cost_usd)
drop ppp_cost_usd public_cost_usd
sort __row

* 5. Database value fixes (lead author, 2026-10-15; see the README)
do "${code}/helpers/value_fixes.do"

* Sample of estimates: main estimates (default) or all estimates (helpers/select_main.do)
do "${code}/helpers/select_main.do"
