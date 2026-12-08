/*******************************************************************************
* 1.Build-Dataset.do
*
* Builds the test-score analysis dataset (Temp/Test Scores.dta) from the
* project database (Data/Database_Final.xlsx). The steps:
* 1. import and append the source sheets
* 2. harmonize identifiers and analysis categories
* 3. merge paper metadata, costs and macro data
* 4. construct the analysis variables (costs in 2017 PPP dollars, RCE)
* 5. label and save the dataset
*
* Macro data: the costs are converted with a PPP deflator from the World Bank
* World Development Indicators (GDP in constant 2017 PPP dollars divided by
* GDP in current US dollars). The series used for the paper are frozen in
* Data/wdi_frozen.dta, because the World Bank revises them. To download the
* current series instead, set the global refresh_wdi to 1 (this needs the
* Stata package wbopendata and an internet connection, and the results can
* then differ slightly from the paper).
*******************************************************************************/

do "Setup.do"
if "${refresh_wdi}" == "" global refresh_wdi 0

*-------------------------------------------------------------------------------
* 1. Import and append source sheets
*-------------------------------------------------------------------------------

import excel "${data}/Database_Final.xlsx", sheet("Equity") firstrow clear

keep if Variable == "Learning outcomes"
replace Sampletype = Equitydescription
gen Subjectsincluded = Specificoutcometestscores
gen Typeofsubjectcombinedspecif = Subjectsincluded
replace Typeofsubjectcombinedspecif = "Other" if strpos(Subjectsincluded, ",") > 0
replace Typeofsubjectcombinedspecif = "Other" if strpos(Subjectsincluded, "and") > 0
gen Yearlevel = Educationallevel
tempfile equity
save `equity', replace


import excel "${data}/Database_Final.xlsx", sheet("Test scores") firstrow clear
destring pvalue, replace
destring SD, replace

append using `equity'
* __src is the position of each row in the two database sheets. Section 4
* uses it to break ties.
gen long __src = _n

*-------------------------------------------------------------------------------
* 2. Fill core identifiers within paper
*-------------------------------------------------------------------------------
*
* Treat spreadsheet placeholders like 0 as missing before backfilling within
* paper. Otherwise they can become the modal value and break downstream merges.
replace Programname = "" if Programname == "0"

* Backfill missing fields within PaperID using the modal value observed in the
* paper. This keeps downstream grouping variables consistent for analysis.
*
* Methodology is included here because Equity rows do not carry their own
* methodology field; they should inherit the paper-level methodology already
* present in the main test-score sheet whenever that exists.
foreach v in Country1 Specificlocation PPPtype Programname Yearlevel Year Methodology {
    tempvar m
    bysort PaperID: egen `m' = mode(`v'), maxmode
    replace `v' = `m' if missing(`v')
}

gen flag = 1 if !inlist(Sampletype, "All")

*-------------------------------------------------------------------------------
* 3. Harmonize analytic categories
*-------------------------------------------------------------------------------
replace Outcometype = "Test Score" if  strpos(Outcometype, "est") > 0
replace Sampletype = "Low income" if  strpos(Sampletype, "Low") > 0
replace Typeofsubjectcombinedspecif = "Language" if inlist(Typeofsubjectcombinedspecif, "English", "Spanish", "ELA", "Reading", "Verbal") | strpos(Typeofsubjectcombinedspecif, "ELA") > 0 | strpos(Typeofsubjectcombinedspecif, "Reading") > 0 
replace Typeofsubjectcombinedspecif = "Other" if inlist(Typeofsubjectcombinedspecif, "Overall", "Test score", "ELA", "Reading")

* Use Other as the canonical label for combined/overall test-score measures.
replace Typeofsubjectcombinedspecif = "Other" if Typeofsubjectcombinedspecif == "Combined"

* Collapse methodology labels to the two categories used in the main outputs.
replace Methodology = "Quasi-experimental" if strpos(lower(Methodology), "value-added") > 0

* Standardize recurring program names so tables and figures use one label.
replace Programname = "Charlotte Scholarship Fund" if Programname == "Charlotte Children's Scholarship Fund"
replace Programname = "Toledo Scholarship Fund" if Programname == "Toledo Children's Scholarship Fund"

* Guard against spreadsheet/import artifacts where blank standardized fields are
* read back as zero. A true zero standard error is not plausible, so recode it
* to missing. For standardized effect sizes, only recode zero to missing when
* the supporting raw fields are also absent, which signals a blank source cell
* rather than a genuine zero estimate.
replace SEstd = . if SEstd == 0
replace EffectsizeinSD = . if EffectsizeinSD == 0 & missing(Coefficient) & missing(SE) & missing(pvalue) & missing(SD)


*-------------------------------------------------------------------------------
* 4. Deduplicate rows and append legacy rows with missing effect sizes
*-------------------------------------------------------------------------------
sort PaperID Yearlevel Effectlabel Sampletype Programage Typeofsubjectcombinedspecif Subjectsincluded EffectsizeinSD

duplicates tag EffectsizeinSD Sampletype SEstd Typeofsubjectcombinedspecif Subjectsincluded flag, gen(tag)

* Keep the copy that the paper used. "duplicates drop" keeps the first copy in
* the sort order, and Stata breaks ties in a sort at random. So another
* computer or Stata edition can keep another copy. Data/row_order.dta holds
* the rows of the paper. __st repeats the sample harmonization of section 5,
* because row_order.dta holds the harmonized sample type.
gen __st = Sampletype
replace __st = "Racial minorities" if __st == "Black" | __st == "Predominantly black and latino" | __st == "Immigrants"
replace __st = "Low income" if __st == "Free lunch recipients" | __st == "Urban" | __st == "Moderate and low income " | __st == "Disadvantaged"
replace __st = "All" if __st == "Male" | __st == "Female"
preserve
use PaperID Programname Sampletype Typeofsubjectcombinedspecif Programage Yearlevel EffectsizeinSD SEstd Definition Effectlabel using "${data}/row_order.dta", clear
rename Sampletype __st
gen byte __paper = 1
tempfile paper_rows
save `paper_rows'
restore
merge m:1 PaperID Programname __st Typeofsubjectcombinedspecif Programage Yearlevel EffectsizeinSD SEstd Definition Effectlabel using `paper_rows', keep(master match) nogen
replace __paper = 0 if missing(__paper)
* Each group of copies with an effect size holds a row of the paper. In one
* group (paper 89, Chicago and Philadelphia) two copies match the same row.
* The paper kept the later row of the database.
bysort EffectsizeinSD SEstd Sampletype flag: egen __n_paper = total(__paper)
assert __n_paper >= 1 if !missing(EffectsizeinSD)
gsort EffectsizeinSD SEstd Sampletype flag -__paper -__src
duplicates drop EffectsizeinSD SEstd Sampletype  flag, force
drop __src __st __paper __n_paper
drop AC - tag


* Some historical rows are stored only in the legacy database. Keep the modern
* dataset, then append the specific legacy papers needed to complete coverage.
drop if missing(EffectsizeinSD)

tempfile chunk1
save `chunk1'

import excel "${data}/Database_Final_old.xlsx", sheet("Test scores") firstrow clear

ren Effectsize EffectsizeinSD
keep if inlist(PaperID,96,98,100,104,109,131)


append using `chunk1'

*-------------------------------------------------------------------------------
* 5. Build country, region, publication, and sample classifications
*-------------------------------------------------------------------------------
* Use Country1 as the canonical country variable throughout the active workflow.
* Country is a legacy import artifact and is not kept in the final Test Scores.dta,
* so all region and income coding should key off Country1 only.
gen Region = "North America" if inlist(Country1, "US", "Canada")
replace Region = "Latin America & Caribbean"    if inlist(Country1, "Chile", "Colombia", "Mexico", "Peru", "Uruguay", "Venezuela")
replace Region = "Europe & Central Asia"        if inlist(Country1, "Denmark", "Netherlands", "Sweden", "UK")
replace Region = "South Asia"                   if inlist(Country1, "India", "Pakistan")
replace Region = "Sub-Saharan Africa"           if inlist(Country1, "Liberia", "Uganda")
replace Region = "East Asia & Pacific"          if inlist(Country1, "Philippines")


gen IncomeClassification = "Developed"
* For this project's grouping convention, treat Chile with the LMIC set rather
* than the high-income comparator group used in standard World Bank income bins.
replace IncomeClassification = "Developing" if inlist(Country1, "India", "Peru", "Mexico", "Philippines", "Chile") | inlist(Country1, "Colombia", "Liberia", "Pakistan", "Venezuela", "Uruguay", "Uganda")


* Merge publication outlet metadata from the master paper list.
preserve
import excel "${data}/Database_Final.xlsx", sheet("List of papers") cellrange(A2:P200) firstrow clear

drop if missing(ID)

ren ID PaperID
keep PaperID Journalpublication

tempfile Program
save `Program'

restore

merge m:1 PaperID using `Program', keep(master match)

* Harmonize sample definitions across papers.
replace Sampletype = "Racial minorities" if Sampletype == "Black" | Sampletype =="Predominantly black and latino" | Sampletype == "Immigrants"
replace Sampletype = "Low income" if Sampletype == "Free lunch recipients" | Sampletype == "Urban" | Sampletype == "Moderate and low income " | Sampletype == "Disadvantaged" 
replace Sampletype = "All" if Sampletype == "Male" | Sampletype == "Female"

* Collapse publication outlets into a compact publication-status taxonomy.
gen journaltype = "Published - No Econ"
replace journaltype = "Not published" if strpos(Journalpublication, "unpublished")>0 | missing(Journalpublication)
replace journaltype = "Published - Econ" if strpos(Journalpublication, "Econom")>0


* Generate 3-digit ISO country codes from the canonical country variable.
gen countrycode = ""

replace countrycode = "CAN" if Country1 == "Canada"
replace countrycode = "CHL" if Country1 == "Chile"
replace countrycode = "COL" if Country1 == "Colombia"
replace countrycode = "DNK" if Country1 == "Denmark"
replace countrycode = "IND" if Country1 == "India"
replace countrycode = "LBR" if Country1 == "Liberia"
replace countrycode = "MEX" if Country1 == "Mexico"
replace countrycode = "NLD" if Country1 == "Netherlands"
replace countrycode = "PAK" if Country1 == "Pakistan"
replace countrycode = "PER"  if Country1 == "Peru"
replace countrycode = "PHL" if Country1 == "Philippines"
replace countrycode = "SWE" if Country1 == "Sweden"
replace countrycode = "GBR" if Country1 == "UK" | Country1 == "United Kingdom"
replace countrycode = "USA" if Country1 == "US" | Country1 == "United States"
replace countrycode = "UGA" if Country1 == "Uganda"
replace countrycode = "URY" if Country1 == "Uruguay"
replace countrycode = "VEN" if Country1 == "Venezuela"

drop _merge

*-------------------------------------------------------------------------------
* 6. Merge costs and macro data
*-------------------------------------------------------------------------------
preserve
import excel "${data}/Database_Final.xlsx", sheet("Costs") firstrow clear

tempfile costs
save `costs'
restore 


merge m:1 PaperID Programname using `costs', keep(master match) nogen

if ${refresh_wdi} == 1 {
    preserve
    * Pull PPP and current GDP series to build a PPP deflator, then merge GDP per
    * capita for the cost-normalized outcome measures.
    wbopendata, indicator("NY.GDP.MKTP.PP.KD")  year(1998:2023) clear
    reshape long yr, i(countrycode) j(year)
    rename yr gdp_ppp
    tempfile gdppp
    save `gdppp'

    wbopendata, indicator("NY.GDP.MKTP.CD")  year(1998:2023) clear
    reshape long yr, i(countrycode) j(year)
    rename yr gdp_current
    merge 1:1 countrycode year using `gdppp', nogen

    gen gdp_deflator = gdp_ppp/gdp_current
    keep countrycode year gdp_deflator 
    rename year Year
    save `gdppp', replace


    wbopendata, indicator("NY.GDP.PCAP.CD")  year(1998:2023) clear
    reshape long yr, i(countrycode) j(year)
    rename yr gdp_pc
    rename year Year
    merge 1:1 countrycode Year using `gdppp', nogen
    save `gdppp', replace


    restore
}
else {
    * The series used for the paper (see the header).
    tempfile gdppp
    preserve
    use "${data}/wdi_frozen.dta", clear
    save `gdppp'
    restore
}



merge m:1 countrycode Year using `gdppp', keep(master match) 


*-------------------------------------------------------------------------------
* 7. Construct reusable analysis variables
*-------------------------------------------------------------------------------
* Create PPP cost in PPP USD 
gen ppp_cost_comp = PPPcostUSD * gdp_deflator
gen public_cost_comp = PublicschoolcostperpupilU * gdp_deflator
gen cost_savings_comp = public_cost_comp - ppp_cost_comp

* Create stable country-group labels used across pooled tables and figures.
gen countrygroup = "US only" if Country1 == "US"
replace countrygroup = "Other high inc." if missing(countrygroup) & IncomeClassification == "Developed"
replace countrygroup = "Low & middle inc." if missing(countrygroup) & IncomeClassification == "Developing"

* Create analysis-ready relative cost-effectiveness variables once in the cleaned
* dataset so downstream plot scripts do not re-derive them independently.
gen relcost = ((0.25 + EffectsizeinSD) / ppp_cost_comp) / (0.25 / public_cost_comp)
gen relcost_se = (SEstd / ppp_cost_comp) / (0.25 / public_cost_comp)
gen z_stat = EffectsizeinSD / SEstd
gen p_value_est = 2 * (1 - normal(abs(z_stat)))
gen sig_5 = p_value_est < 0.05 if !missing(p_value_est)

* Flag the preferred row for distribution figures:
* if both an All row and a targeted subgroup row exist for the same estimate,
* keep the All row in the main relcost figures; otherwise keep the subgroup row.
egen sample_group_main = group(PaperID Programname PPPtype Typeofsubjectcombinedspecif EffectsizeinSD SEstd)
bysort sample_group_main: egen has_all_main = max(Sampletype == "All")
gen keep_main_distribution = 1
replace keep_main_distribution = 0 if has_all_main == 1 & Sampletype != "All"
drop sample_group_main has_all_main


* Additional cost-normalized outcome measures used in some tables and figures.
gen effectsize_dollar = 1000*EffectsizeinSD/ppp_cost_comp
gen se_dollar = 1000*SEstd/ppp_cost_comp

* Outcome measures scaled by GDP per capita.
gen ppp_cost_gdp = PPPcostUSD*100/gdp_pc

gen effectsize_gdp = EffectsizeinSD/ppp_cost_gdp
gen se_gdp = 100*SEstd/gdp_pc

*-------------------------------------------------------------------------------
* 8. Label variables and save final dataset
*-------------------------------------------------------------------------------
label var journaltype "Publication status"
label var Sampletype "Sample population"
label var Programname "Education PPP"
label var Region "Region"
label var Country1 "Country"
label var countrygroup "Country Group"
label var Yearlevel "Year level"
label var Econometricmodel "Econometric model"
label var Effectlabel "Effect label"
label var IncomeClassification "Income group"
label var PPPtype "PPP type"
label var cost_savings_comp "Cost savings from public provision (2017, US$ PPP)"
label var EffectsizeinSD "Effect size (Std Dev)"
label var relcost "Relative cost effectiveness"
label var relcost_se "SE of relative cost effectiveness"
label var sig_5 "Estimate significant at 5 percent"
label var keep_main_distribution "Keep row in main relcost distribution figures"
label var effectsize_dollar "Effect size per $1,000 (2017, US$ PPP)"

* Put the rows in the order of the dataset used for the paper. Stata breaks
* ties in a sort at random, so the row order of a rebuild can differ, and later
* steps refer to some rows by their position (Data/main_overrides.csv and
* helpers/value_fixes.do). Data/row_order.dta holds the position of each row,
* keyed by variables that identify the row.
merge 1:1 PaperID Programname Sampletype Typeofsubjectcombinedspecif Programage Yearlevel EffectsizeinSD SEstd Definition Effectlabel using "${data}/row_order.dta", nogen assert(match)
sort paper_row
drop paper_row

* Save the analysis dataset.
save "${temp}/Test Scores.dta", replace
