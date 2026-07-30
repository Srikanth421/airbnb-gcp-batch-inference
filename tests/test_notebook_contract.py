import json
import unittest
from pathlib import Path


NOTEBOOK_PATH = (
    Path(__file__).parents[1]
    / "notebooks"
    / "01_train_airbnb_model_colab.ipynb"
)


class NotebookContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        notebook = json.loads(NOTEBOOK_PATH.read_text(encoding="utf-8"))
        cls.code = "\n".join(
            "".join(cell.get("source", []))
            for cell in notebook["cells"]
            if cell["cell_type"] == "code"
        )

    def test_declares_separate_train_validation_and_test_sizes(self):
        self.assertIn("TRAIN_SIZE = 0.70", self.code)
        self.assertIn("VALIDATION_SIZE = 0.15", self.code)
        self.assertIn("TEST_SIZE = 0.15", self.code)
        self.assertIn("X_train, y_train", self.code)
        self.assertIn("X_validation, y_validation", self.code)
        self.assertIn("X_test, y_test", self.code)

    def test_model_selection_precedes_final_test_evaluation(self):
        validation_position = self.code.index(
            "validation_prediction = pipeline.predict(X_validation)"
        )
        selection_position = self.code.index(
            'selected_name = validation_metrics_df.iloc[0]["model"]'
        )
        refit_position = self.code.index(
            "selected_pipeline.fit(X_train_validation, y_train_validation)"
        )
        test_position = self.code.index(
            "test_prediction = selected_pipeline.predict(X_test)"
        )

        self.assertLess(validation_position, selection_position)
        self.assertLess(selection_position, refit_position)
        self.assertLess(refit_position, test_position)

    def test_exported_inference_batch_excludes_target(self):
        expected_feature_contract = (
            'FEATURES = [\n'
            '    "room_type", "accommodates", "bathrooms", "cancellation_policy",\n'
            '    "cleaning_fee", "instant_bookable", "review_scores_rating", "bedrooms", "beds"\n'
            "]"
        )
        self.assertIn(expected_feature_contract, self.code)
        self.assertIn(
            "inference_batch = test_df[[ID_COLUMN, *FEATURES]].copy()", self.code
        )
        self.assertIn("assert TARGET not in inference_batch.columns", self.code)
        self.assertIn(
            'test_labels = test_df[[ID_COLUMN, TARGET]].copy()', self.code
        )


if __name__ == "__main__":
    unittest.main()
