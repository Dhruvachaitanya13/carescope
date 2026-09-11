# Measure Specification: 30-Day All-Cause Readmission

Implemented in `dbt/models/marts/fct_inpatient_stays.sql`.

A simplified, unadjusted readmission measure built on synthetic claims. It is
not the CMS Hospital Readmissions Reduction Program (HRRP) measure and its
rates are not comparable to published national figures. Every difference is
enumerated below so any number this project produces can be quoted with its
limits attached.

---

## 1. Definitions

**Stay.** One inpatient hospital episode. All `SEGMENT` rows sharing a
`CLM_ID` are collapsed, taking the earliest admission, the latest discharge,
and the sum of payments. Codes are taken from the lowest-numbered segment via
`arg_min`, making the choice deterministic rather than arbitrary. 68 claims
are affected.

**Transfer.** A subsequent admission 0 or 1 days after discharge. Treated as
a continuation of the same episode, not a new one. 2,391 stays.

**Index admission.** A stay eligible to be assessed. All four must hold:

| Condition | Reason |
|---|---|
| Admitted 2008 or 2009 | 2007 left-censored, 2010 truncated |
| Discharge date present | The 30-day clock cannot otherwise start |
| Not a transfer out | The next stay is the same episode, not an outcome |
| Did not die on or before discharge | A deceased patient cannot be readmitted; including them biases the rate down |

**Primary cohort.** Index admissions from 2008 only. See section 3.

**Readmission event.** Next admission 2 to 30 days after discharge. Days 0
and 1 are excluded as transfers.

**Rate.** Events / index admissions. Crude, unadjusted.

---

## 2. Population funnel

| Step | Count |
|---|---:|
| Inpatient claim lines | 66,773 |
| Stays after segment collapse | 66,705 |
| Excluded as transfers out | 2,391 |
| Excluded, died during stay | 4 |
| Index admissions, 2008-2009 | 50,745 |
| **Primary cohort, 2008** | **26,096** |

---

## 3. Why the primary cohort is 2008 only

Diagnostics run on 2026-09-08 (`sql/day2_readmission_diagnostics.sql`) found
the observed rate decays monotonically by discharge quarter:

| Discharge quarter | Rate |
|---|---:|
| 2008 Q1 | 15.84% |
| 2008 Q2 | 16.94% |
| 2008 Q3 | 13.99% |
| 2008 Q4 | 11.92% |
| 2009 Q1 | 9.17% |
| 2009 Q2 | 7.65% |
| 2009 Q3 | 6.75% |
| 2009 Q4 | 5.20% |

Three observations rule out a real trend:

1. **No step at the year boundary.** The decay is smooth through 2009 Q1. A
   genuine year effect would show a discontinuity.
2. **Capture loss is too small to explain it.** Over the same span, claim
   volume falls only from 100% to 77% of the peak quarter, a factor of 1.29.
   The rate falls by a factor of 3.3.
3. **The 30-day window is not being clipped.** Counts in the 2-30 day and
   31-90 day bands fall together for 2009 discharges. Any subsequent
   admission becomes less observable the later the index stay sits, not just
   those inside the measurement window.

The gap-length distribution is also close to flat per day (roughly 258, 230,
185, 138 and 102 admissions per day across the 2-7, 8-14, 15-30, 31-60 and
61-90 day bands). A genuine post-discharge hazard spikes in the first week
and falls off sharply. This one does not.

The conclusion is that DE-SynPUF's beneficiary-level longitudinal structure
degrades over the file's span. It is a property of the synthesis, not a
clinical signal.

**Consequences, both binding:**

- **Temporal comparison is invalid at every grain.** No year-over-year, no
  quarterly trend. Not "2010 excluded" but "time is not a usable dimension of
  this measure."
- **The headline cohort is 2008.** A 2008 index stay has its entire 30-day
  window inside 2008 to 2009 Q1, where capture runs 75-100% of peak. 2009 is
  retained in the table as a robustness check on subgroup direction only.

The 2009 rows confirm the check: the condition-burden gradient reproduces in
both years with the same shape and ordering at a lower level (2008:
4.46 / 9.58 / 16.34 / 23.63; 2009: 1.63 / 4.48 / 9.34 / 15.36). The level is
contaminated. The gradient is not.

---

## 4. Differences from the CMS HRRP measure

| Dimension | CMS HRRP | This implementation |
|---|---|---|
| Cohort | Six condition-specific cohorts (AMI, HF, pneumonia, COPD, CABG, elective hip/knee) | All-cause, all conditions pooled |
| Planned readmissions | Removed via the CMS Planned Readmission Algorithm | Not removed. Planned procedural returns count as readmissions, biasing upward |
| Risk adjustment | Hierarchical logistic regression with hospital random effects | None. Crude rate only |
| Output statistic | Excess Readmission Ratio (predicted / expected) | Raw percentage |
| Population | Medicare FFS, 65+, continuously enrolled 12 months prior | All beneficiaries in file, including under-65 disabled; no enrollment requirement |
| Transfers | Facility and timing rules across the claim record | Approximated by a 0-1 day discharge-to-admission gap |
| Discharged against medical advice | Excluded | Flag absent from DE-SynPUF; cannot be excluded |
| Attribution | Assigned to the discharging hospital | Not attributed; measured at beneficiary level |
| Reporting period | Rolling three-year window | Single year (2008), for the reasons in section 3 |
| Data | Real Medicare claims | Synthetic. Relationships plausible, not clinically real |

## 5. Known biases and their direction

- **Upward:** planned readmissions are not removed.
- **Downward:** the transfer rule is coarse, so a genuine 1-day readmission
  is misclassified as a transfer and dropped from the numerator.
- **Unknown sign:** without risk adjustment, differences across age,
  condition burden or DRG reflect case mix as much as care quality. All
  subgroup differences in this project are descriptive, never causal.
- **Structural:** the measure covers one year, not the three in the file.

## 6. What would close the gap

1. Implement the CMS Planned Readmission Algorithm using the ICD-9 procedure
   codes already staged (`ICD9_PRCDR_CD_1` through `_6`).
2. Restrict to condition-specific cohorts via DRG groupings.
3. Fit a hierarchical model with provider random effects for risk-standardized
   rates.
4. Apply an enrollment-continuity filter using `BENE_HI_CVRAGE_TOT_MONS`.

Items 1 and 4 are feasible on this data. Items 2 and 3 are feasible but were
scoped out in favour of the modelling and evaluation work.
