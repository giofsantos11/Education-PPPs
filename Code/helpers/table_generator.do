/*******************************************************************************
* helpers/table_generator.do: pooled estimates by group, written to Excel
*
* Writes the workbooks Temp/Pooled_Estimates_TestScores_ALL_BW.xlsx (effect
* sizes) and Temp/Pooled_Estimates_TestScores_RELCOST_BW.xlsx (RCE). Each sheet
* pools the estimates by one grouping (country group, country, program,
* design components, methodology and publication status, sample type), for
* all subjects together (Subject "Other") and for each subject. Each cell is
* pooled with bw_pool (helpers/pool.do). The p-values test theta = ${bw_null}:
* 0 for effect sizes and 1 for the RCE. Columns: Group, Subgroup, Subject,
* Theta, SE, pvalue, N (estimates) and Distinct PaperID (papers).
*******************************************************************************/

capture program drop tg_write_standard_sheet
program define tg_write_standard_sheet
    syntax , SHEETNAME(string) GROUPS(string) [KEEPALLSAMPLE]

    preserve

    * For the main pooled tables, keep the overall rows used in the paper-wide
    * summaries. The targeting sheet is the exception and keeps all subgroup rows.
    if "`keepallsample'" == "" & "${suffix}" != "Equity" {
        keep if inlist(Sampletype, "All", "Male", "Female")
    }

    putexcel set "${temp}/${filename}_${suffix}_BW.xlsx", replace
    putexcel set "${temp}/${filename}_${suffix}_BW.xlsx", sheet("`sheetname'") modify

    if "${filename}" == "Pooled_Estimates_LaborMarket" {
        putexcel A1="Group" B1="Subgroup" C1="Outcome" D1="Theta" E1="SE" F1="pvalue" G1="N" H1="Distinct PaperID"
    }

    if "${filename}" == "Pooled_Estimates_TestScores" {
        putexcel A1="Group" B1="Subgroup" C1="Subject" D1="Theta" E1="SE" F1="pvalue" G1="N" H1="Distinct PaperID"
    }

    local row = 2

    capture confirm variable Typeofsubjectcombinedspecif
    if _rc {
        gen Typeofsubjectcombinedspecif = Outcometype
    }
    levelsof Typeofsubjectcombinedspecif, local(subjects)

    foreach group of local groups {
        local group_label : variable label `group'
        if "`group_label'" == "" local group_label "`group'"

        levelsof `group', local(subgroups)

        foreach subgroup of local subgroups {
            * Pooled result over all subjects/outcomes within this subgroup.
            capture bw_pool eff_size std_error if `group'=="`subgroup'", null(${bw_null})
            if !_rc {
                local theta = r(theta)
                local se    = r(se_disp)
                local N     = r(N)
                                local pval  = r(p_disp)

                quietly levelsof PaperID if `group'=="`subgroup'" ///
                    & !missing(PaperID), local(papers)
                local npapers : word count `papers'

                putexcel A`row'="`group_label'" B`row'="`subgroup'" C`row'="Other" ///
                        D`row'=`theta' E`row'=`se' F`row'=`pval' G`row'=`N' H`row'=`npapers'

                local row = `row' + 1
            }

            * Subject-specific rows exclude Other because the pooled row above
            * already represents the all-subject estimate.
            foreach subject of local subjects {
                capture bw_pool eff_size std_error if `group'=="`subgroup'" ///
                    & Typeofsubjectcombinedspecif=="`subject'" ///
                    & Typeofsubjectcombinedspecif!="Other", null(${bw_null})
                if _rc continue

                local theta = r(theta)
                local se    = r(se_disp)
                local N     = r(N)
                                local pval  = r(p_disp)

                quietly levelsof PaperID if `group'=="`subgroup'" ///
                    & Typeofsubjectcombinedspecif=="`subject'" ///
                    & !missing(PaperID), local(papers)
                local npapers : word count `papers'

                putexcel A`row'="`group_label'" B`row'="`subgroup'" C`row'="`subject'" ///
                        D`row'=`theta' E`row'=`se' F`row'=`pval' G`row'=`N' H`row'=`npapers'

                local row = `row' + 1
            }
        }
    }

    restore
end

capture program drop tg_write_program_sheet
program define tg_write_program_sheet
    syntax , SHEETNAME(string)

    preserve

    if "${suffix}" != "Equity" {
        keep if inlist(Sampletype, "All", "Male", "Female")
    }

    putexcel set "${temp}/${filename}_${suffix}_BW.xlsx", replace
    putexcel set "${temp}/${filename}_${suffix}_BW.xlsx", sheet("`sheetname'") modify
    putexcel A1="Group" B1="Subgroup" C1="Subject" D1="Theta" E1="SE" F1="pvalue" G1="N" H1="Distinct PaperID"

    local row = 2

    capture confirm variable Typeofsubjectcombinedspecif
    if _rc {
        gen Typeofsubjectcombinedspecif = Outcometype
    }
    levelsof Typeofsubjectcombinedspecif, local(subjects)
    levelsof Country1, local(countries)

    foreach c of local countries {
        levelsof Programname if Country1=="`c'", local(programs)

        foreach p of local programs {
            * Pooled result over all subjects for this country-program pair.
            capture bw_pool eff_size std_error if Country1=="`c'" & Programname=="`p'", null(${bw_null})
            if !_rc {
                local theta = r(theta)
                local se    = r(se_disp)
                local N     = r(N)
                                local pval  = r(p_disp)

                quietly levelsof PaperID if Country1=="`c'" & Programname=="`p'" ///
                    & !missing(PaperID), local(papers)
                local npapers : word count `papers'

                putexcel A`row'="`c'" B`row'="`p'" C`row'="Other" ///
                        D`row'=`theta' E`row'=`se' F`row'=`pval' G`row'=`N' H`row'=`npapers'
                local row = `row' + 1
            }

            foreach subject of local subjects {
                capture bw_pool eff_size std_error if Country1=="`c'" & Programname=="`p'" ///
                    & Typeofsubjectcombinedspecif=="`subject'" ///
                    & Typeofsubjectcombinedspecif!="Other", null(${bw_null})
                if _rc continue

                local theta = r(theta)
                local se    = r(se_disp)
                local N     = r(N)
                                local pval  = r(p_disp)

                quietly levelsof PaperID if Country1=="`c'" & Programname=="`p'" ///
                    & Typeofsubjectcombinedspecif=="`subject'" ///
                    & !missing(PaperID), local(papers)
                local npapers : word count `papers'

                putexcel A`row'="`c'" B`row'="`p'" C`row'="`subject'" ///
                        D`row'=`theta' E`row'=`se' F`row'=`pval' G`row'=`N' H`row'=`npapers'
                local row = `row' + 1
            }
        }
    }

    restore
end

*-------------------------------------------------------------------------------
* Country context
*-------------------------------------------------------------------------------
tg_write_standard_sheet, sheetname("Country Context") groups("countrygroup")

*-------------------------------------------------------------------------------
* Country
*-------------------------------------------------------------------------------
tg_write_standard_sheet, sheetname("Country") groups("Country1")

*-------------------------------------------------------------------------------
* Program name (grouped by country)
*-------------------------------------------------------------------------------
tg_write_program_sheet, sheetname("Program Name")

*-------------------------------------------------------------------------------
* Design components
*-------------------------------------------------------------------------------
capture confirm variable PPPtype
if _rc {
    local design_groups "Yearlevel Programage"
}
else {
    local design_groups "PPPtype Yearlevel Programage"
}
tg_write_standard_sheet, sheetname("Design Components") groups("`design_groups'")

*-------------------------------------------------------------------------------
* Methodology and publication status
*-------------------------------------------------------------------------------
tg_write_standard_sheet, sheetname("Methodology") groups("Methodology journaltype")

*-------------------------------------------------------------------------------
* Targeting / sample type
*-------------------------------------------------------------------------------
if "${suffix}" != "Equity" {
    tg_write_standard_sheet, sheetname("Sample Type") groups("Sampletype") keepallsample
}
