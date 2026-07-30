# Dataset note

`Airbnb.csv` is the course dataset supplied for this teaching project. It has
74,111 data rows and the target column `log_price`.

The training notebook deterministically creates two generated files:

- `airbnb_inference.csv`: held-out test features with `id`, but without
  `log_price`; place this file in `data/` before running `setup_gcp`.
- `airbnb_test_labels.csv`: held-out IDs and labels for optional evaluation;
  keep this file local and do not upload it to the inference table.

Both generated files are ignored by Git. Each student creates them by running
the notebook with the documented random seed.

The repository's MIT license applies to the original code and documentation.
It does not create or imply a license for third-party data. Before publishing a
fork publicly, confirm that your course or source license permits redistribution
of the CSV. If it does not, remove `data/Airbnb.csv` and give students a private
download link instead.
