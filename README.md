# Privacy-Utility Tradeoffs in Healthcare AI

**A comparative analysis of de-identification techniques on machine learning model performance**

Tai Chou-Kudu | MS in Data Science | CUNY School of Professional Studies | DATA 698 Capstone | Spring 2026, revised December 2026

---

## Overview

This project compares two privacy techniques, k-anonymity and differential privacy, on the MIMIC-III critical care database. I picked this topic because in this age of AI, more patient data is collected and shared to train models, and large data breaches are affecting more and more patients. I wondered how we can use machine learning for patients' good while still protecting their privacy. The main questions are how much model performance is lost when privacy protection is added, and whether that depends on the technique or on the prediction task.

The two tasks are in-hospital mortality and 30-day readmission. K-anonymity changes the data before training, and differential privacy adds noise during training. The goal was not to build the best possible model but to measure the cost of each technique at several privacy settings, as a reference for data scientists and compliance teams.

I used logistic regression so that changes in performance can be attributed mainly to the privacy technique and not to model complexity.

This is the revised version from December 2026. It uses a corrected cohort table, groups the evaluation by patient (some patients have several admissions), and repeats the differential privacy and attack runs across several random seeds.

---

## Key Findings

- **K-anonymity:** for k=5 to 50, AUROC changed by 0.004 or less for both tasks, within the baseline's 95% confidence interval. Suppression removed 0.3% of records at k=5 and 5.4% at k=50.
- **Differential privacy, epsilon=1 to 10:** AUROC was within 0.005 of a non-private model with the same preprocessing (mean of 10 noise seeds).
- **Differential privacy, epsilon=0.1:** mortality AUROC decreased from 0.695 to 0.620, and readmission AUROC decreased from 0.610 to 0.511, which is close to chance. The standard deviation across seeds was 0.041. The larger loss for readmission is consistent with its weaker baseline signal.
- **Membership inference:** the confidence-based attack did not distinguish training records from held-out records for any model, including the non-private baseline (attack AUC 0.499 to 0.501). This result applies to this attack and this model; stronger attacks or more complex models could give different results.

**Table 1. Baseline and k-anonymity** (AUROC, 5-fold stratified cross-validation grouped by patient)

| Condition | Suppressed | Achieved k | Mortality AUROC | Readmission AUROC |
|---|---|---|---|---|
| Baseline | 0% | n/a | 0.694 (95% CI 0.687-0.701) | 0.610 (95% CI 0.595-0.624) |
| k=5 | 0.3% | 5 | 0.693 | 0.610 |
| k=10 | 0.7% | 10 | 0.693 | 0.610 |
| k=25 | 1.9% | 25 | 0.690 | 0.608 |
| k=50 | 5.4% | 50 | 0.690 | 0.610 |

Achieved k is counted in distinct patients. Confidence intervals come from a patient-level bootstrap.

**Table 2. Differential privacy** (mean AUROC over 10 noise seeds, SD in parentheses)

| Condition | Mortality AUROC | Readmission AUROC |
|---|---|---|
| Non-private reference (scaled, unweighted) | 0.695 | 0.610 |
| DP, epsilon=0.1 | 0.620 (0.041) | 0.511 (0.041) |
| DP, epsilon=1 | 0.694 (0.002) | 0.605 (0.004) |
| DP, epsilon=5 | 0.695 (<0.001) | 0.610 (0.001) |
| DP, epsilon=10 | 0.695 (<0.001) | 0.610 (<0.001) |

**Table 3. Membership inference attack** (mean over 5 patient-level splits)

| Model | Mortality attack AUC | Readmission attack AUC | TPR at 1% FPR (both tasks) |
|---|---|---|---|
| Baseline | 0.501 | 0.501 | 0.010 to 0.011 |
| Non-private reference | 0.500 | 0.499 | 0.010 to 0.011 |
| DP, epsilon=0.1 to 10 | 0.500 | 0.499 to 0.501 | 0.008 to 0.011 |

Random guessing gives an attack AUC of 0.5 and a TPR equal to the FPR.

---

## Decision Framework

The table below summarizes the results for this cohort. It is not a general rule.

| Organizational Priority | Recommended Technique | AUROC Impact (this cohort) | Key Tradeoff |
|---|---|---|---|
| Sharing a de-identified dataset | K-anonymity (k=5 to 25) | 0.004 or less | Suppresses 0.3% to 1.9% of records; protects against linkage on the chosen quasi-identifiers only; no formal guarantee |
| Sharing a dataset with stronger linkage protection | K-anonymity (k=50) | 0.004 or less | Suppresses 5.4% of records, concentrated in rare quasi-identifier combinations |
| Releasing a model with a formal privacy guarantee | Differential privacy (epsilon=1 to 10) | 0.005 or less | Guarantee is per admission; requires bounded, scaled inputs; no class weighting in diffprivlib |
| Maximum privacy, utility secondary | Differential privacy (epsilon=0.1) | About 0.08 (mortality) to 0.10 (readmission) | Readmission falls close to chance; results vary across runs |

AUROC impact is measured against the baseline (k-anonymity) or the non-private reference (differential privacy) and is the larger of the two tasks.

---

## Data

- **MIMIC-III** (Medical Information Mart for Intensive Care III), queried through Google BigQuery
- 48,105 adult admissions (ages 18-89) from 36,558 patients; 6,869 patients have two or more admissions
- Organ donor accounts are excluded. MIMIC-III creates these as separate admissions after an in-hospital death ([MIMIC-III documentation](https://mimic.mit.edu/docs/iii/tables/admissions/))
- The cohort table is built by `05_final_dataset_v2.sql`
- Access requires CITI training and a PhysioNet Data Use Agreement: [https://physionet.org/content/mimiciii/](https://physionet.org/content/mimiciii/)
- Features (7): age at admission, gender, ethnicity (grouped), admission type, creatinine, BUN, bicarbonate

---

## Methods

**Prediction tasks**
- In-hospital mortality (HOSPITAL_EXPIRE_FLAG), on all 48,105 admissions: 10.79% positive
- 30-day readmission, on the 42,913 admissions (32,670 patients) where the patient survived the index stay: 6.92% positive

**Model and evaluation**
- Logistic regression (scikit-learn; Pedregosa et al., 2011) with class_weight='balanced'; median imputation fit inside each training fold
- 5-fold stratified cross-validation grouped by patient (`StratifiedGroupKFold`), so no patient is in both a training fold and a test fold (Saeb et al., 2017); AUROC comes from the pooled out-of-fold predictions
- 95% confidence interval for the baseline AUROC from 1,000 bootstrap resamples of patients (Field & Welsh, 2007)

**k-anonymity**
- Quasi-identifiers: age, gender, grouped ethnicity, admission type
- Age in 10-year bands; ethnicity grouped from 41 values into 6 categories (the baseline uses the same grouping)
- k is counted in distinct patients, because some patients have several admissions (Nergiz et al., 2009). Admissions in equivalence classes with fewer than k patients are suppressed
- I report the achieved k in patients, plus the record-level k from pycanon (Sáinz-Pardo Díaz & López García, 2022)
- k values: 5, 10, 25, 50

**Differential privacy**
- diffprivlib's (Holohan et al., 2019) `LogisticRegression`, which uses objective perturbation (Chaudhuri et al., 2011): it adds Laplace-distributed noise to the training objective and leaves the input data unchanged
- Features standardized and clipped to [-3, 3] inside each fold; `data_norm` fixed in advance at 3 × √(number of features)
- Compared with a non-private model that uses the same preprocessing and no class weighting
- epsilon values: 0.1, 1, 5, 10, each with 10 noise seeds
- Each fitted model is epsilon-DP with respect to its own training fold. The cross-validation as a whole is an evaluation, not one private release
- The guarantee is per admission. By group privacy (Dwork & Roth, 2014), a patient with m admissions is protected at m × epsilon. 99% of patients have five or fewer admissions; the maximum is 42

**Membership inference attack**
- Confidence-based threshold attack (Yeom et al., 2018)
- Patients split 50/50 into members and non-members; the attacker scores each record by the model's predicted probability of its true label
- Reported as attack AUC and as true-positive rate at 1% false-positive rate (Carlini et al., 2022), over 5 random splits

---

## Repository Structure

```
healthcare_privacy_ml.ipynb          # All experiments: baseline, k-anonymity, differential privacy, membership inference
Healthcare_Privacy_ML_Report.pdf     # Written report (revised December 2026)
05_final_dataset_v2.sql              # BigQuery SQL that builds the cohort table
dbt/                                 # dbt project on BigQuery: staging and mart models, schema tests, documentation
README.md                            # This file
```

---

## How to Run

1. Get MIMIC-III access through PhysioNet (CITI training and a Data Use Agreement)
2. Build the cohort table in BigQuery by running `05_final_dataset_v2.sql` (change the project ID in the first line)
3. Open the notebook in Google Colab or Colab Enterprise
4. Run Section 0 to install the pinned dependencies, then restart the runtime
5. Set `PROJECT_ID` in Section 1 to your own project, then run the rest of the cells in order

**Dependencies (versions used):** google-cloud-bigquery, pandas 2.3.3, numpy 2.0.2, scikit-learn 1.5.2, SciPy 1.14.1, diffprivlib 0.6.6, pycanon 1.2.0. diffprivlib 0.6.6 needs scikit-learn below 1.6 and SciPy below 1.15.

---

## Limitations

- I only tested logistic regression. More complex models are more likely to memorize records and could respond differently to both techniques
- k-anonymity used only age band, gender, ethnicity group, and admission type as quasi-identifiers. Lab values were not included. Someone who knew a patient's lab results could still find a unique record.
- The attack is a simple confidence threshold, weaker than shadow-model attacks (Shokri et al., 2017) or the likelihood ratio attack (Carlini et al., 2022)
- The DP scaler uses each training fold's mean and standard deviation; a fully private pipeline would use domain-based bounds or a private scaler
- DP is per admission, so patients with several admissions get a weaker per-person guarantee
- MIMIC-III only has admissions with an ICU stay at one hospital, so readmissions without an ICU stay, or to other hospitals, are missed
- Admission-level features only, from a single institution
- Readmission includes planned admissions, which standard readmission measures usually exclude
- Ethnicity group and admission type were label-encoded (one number per category) instead of one-hot encoded, so the model treats them as if they had an order. Every model uses the same encoding, so the privacy comparisons still hold, but the baseline scores could change with one-hot encoding
- Age bands are 10-year bins, so ages 18 and 19 form a small two-year band. Young adults may be suppressed more often at higher k
  
---

## Future Work

- Random forest, gradient boosting, and neural networks, where membership leakage is more likely
- Cross-visit features for readmission (prior admissions, days since last discharge, lab trends)
- Stronger membership inference attacks (shadow models, likelihood ratio attack)
- Add lab values as quasi-identifiers (for example, as ranges), then measure how many more records k-anonymity removes and how AUROC changes.
- Use clinically meaningful age bands instead of uniform 10-year bins.
- Patient-level DP (one admission per patient, or a bounded contribution per patient)
- Comparison with federated learning and synthetic data generation
- One-hot encode the categorical variables and rerun all experiments
  
---

## References

- Carlini, N., Chien, S., Nasr, M., Song, S., Terzis, A., & Tramèr, F. (2022). Membership inference attacks from first principles. *IEEE Symposium on Security and Privacy*, 1897–1914.
- Chaudhuri, K., Monteleoni, C., & Sarwate, A. D. (2011). Differentially private empirical risk minimization. *Journal of Machine Learning Research, 12*, 1069–1109.
- Dwork, C., & Roth, A. (2014). The algorithmic foundations of differential privacy. *Foundations and Trends in Theoretical Computer Science, 9*(3–4), 211–407.
- Field, C. A., & Welsh, A. H. (2007). Bootstrapping clustered data. *Journal of the Royal Statistical Society: Series B, 69*(3), 369–390.
- Holohan, N., Braghin, S., Mac Aonghusa, P., & Levacher, K. (2019). Diffprivlib: The IBM differential privacy library. *arXiv:1907.02444*.
- MIT Laboratory for Computational Physiology. (n.d.). ADMISSIONS. *MIMIC-III documentation*. https://mimic.mit.edu/docs/iii/tables/admissions/
- Nergiz, M. E., Clifton, C., & Nergiz, A. E. (2009). Multirelational k-anonymity. *IEEE Transactions on Knowledge and Data Engineering, 21*(8), 1104–1117.
- Pedregosa, F., et al. (2011). Scikit-learn: Machine learning in Python. *Journal of Machine Learning Research, 12*, 2825–2830.
- Saeb, S., Lonini, L., Jayaraman, A., Mohr, D. C., & Kording, K. P. (2017). The need to approximate the use-case in clinical machine learning. *GigaScience, 6*(5), gix019.
- Sáinz-Pardo Díaz, J., & López García, Á. (2022). A Python library to check the level of anonymity of a dataset. *Scientific Data, 9*, 785.
- Shokri, R., Stronati, M., Song, C., & Shmatikov, V. (2017). Membership inference attacks against machine learning models. *IEEE Symposium on Security and Privacy*, 3–18.
- Yeom, S., Giacomelli, I., Fredrikson, M., & Jha, S. (2018). Privacy risk in machine learning: Analyzing the connection to overfitting. *IEEE Computer Security Foundations Symposium (CSF)*, 268–282.

---

## Citation

If you use this project, please cite:

> Chou-Kudu, T. (2026). Privacy-Utility Tradeoffs in Healthcare AI: A Comparative Analysis of De-Identification Techniques on Machine Learning Model Performance. MS Capstone, DATA 698, CUNY School of Professional Studies. Revised December 2026.

---

## Contact

Tai Chou-Kudu | [GitHub](https://github.com/tai-chou-kudu)
