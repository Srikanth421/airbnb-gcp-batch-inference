-- Edit the WHERE and LIMIT clauses to choose the next scoring batch.
-- Keep id and every feature column because the serialized pipeline expects them.
SELECT
  id,
  room_type,
  accommodates,
  bathrooms,
  cancellation_policy,
  cleaning_fee,
  instant_bookable,
  review_scores_rating,
  bedrooms,
  beds
FROM `{{PROJECT_ID}}.{{BQ_DATASET}}.airbnb_inference`
WHERE accommodates BETWEEN 1 AND 12
  AND bedrooms IS NOT NULL
ORDER BY id
LIMIT 200
