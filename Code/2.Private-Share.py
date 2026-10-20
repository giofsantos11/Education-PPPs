"""2.Private-Share.py: the share of private provision in primary education.

Builds the country values for Appendix D and the share of each estimate for
Table 6, from the share of primary enrollment in private institutions
(UNESCO Institute for Statistics, as published by Our World in Data,
variable 1271770, downloaded on 2026-10-09; Data/owid_private_primary_share.csv
and its metadata file).

Main rule (2019): one value per country, the share in 2019, the last year
before COVID-19. If 2019 is missing, the nearest available year is used (an
earlier year wins a tie). Groups: below 10 percent, 10 to 30 percent, above
30 percent. The file also records the latest available year (Appendix D) and
the share during each study's evaluation years (Data/program_eval_years.csv).

Output (Temp/):
    private_share_by_estimate.csv   one row per PaperID x Programname
    private_share_by_country.csv    one row per country (17)
"""
import os

import numpy as np
import pandas as pd

from Paths import DATA_DIR, TEMP_DIR

DATA = TEMP_DIR / "Test Scores.dta"
OWID = DATA_DIR / "owid_private_primary_share.csv"
UNITS = DATA_DIR / "program_units.csv"
EVAL_YEARS = DATA_DIR / "program_eval_years.csv"

REF_YEAR = 2019
CUTS = (10.0, 30.0)
GROUP_LABELS = {1: "Below 10%", 2: "10% to 30%", 3: "Above 30%"}

# Known breaks in the UIS series for countries in the database. These two
# countries have no RCE estimates, so the breaks do not affect the analysis.
BREAKS = {
    "NLD": "About 69 percent up to 1996 (the last high value) and below 1 percent from 2011, with no data for "
           "1997-2010; most likely a change in how government-funded private (mainly denominational) schools "
           "are classified, not a change in enrollment.",
    "GBR": "About 5 percent up to 2011, then a rise to 38 percent in 2023, in step with the conversion of state "
           "schools into academies, which the series appears to count as private institutions.",
}


def group(share):
    if pd.isna(share):
        return np.nan
    return 1 if share < CUTS[0] else (2 if share <= CUTS[1] else 3)


def load_owid():
    d = pd.read_csv(OWID)
    d.columns = ["entity", "code", "year", "share"]
    return d.dropna(subset=["share"])


def nearest(series, year):
    """Value and year of the observation nearest to `year` (earlier year wins a tie)."""
    years = np.array(sorted(series.index))
    dist = np.abs(years - year)
    best = years[dist == dist.min()].min()
    return float(series[best]), int(best)


def interp(series, year):
    """Linear interpolation inside the observed range, nearest value outside it."""
    years = np.array(sorted(series.index), dtype=float)
    vals = np.array([series[int(y)] for y in years])
    return float(np.interp(year, years, vals))


def main():
    owid = load_owid()
    series = {c: g.set_index("year")["share"] for c, g in owid.groupby("code")}

    d = pd.read_stata(DATA, convert_categoricals=False)
    countries = (d.groupby("countrycode")["Country1"].first().rename("country").reset_index())
    rce = d[d["relcost"].notna() & d["Sampletype"].isin(["All", "Male", "Female"])].copy()

    units = pd.read_csv(UNITS, dtype=str)
    units["PaperID"] = units["PaperID"].astype(rce["PaperID"].dtype)
    ext = pd.read_csv(EVAL_YEARS, dtype={"program_paper_id": str})

    keys = (rce.groupby(["PaperID", "Programname", "countrycode"]).size().rename("n_est").reset_index()
            .merge(units[["PaperID", "Programname", "program_paper_id"]], on=["PaperID", "Programname"],
                   how="left", validate="1:1")
            .merge(ext, on="program_paper_id", how="left", validate="m:1"))
    assert keys["program_paper_id"].notna().all(), "estimate key without a program_paper_id"
    assert keys[["eval_year_start", "eval_year_end"]].notna().all().all(), "missing evaluation years"

    # Country values
    rows = []
    for _, c in countries.iterrows():
        s = series.get(c.countrycode)
        assert s is not None and len(s), f"no OWID data for {c.countrycode}"
        v19, y19 = nearest(s, REF_YEAR)
        ylast = int(max(s.index))
        rows.append(dict(countrycode=c.countrycode, country=c.country, share_2019=v19, year_2019=y19,
                         share_latest=float(s[ylast]), year_latest=ylast,
                         first_year=int(min(s.index)), n_years=len(s),
                         n_rce_estimates=int((rce.countrycode == c.countrycode).sum()),
                         n_rce_papers=int(rce.loc[rce.countrycode == c.countrycode, "PaperID"].nunique()),
                         series_note=BREAKS.get(c.countrycode, "")))
    cty = pd.DataFrame(rows)
    cty["group_2019"] = cty.share_2019.map(group)
    cty["group_latest"] = cty.share_latest.map(group)

    # Estimate keys
    out = keys.merge(cty[["countrycode", "share_2019", "year_2019", "share_latest", "year_latest"]],
                     on="countrycode", how="left", validate="m:1")
    ev, gap = [], []
    for _, k in out.iterrows():
        s = series[k.countrycode]
        years = range(int(k.eval_year_start), int(k.eval_year_end) + 1)
        ev.append(float(np.mean([interp(s, y) for y in years])))
        obs = np.array(sorted(s.index))
        gap.append(int(max(np.abs(obs - y).min() for y in years)))
    out["share_eval"] = ev
    out["eval_gap_years"] = gap
    for r in ["2019", "latest", "eval"]:
        out[f"group_{r}"] = out[f"share_{r}"].map(group)
    out = out.sort_values(["countrycode", "PaperID", "Programname"])

    # Annex: the share during the evaluations, by country (estimate-weighted range)
    ev_cty = out.groupby("countrycode").agg(eval_share_min=("share_eval", "min"),
                                            eval_share_max=("share_eval", "max"),
                                            eval_year_min=("eval_year_start", "min"),
                                            eval_year_max=("eval_year_end", "max")).reset_index()
    cty = cty.merge(ev_cty, on="countrycode", how="left").sort_values("country")

    out.to_csv(TEMP_DIR / "private_share_by_estimate.csv", index=False, float_format="%.4f")
    cty.to_csv(TEMP_DIR / "private_share_by_country.csv", index=False, float_format="%.4f")

    print(f"{len(out)} estimate keys ({int(out.n_est.sum())} estimates), {len(cty)} countries")
    for r in ["2019", "latest", "eval"]:
        tab = out.groupby(f"group_{r}").agg(n_est=("n_est", "sum"), papers=("PaperID", "nunique"),
                                             countries=("countrycode", lambda x: ", ".join(sorted(set(x)))))
        print(f"\nRule {r}:")
        print(tab.to_string())
    print()
    print(cty[["country", "countrycode", "share_2019", "year_2019", "share_latest", "year_latest",
               "group_2019", "group_latest", "n_rce_estimates", "eval_share_min", "eval_share_max"]]
          .round(1).to_string(index=False))


if __name__ == "__main__":
    main()
