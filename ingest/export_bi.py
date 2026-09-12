"""Export BI-ready extracts from the marts layer to dashboards/data/.

One CSV per visual, pre-aggregated, plus a slim stay-level extract for
ad-hoc slicing. Every extract is derived from fct_inpatient_stays, so the
dashboard and the metrics log cannot disagree.
"""

import os

import duckdb

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB = os.path.join(ROOT, "carescope.duckdb")
OUT = os.path.join(ROOT, "dashboards", "data")
os.makedirs(OUT, exist_ok=True)

F = "main_marts.fct_inpatient_stays"
RATE = "round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2)"

EXPORTS = {
    # Headline KPIs, one row.
    "kpi_summary": f"""
        select
            count(*)                                        as index_admissions,
            count(*) filter (where is_readmitted_30d)       as readmissions,
            {RATE}                                          as readmission_rate_pct,
            round(avg(claim_payment_amount), 2)             as avg_payment,
            round(sum(claim_payment_amount), 2)             as total_payment,
            round(avg(length_of_stay_days), 2)              as avg_length_of_stay,
            '2008 index admissions'                         as cohort
        from {F} where is_primary_cohort
    """,

    # Lead visual: the condition-burden gradient.
    "readmission_by_condition": f"""
        select
            chronic_condition_count,
            count(*)                                        as index_admissions,
            count(*) filter (where is_readmitted_30d)       as readmissions,
            {RATE}                                          as readmission_rate_pct,
            round(avg(claim_payment_amount), 2)             as avg_payment
        from {F}
        where is_primary_cohort and chronic_condition_count is not null
        group by 1 order by 1
    """,

    # Robustness panel: gradient holds in the degraded window too.
    "gradient_robustness": f"""
        select
            followup_observability,
            condition_burden_band,
            count(*)                                        as index_admissions,
            {RATE}                                          as readmission_rate_pct
        from {F}
        where is_index_admission and condition_burden_band is not null
        group by 1, 2 order by 1 desc, 2
    """,

    "readmission_by_age": f"""
        select
            age_band,
            count(*)                                        as index_admissions,
            {RATE}                                          as readmission_rate_pct,
            round(avg(claim_payment_amount), 2)             as avg_payment
        from {F}
        where is_primary_cohort and age_band is not null
        group by 1 order by 1
    """,

    "readmission_by_los": f"""
        select
            length_of_stay_band,
            case length_of_stay_band
                when '0 days' then 0 when '1-3 days' then 1
                when '4-7 days' then 2 when '8-14 days' then 3 else 4
            end                                             as sort_order,
            count(*)                                        as index_admissions,
            {RATE}                                          as readmission_rate_pct,
            round(avg(claim_payment_amount), 2)             as avg_payment
        from {F} where is_primary_cohort
        group by 1, 2 order by 2
    """,

    "readmission_by_drg": f"""
        select
            drg_code,
            count(*)                                        as index_admissions,
            {RATE}                                          as readmission_rate_pct,
            round(avg(claim_payment_amount), 2)             as avg_payment,
            round(sum(claim_payment_amount), 2)             as total_payment
        from {F} where is_primary_cohort
        group by 1 having count(*) >= 100
        order by readmission_rate_pct desc
    """,

    # Cost concentration. All stays, all years: volume-based, so unaffected
    # by the longitudinal artifact.
    "cost_concentration": f"""
        with per_bene as (
            select beneficiary_id, sum(claim_payment_amount) as total_paid
            from {F} group by 1
        ),
        ranked as (
            select *, ntile(10) over (order by total_paid desc) as spend_decile
            from per_bene
        )
        select
            spend_decile,
            count(*)                                        as beneficiaries,
            round(sum(total_paid), 2)                       as total_paid,
            round(100.0 * sum(total_paid) / sum(sum(total_paid)) over (), 2)
                                                            as pct_of_spend,
            round(sum(sum(total_paid)) over (order by spend_decile)
                  * 100.0 / sum(sum(total_paid)) over (), 2) as cumulative_pct_of_spend
        from ranked group by 1 order by 1
    """,

    # Slim stay-level extract for ad-hoc slicing in the BI tool.
    "stays_extract": f"""
        select
            claim_id, beneficiary_id, admission_date, discharge_date,
            admission_year, length_of_stay_days, length_of_stay_band,
            claim_payment_amount, drg_code, primary_diagnosis_code,
            chronic_condition_count, condition_burden_band, age_band, sex,
            state_code, is_index_admission, is_primary_cohort,
            is_readmitted_30d, followup_observability
        from {F}
    """,
}

con = duckdb.connect(DB, read_only=True)
for name, sql in EXPORTS.items():
    path = os.path.join(OUT, f"{name}.csv")
    con.execute(f"COPY ({sql}) TO '{path}' (HEADER, DELIMITER ',')")
    n = con.execute(f"select count(*) from ({sql})").fetchone()[0]
    size = os.path.getsize(path) / 1024
    print(f"{name:<28} {n:>8,} rows  {size:>8.1f} KB")
con.close()
print(f"\nwrote {len(EXPORTS)} extracts to {OUT}")
