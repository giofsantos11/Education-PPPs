/*******************************************************************************
* 8.Figure-3.do: draw Figure 3, cost savings and effect sizes of the main estimates
*
* The figure plots the effect size of each main estimate against the cost
* saving per student. The cost saving is the public cost minus the government
* cost of the PPP, in 2017 US$ PPP, after helpers/costs.do. For papers 1 and
* 12 (Andhra Pradesh and Dayton PACE), the PPP cost is the funder cost that the
* database records.
*
* The sample is the sample of Table 3. It holds the main estimates for the
* whole sample (sample type All, Male or Female) that have a cost. The file
* asserts that these points are the rows of Temp/main_selection.csv with an
* RCE. In the current data the figure has 66 points from 35 papers.
*
* The two panels split the points by IncomeClassification. Chile is in the
* low- and middle-income panel, as in Tables 2 and 3.
*
* Inputs:  Temp/Test Scores.dta, Temp/main_selection.csv
* Outputs: Output/Figures/Figure_3.png, Temp/figure3_data.csv
*******************************************************************************/

do "Setup.do"

* This step reads Temp/main_selection.csv. It must not write the file again.
global bw_write_log "0"

*-------------------------------------------------------------------------------
* 1. Select the points: the main estimates of Table 3 with a cost saving
*-------------------------------------------------------------------------------
use "${temp}/Test Scores.dta", clear
do "${code}/helpers/costs.do"
keep if inlist(Sampletype, "All", "Male", "Female")
gen double cost_savings = public_cost_comp - ppp_cost_comp
keep if !missing(cost_savings)
gen str20 subject = strtrim(Typeofsubjectcombinedspecif)
gen str40 panel = cond(IncomeClassification == "Developed", ///
    "High-income countries", "Low- and middle-income countries")
assert inlist(IncomeClassification, "Developed", "Developing")
assert inlist(PPPtype, "Charter", "Voucher")
assert !missing(EffectsizeinSD)

* Every point has an RCE. Thus the points are the estimates that Table 3 pools.
assert !missing(relcost)

keep PaperID Programname countrycode IncomeClassification PPPtype subject ///
    EffectsizeinSD public_cost_comp ppp_cost_comp cost_savings panel
order PaperID Programname countrycode IncomeClassification PPPtype subject ///
    EffectsizeinSD public_cost_comp ppp_cost_comp cost_savings panel
sort PaperID Programname subject
isid PaperID Programname subject

*-------------------------------------------------------------------------------
* 2. Compare the points with the main estimates of Temp/main_selection.csv
*-------------------------------------------------------------------------------
* The main estimates with an RCE for the whole sample are the sample of
* Table 3. The figure must show each of them once. It must show no other estimate.
preserve
import delimited using "${temp}/main_selection.csv", ///
    varnames(1) case(preserve) clear encoding("utf-8")
keep if inlist(Sampletype, "All", "Male", "Female") & !missing(relcost)
keep PaperID Programname subject EffectsizeinSD
rename EffectsizeinSD __es_selection
tempfile selection
save `selection'
restore

merge 1:1 PaperID Programname subject using `selection'
count if _merge != 3
if r(N) > 0 {
    display as error "The points of Figure 3 differ from the main estimates with an RCE in Temp/main_selection.csv:"
    list PaperID Programname subject _merge if _merge != 3, noobs
    exit 9
}
assert abs(EffectsizeinSD - __es_selection) < 1e-6
drop _merge __es_selection

count
display "FIGURE3 points: " r(N)
count if panel == "High-income countries"
display "FIGURE3 high-income points: " r(N)
count if panel == "Low- and middle-income countries"
display "FIGURE3 low- and middle-income points: " r(N)

export delimited using "${temp}/figure3_data.csv", replace

*-------------------------------------------------------------------------------
* 3. Make the labels
*-------------------------------------------------------------------------------
* Each label names one program in one panel. The labels name the outlying
* points and the programs at the edges of each panel. Each panel has at most
* eight labels. Five short names are the same as in the figure of revision 2.
* The variable pos is the clock position of the label. With top = 1, the label
* is at the point of the program with the largest effect size. With top = 0,
* it is at the point with the smallest effect size.
gen str40 short = ""
gen byte pos = .
gen byte top = .
* High-income countries
replace short = "Boston KIPP"                if Programname == "Boston KIPP"
replace short = "Academies (UK)"             if Programname == "Academies (UK)"
replace short = "NYC Promise"                if Programname == "NYC Promise Academy"
replace short = "Ohio online charters"       if Programname == "Ohio online charter schools"
replace short = "Louisiana Scholarship"      if Programname == "Louisiana Scholarship"
replace short = "DC charters"                if Programname == "DC charter schools"
replace short = "Boston UP Academy"          if Programname == "Boston UP Academy"
replace short = "DC Opportunity Scholarship" if Programname == "DC Opportunity Scholarship"
* Low- and middle-income countries
replace short = "Liceo Jubilar"              if Programname == "Liceo Jubilar"
replace short = "Mexico vouchers"            if Programname == "Mexico vouchers"
replace short = "Colegios en Concesion"      if Programname == "Colegios en Concesion"
replace short = "Punjab PSSP"                if Programname == "Punjab School Support Program (PSSP)"
replace short = "SEF (Sindh)"                if Programname == "Sindh Education Foundation (SEF)"
replace short = "AP vouchers"                if Programname == "Andhra Pradesh voucher experiment"
replace short = "PACES (Colombia)"           if Programname == "PACES"
replace short = "Chile vouchers"             if Programname == "Chile universal vouchers"

* The assert stops the run if a program name changes. A changed name removes the label.
egen byte __tag = tag(short) if short != ""
count if __tag == 1
assert r(N) == 16
drop __tag

* By default, the label is to the right of the point with the largest effect
* size. The other positions keep each label clear of the other labels, the
* points, the dashed zero lines, the legends and the panel edges.
replace pos = 3 if short != ""
replace top = 1 if short != ""
replace pos = 9  if inlist(short, "Academies (UK)", "DC Opportunity Scholarship", ///
    "Colegios en Concesion", "Punjab PSSP")
replace pos = 12 if short == "Liceo Jubilar"
replace pos = 6  if short == "Chile vouchers"
replace top = 0  if inlist(short, "Louisiana Scholarship", "Mexico vouchers", "Chile vouchers", ///
    "AP vouchers")

* Each labeled program gets one label, at the point that top selects.
gen double __order = cond(top == 1, -EffectsizeinSD, EffectsizeinSD)
bysort panel short (__order PaperID subject): gen str40 label = short if _n == 1 & short != ""
drop __order
sort PaperID Programname subject

*-------------------------------------------------------------------------------
* 4. Draw the figure
*-------------------------------------------------------------------------------
* The options set every style element, so the figure does not depend on the
* default scheme of the user. Each graph also names the official scheme
* s2color. Colors are RGB values: teal (1 102 94) and brown (140 81 10).
* The figure has no grid lines, so no line crosses a label.
* The axis ranges fit the current data and the labels with a small margin.
* Stata widens an axis if a point falls outside its range, so the figure shows every point.
local style ///
    graphregion(color(white) lcolor(white) margin(small)) ///
    plotregion(color(white) lcolor(white) margin(small)) ///
    xline(0, lcolor(black) lpattern(dash) lwidth(medthin)) ///
    yline(0, lcolor(black) lpattern(dash) lwidth(medthin)) ///
    ytitle("Effect size (Std Dev)", size(small) color(black) margin(r=2)) ///
    xtitle("Cost savings from public provision (2017, US$ PPP)", size(small) color(black) margin(t=2)) ///
    yscale(range(-0.5 0.7) lcolor(black)) ///
    ylabel(-0.4(0.2)0.6, format(%3.1f) angle(horizontal) labsize(small) labcolor(black) ///
        tlcolor(black) nogrid) ///
    xscale(lcolor(black))

local legend ring(0) cols(1) region(lcolor(white) fcolor(white)) size(small) ///
    symxsize(*0.6) keygap(*0.8) rowgap(*0.6)

foreach p in 1 2 {
    if `p' == 1 {
        local cond    `"panel == "High-income countries""'
        local title   "High-income countries"
        local color   "1 102 94"
        local xrange  "-12500 31000"
        local xlabels "-10000(10000)30000"
        local xminor  "xmtick(-5000(10000)25000, tlcolor(black))"
        local legpos  1
    }
    else {
        local cond    `"panel == "Low- and middle-income countries""'
        local title   "Low- and middle-income countries"
        local color   "140 81 10"
        local xrange  "-3900 2500"
        local xlabels "-3000(1000)2000"
        local xminor  ""
        local legpos  7
    }
    twoway ///
        (scatter EffectsizeinSD cost_savings if `cond' & PPPtype == "Charter", ///
            msymbol(Oh) msize(medium) mcolor("`color'") mlwidth(medthin)) ///
        (scatter EffectsizeinSD cost_savings if `cond' & PPPtype == "Voucher", ///
            msymbol(Th) msize(medium) mcolor("`color'") mlwidth(medthin)) ///
        (scatter EffectsizeinSD cost_savings if `cond' & label != "", ///
            msymbol(none) mlabel(label) mlabvposition(pos) mlabgap(tiny) ///
            mlabsize(vsmall) mlabcolor("`color'")), ///
        `style' ///
        xscale(range(`xrange')) ///
        xlabel(`xlabels', format(%9.0fc) labsize(small) labcolor(black) ///
            tlcolor(black) nogrid) ///
        `xminor' ///
        title("`title'", size(medium) color(black) margin(b=2)) ///
        legend(order(1 "Charter schools" 2 "Voucher programs") position(`legpos') `legend') ///
        scheme(s2color) name(fig3_p`p', replace) nodraw
}

graph combine fig3_p1 fig3_p2, cols(2) imargin(small) iscale(1) ///
    graphregion(color(white) lcolor(white) margin(small)) ///
    xsize(16) ysize(8) scheme(s2color) name(fig3, replace)
graph export "${figures}/Figure_3.png", width(3200) replace
graph drop _all
