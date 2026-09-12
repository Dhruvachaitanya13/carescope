# Tableau Public build spec

Data source: `dashboards/carescope_bi.xlsx`. Connect once, then each sheet
below uses one tab. Never re-derive a rate inside Tableau; every rate is
already computed in the extract so the dashboard cannot disagree with
`docs/metrics.md`.

## Sheet 1 — Readmission rises with chronic condition burden

Tab: `readmission_by_condition`. The lead visual.

- Columns: `chronic_condition_count` (Dimension, continuous)
- Rows: `readmission_rate_pct` (Measure, AVG)
- Marks: Bar. Color by `readmission_rate_pct`, sequential single-hue.
- Label: `readmission_rate_pct`, one decimal.
- Tooltip: add `index_admissions` and `avg_payment`.
- Title: "30-day readmission rate rises 13x across chronic condition burden"
- Axis titles: "Chronic conditions (of 11 tracked)" / "30-day readmission rate (%)"

## Sheet 2 — Gradient robustness

Tab: `gradient_robustness`. Proves the gradient survives in the degraded window.

- Columns: `condition_burden_band`
- Rows: `readmission_rate_pct`
- Color: `followup_observability`
- Marks: Bar, side-by-side.
- Title: "Gradient reproduces in the degraded window at a lower level"
- Caption: "Level is cohort-specific. Shape and ordering are not."

## Sheet 3 — Cost concentration

Tab: `cost_concentration`.

- Columns: `spend_decile` (continuous)
- Rows: `pct_of_spend` (bar) and `cumulative_pct_of_spend` (line) as a
  dual axis. Right-click the second axis, Synchronize Axis.
- Title: "Top decile of inpatient beneficiaries drives 36% of spend"
- Caption: "Denominator is beneficiaries with at least one inpatient stay
  (n = 37,780), not all 116,352 beneficiaries."

## Sheet 4 — Length of stay

Tab: `readmission_by_los`.

- Columns: `length_of_stay_band`, sorted manually by `sort_order`
- Rows: `readmission_rate_pct` (bar), `avg_payment` (line), dual axis,
  axes NOT synchronized.
- Title: "Longer stays cost 3x more and return more often"

## Sheet 5 — DRG scatter

Tab: `readmission_by_drg`.

- Columns: `avg_payment`
- Rows: `readmission_rate_pct`
- Detail: `drg_code`. Size: `index_admissions`.
- Add a reference line at the average of `readmission_rate_pct`.
- Title: "Readmission rate by DRG, volume-gated at 100+ admissions"

## Sheet 6 — KPI text tiles

Tab: `kpi_summary`. Four text marks: `readmission_rate_pct`,
`index_admissions`, `avg_payment`, `avg_length_of_stay`.

## Dashboard assembly

Size: 1200 x 1600, Fixed.

Layout top to bottom: KPI tiles, Sheet 1 full width, Sheets 2 and 3 side by
side, Sheets 4 and 5 side by side.

**Required text object at the bottom of the canvas.** This must be on the
dashboard itself, not only in the README, so a screenshot cannot be taken
out of context:

> All readmission figures use the 2008 index-admission cohort (n = 26,096).
> Temporal comparison is invalid on this data at every grain: the apparent
> year-over-year decline is an artifact of DE-SynPUF's longitudinal
> degradation, not a clinical trend. Crude and unadjusted, not comparable to
> published CMS HRRP figures. Source: CMS DE-SynPUF Sample 1, synthetic.

## Publish

Server > Tableau Public > Save to Tableau Public As. Tableau Public has no
local save; the workbook and its data become public, which is fine here
because the data is synthetic.

After publishing, open the viz settings and turn on "Show workbook in
profile". Copy the public URL into `README.md` and `docs/metrics.md`.
