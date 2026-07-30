# Cost guide

This is a small demonstration, but it requires a billing-enabled Google Cloud
project and is not guaranteed to cost zero.

For a few classroom executions, the expected charge is normally zero or a few
cents when the account is within the applicable free tiers. Pricing and free
tier eligibility vary by account and can change.

## Where costs can occur

| Service | Usage in this project | Cost control |
|---|---|---|
| BigQuery | A query scans the small, held-out scoring table (approximately 15% of the 74,111-row dataset). | Keep the selected column list narrow. `LIMIT` limits returned rows but does not by itself reduce bytes scanned. |
| Cloud Run Jobs | One 1-vCPU, 2-GiB task for each execution, billed for at least one minute. | Run only on demand and delete the job after the lab. |
| Cloud Build | Builds the Docker image. | Build once before class; do not rebuild for SQL-only changes. |
| Artifact Registry | Stores the built image. | Delete the demo repository after the course. |
| BigQuery and Cloud Storage | Store the source table, SQL file, and small prediction CSV files. | Use the cleanup script when finished. |

At the time this guide was prepared:

- BigQuery included the first 1 TiB of query data and 10 GiB of storage per
  month in its free tier.
- Google documented Cloud Run free CPU and memory allowances, and its example
  of 730 one-minute 1-vCPU/512-MiB job executions was within the free tier.
- Cloud Build documented a promotional monthly build-minute allowance for its
  default `e2-standard-2` pool.

Always verify the current official pages:

- [BigQuery pricing](https://cloud.google.com/bigquery/pricing)
- [Cloud Run pricing](https://cloud.google.com/run/pricing)
- [Cloud Build pricing](https://cloud.google.com/build/pricing)
- [Cloud Storage pricing](https://cloud.google.com/storage/pricing)

## Practical classroom budget

Set a small Cloud Billing budget alert before the lab. A budget alert reports
spend; it does not automatically cap usage.

The safest teaching pattern is:

1. provision and build once before class;
2. run one smoke test;
3. execute only a few times during class;
4. use `cleanup_gcp` after the session.
