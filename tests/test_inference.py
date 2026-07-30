import importlib.util
import math
import unittest
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd


MODULE_PATH = Path(__file__).parents[1] / "inference" / "main.py"
SPEC = importlib.util.spec_from_file_location("inference_main", MODULE_PATH)
inference = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(inference)


class DummyModel:
    def predict(self, frame):
        assert list(frame.columns) == inference.FEATURE_COLUMNS
        return np.array([math.log(100.0), math.log(250.0)])


def valid_frame():
    return pd.DataFrame(
        [
            {
                "id": 1,
                "room_type": "Entire home/apt",
                "accommodates": 2,
                "bathrooms": 1.0,
                "cancellation_policy": "flexible",
                "cleaning_fee": "TRUE",
                "instant_bookable": "t",
                "review_scores_rating": 95.0,
                "bedrooms": 1.0,
                "beds": 1.0,
            },
            {
                "id": 2,
                "room_type": "Private room",
                "accommodates": 1,
                "bathrooms": 1.0,
                "cancellation_policy": "moderate",
                "cleaning_fee": "FALSE",
                "instant_bookable": "f",
                "review_scores_rating": 90.0,
                "bedrooms": 1.0,
                "beds": 1.0,
            },
        ]
    )


class InferenceTests(unittest.TestCase):
    def test_parse_gs_uri(self):
        self.assertEqual(
            inference.parse_gs_uri("gs://demo-bucket/config/query.sql"),
            ("demo-bucket", "config/query.sql"),
        )

    def test_render_query_replaces_controlled_identifiers(self):
        template = "SELECT * FROM `{{PROJECT_ID}}.{{BQ_DATASET}}.airbnb_inference`"
        rendered = inference.render_query(template, "demo-project", "model_demo")
        self.assertIn("`demo-project.model_demo.airbnb_inference`", rendered)

    def test_render_query_rejects_invalid_identifier(self):
        with self.assertRaises(ValueError):
            inference.render_query("SELECT 1", "project`; DROP TABLE x; --", "dataset")

    def test_missing_feature_fails(self):
        frame = valid_frame().drop(columns=["bedrooms"])
        with self.assertRaisesRegex(ValueError, "bedrooms"):
            inference.validate_input_frame(frame)

    def test_predictions_reverse_log_target(self):
        scored_at = datetime(2026, 7, 29, tzinfo=timezone.utc)
        result = inference.make_predictions(
            valid_frame(), DummyModel(), "1.0", "run-123", scored_at
        )
        np.testing.assert_allclose(result["predicted_price"], [100.0, 250.0])
        self.assertEqual(result["model_version"].tolist(), ["1.0", "1.0"])
        self.assertEqual(result["run_id"].tolist(), ["run-123", "run-123"])


if __name__ == "__main__":
    unittest.main()
