# dbt: MIMIC-III Privacy-Utility Tradeoff Pipeline

This dbt project sits on top of the BigQuery preprocessing pipeline for the
**Privacy-Utility Tradeoffs in Healthcare AI** MS Data Science capstone (CUNY SPS, DATA 698).

## Stack
- **dbt Core** + **dbt-bigquery**
- **Google BigQuery** (set your project ID in `profiles.yml` and `models/sources.yml`)
- **Source data:** MIMIC-III clinical database, preprocessed into `capstone_final_dataset.final_table_v2` by `../05_final_dataset_v2.sql`

## Model Architecture

```
capstone_final_dataset.final_table_v2   ← BigQuery source (built by 05_final_dataset_v2.sql)
        │
        ├── stg_admissions        (view) : filters adults 18-89, derives age_band,
        │                                   ethnicity_grouped, and a re-identification risk tier
        ├── stg_lab_features      (view) : creatinine, BUN, bicarbonate, completeness and outlier flags
        │
        └── mart_cohort_privacy   (table): joined, ML-ready cohort with audit columns
```

## Setup

### 1. Install dependencies
```bash
pip install dbt-core dbt-bigquery
```

### 2. Authenticate with GCP
```bash
gcloud auth application-default login
```

### 3. Copy profiles.yml to your dbt home directory
```bash
mkdir -p ~/.dbt
cp profiles.yml ~/.dbt/profiles.yml
```

### 4. Run the pipeline
```bash
cd dbt/
dbt debug          # verify connection
dbt run            # build all models
dbt test           # run data quality tests
dbt docs generate  # generate documentation
dbt docs serve     # open docs in browser
```

## Data Quality Tests

Tests are defined in `models/schema.yml` and cover:
- `not_null`: key fields are never null
- `unique`: `hadm_id` is unique per admission in staging and mart
- `accepted_values`: targets are 0/1, `ethnicity_grouped` has the 6 notebook categories, and `reidentification_risk` is one of `low_risk`, `medium_risk`, `high_risk`
