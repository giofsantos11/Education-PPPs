/*******************************************************************************
* helpers/value_fixes.do: database values that do not match the papers
*
* helpers/costs.do runs this file. Each fix changes a value or a label, not the
* number of estimates. The rows are identified by their position in the
* analysis dataset (__row, from 0).
* 1. Boston UP Academy (paper 51, rows 200 and 201). The database holds the
*    estimates of other Boston turnaround schools. The UP Academy estimates
*    are ELA 0.118 (0.051) and math 0.270 (0.056) (Table 8, Panel A, column 5).
* 2. Ohio online charter schools (paper 52, rows 206 to 209). The database holds
*    the brick-and-mortar arm. The e-school estimates are middle grades reading
*    -0.186 (0.013) and math -0.368 (0.008), high school reading -0.128 (0.019)
*    and math -0.230 (0.015) (Table 6).
* 3. Paper 12 (West, Peterson and Campbell 2001) evaluates the Dayton PACE
*    scholarship, but the database labels it "Milwaukee Parental Choice
*    Program". The fix gives it its own label. Its cost stays as recorded.
*******************************************************************************/

confirm variable __row
* The replace commands below find rows by position. The asserts stop the run
* if a position is missing or holds another row.
assert _N >= 210
assert PaperID == 51 & Programname == "Boston UP Academy" & ///
    trim(Typeofsubjectcombinedspecif) == "Language" & Yearlevel == "Primary" if __row == 200
assert PaperID == 51 & Programname == "Boston UP Academy" & ///
    trim(Typeofsubjectcombinedspecif) == "Math" & Yearlevel == "Primary" if __row == 201
assert PaperID == 52 & Programname == "Ohio online charter schools" & ///
    trim(Typeofsubjectcombinedspecif) == "Language" & Yearlevel == "Secondary" if __row == 206
assert PaperID == 52 & Programname == "Ohio online charter schools" & ///
    trim(Typeofsubjectcombinedspecif) == "Language" & Yearlevel == "Primary" if __row == 207
assert PaperID == 52 & Programname == "Ohio online charter schools" & ///
    trim(Typeofsubjectcombinedspecif) == "Math" & Yearlevel == "Secondary" if __row == 208
assert PaperID == 52 & Programname == "Ohio online charter schools" & ///
    trim(Typeofsubjectcombinedspecif) == "Math" & Yearlevel == "Primary" if __row == 209
replace Programname = "Dayton PACE" if PaperID == 12 & Programname == "Milwaukee Parental Choice Program"
replace EffectsizeinSD = 0.118 if __row == 200 & PaperID == 51
replace SEstd          = 0.051 if __row == 200 & PaperID == 51
replace EffectsizeinSD = 0.270 if __row == 201 & PaperID == 51
replace SEstd          = 0.056 if __row == 201 & PaperID == 51
replace relcost    = ((0.25 + EffectsizeinSD) / ppp_cost_comp) / (0.25 / public_cost_comp) if inlist(__row, 200, 201) & PaperID == 51
replace relcost_se = (SEstd / ppp_cost_comp) / (0.25 / public_cost_comp) if inlist(__row, 200, 201) & PaperID == 51

* 2. Ohio e-schools (paper 52)
replace EffectsizeinSD = -0.128 if __row == 206 & PaperID == 52
replace SEstd          =  0.019 if __row == 206 & PaperID == 52
replace EffectsizeinSD = -0.186 if __row == 207 & PaperID == 52
replace SEstd          =  0.013 if __row == 207 & PaperID == 52
replace EffectsizeinSD = -0.230 if __row == 208 & PaperID == 52
replace SEstd          =  0.015 if __row == 208 & PaperID == 52
replace EffectsizeinSD = -0.368 if __row == 209 & PaperID == 52
replace SEstd          =  0.008 if __row == 209 & PaperID == 52
replace relcost    = ((0.25 + EffectsizeinSD) / ppp_cost_comp) / (0.25 / public_cost_comp) if inrange(__row, 206, 209) & PaperID == 52
replace relcost_se = (SEstd / ppp_cost_comp) / (0.25 / public_cost_comp) if inrange(__row, 206, 209) & PaperID == 52
