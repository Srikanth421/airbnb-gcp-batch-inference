import json
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).parents[1]


class DataContractTests(unittest.TestCase):
    def test_bigquery_inference_schema_has_features_but_no_target(self):
        schema_path = PROJECT_ROOT / "sql" / "bigquery_schema.json"
        schema = json.loads(schema_path.read_text(encoding="utf-8"))
        columns = [field["name"] for field in schema]

        self.assertEqual(
            columns,
            [
                "id",
                "room_type",
                "accommodates",
                "bathrooms",
                "cancellation_policy",
                "cleaning_fee",
                "instant_bookable",
                "review_scores_rating",
                "bedrooms",
                "beds",
            ],
        )
        self.assertNotIn("log_price", columns)

    def test_inference_query_uses_label_free_table(self):
        query_path = PROJECT_ROOT / "sql" / "inference_query.sql"
        query = query_path.read_text(encoding="utf-8")

        self.assertIn(".airbnb_inference`", query)
        self.assertNotIn("airbnb_raw", query)
        self.assertNotIn("log_price", query)

    def test_setup_scripts_load_generated_inference_csv(self):
        for relative_path in ("scripts/setup_gcp.ps1", "scripts/setup_gcp.sh"):
            script = (PROJECT_ROOT / relative_path).read_text(encoding="utf-8")
            self.assertIn("airbnb_inference.csv", script)
            self.assertIn("airbnb_inference", script)
            self.assertNotIn("airbnb_raw", script)


if __name__ == "__main__":
    unittest.main()
