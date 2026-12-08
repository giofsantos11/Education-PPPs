/*******************************************************************************
* helpers/pool.do: the pooled estimate with the baseline weight
*
* Program bw_pool pools the estimates in memory (or in an if-condition) with
* the baseline weight of the paper: the random-effects weight 1/(SE^2 + tau^2),
* divided by the number of estimates that the paper-program pair contributes
* to the cell. tau^2 is the REML estimate for the cell (up to 500 iterations;
* if REML fails, the program uses DerSimonian-Laird and prints a note).
*
* The pooled estimate is the weighted mean. Its SE is clustered by PaperID
* (regress with analytic weights). The p-value tests theta = null with a t
* distribution with (papers - 1) degrees of freedom. The default null is 0
* (effect sizes); the RCE uses null(1), parity with public provision. A cell
* with one paper has no clustered SE. For display, such a cell reports the SE
* that treats its estimates as independent (r(se_disp)) with a normal p-value
* (r(p_disp)).
*
* Syntax:  bw_pool yvar sevar [if] [, null(#)]
* Returns: r(theta) r(se) r(p) r(df) r(N) r(npapers) r(tau2) r(se_model)
*          r(se_disp) r(p_disp) r(null)
*******************************************************************************/

capture program drop bw_pool
program define bw_pool, rclass sortpreserve
    syntax varlist(min=2 max=2 numeric) [if] [, NULL(real 0)]
    gettoken y s : varlist
    marksample touse
    quietly count if `touse'
    local N = r(N)
    if `N' == 0 error 2000

    * tau^2 for the cell
    local tau2 = 0
    if `N' >= 2 {
        capture quietly meta set `y' `s' if `touse', studylabel(PaperID) random(reml)
        capture quietly meta summarize if `touse', iterate(500)
        if _rc {
            di as txt "bw_pool note: REML did not converge (rc " _rc "); tau2 uses DerSimonian-Laird"
            capture quietly meta set `y' `s' if `touse', studylabel(PaperID) random(dlaird)
            capture quietly meta summarize if `touse'
        }
        if _rc di as err "bw_pool note: REML and DerSimonian-Laird both failed; tau2 = 0"
        else local tau2 = r(tau2)
    }

    * Baseline weight: random-effects weight / estimates per paper in the cell
    tempvar k w
    quietly bysort `touse' PaperID Programname: gen double `k' = _N if `touse'
    quietly gen double `w' = 1 / ((`s')^2 + `tau2') / `k' if `touse'

    quietly levelsof PaperID if `touse', local(__papers)
    local npapers : word count `__papers'

    quietly summarize `y' [aweight=`w'] if `touse', meanonly
    local theta = r(mean)

    * Model-based SE (estimates treated as independent)
    tempvar wn
    quietly summarize `w' if `touse', meanonly
    local sumw = r(sum)
    quietly gen double `wn' = (`w' / `sumw')^2 * ((`s')^2 + `tau2') if `touse'
    quietly summarize `wn' if `touse', meanonly
    local se_model = sqrt(r(sum))

    local se = .
    local p  = .
    local df = .
    if `npapers' >= 2 {
        quietly regress `y' [aweight=`w'] if `touse', vce(cluster PaperID)
        local se = _se[_cons]
        local df = e(df_r)
        local p  = 2 * ttail(`df', abs((_b[_cons] - `null') / `se'))
    }

    local se_disp = `se'
    local p_disp  = `p'
    if `npapers' == 1 & `se_model' > 0 & !missing(`se_model') {
        local se_disp = `se_model'
        local p_disp  = 2 * normal(-abs((`theta' - `null') / `se_model'))
    }

    return scalar se_disp  = `se_disp'
    return scalar p_disp   = `p_disp'
    return scalar theta    = `theta'
    return scalar se       = `se'
    return scalar p        = `p'
    return scalar df       = `df'
    return scalar N        = `N'
    return scalar npapers  = `npapers'
    return scalar tau2     = `tau2'
    return scalar se_model = `se_model'
    return scalar null     = `null'
end

/*******************************************************************************
* Program bw_cpool pools one cell of a table with bw_pool. An empty cell is not
* an error: for error 2000 (no observations) or 2001 (insufficient
* observations), the program returns r(empty) = 1 and no estimate. Any other
* error stops the run with the message of bw_pool, so that a fault inside
* bw_pool always shows in the log.
*
* Syntax:  bw_cpool yvar sevar [if] [, null(#)]
* Returns: the results of bw_pool and r(empty) (0 or 1)
*******************************************************************************/

capture program drop bw_cpool
program define bw_cpool, rclass
    capture bw_pool `0'
    if inlist(_rc, 2000, 2001) {
        return scalar empty = 1
        exit
    }
    if _rc {
        * Run the cell again without capture. Stata then prints the error
        * message and the do-file stops.
        bw_pool `0'
    }
    return add
    return scalar empty = 0
end
