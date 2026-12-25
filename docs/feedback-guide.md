# Feedback and continuous improvement

Authenticated users can submit category-based feedback with an optional 1–5
rating, priority, description, and related scan identifier. Feedback is
private to its owner through RLS. Administrators can review, respond, change
status, and identify recurring categories.

Analysis feedback is stored separately from the original analysis. The
`ai_analysis_feedback.original_result` JSON is preserved alongside the
outcome, problem types, and user correction. These records are evaluation
data only; they do not automatically train or change an AI model.

Screenshots are uploaded only through the authenticated backend endpoint:
`POST /api/v1/feedback/screenshot`. Files are limited to PNG, JPEG, or WebP
and 5 MB, and are stored in the private `feedback-screenshots` bucket under
the authenticated user's UUID folder.

## Endpoints

- `POST /api/v1/feedback`
- `GET /api/v1/feedback`
- `PUT /api/v1/feedback/{id}`
- `POST /api/v1/feedback/screenshot`
- `POST /api/v1/analysis-feedback`
- `GET /api/v1/admin/feedback`
- `GET /api/v1/admin/feedback/stats`
- `GET /api/v1/admin/feedback/ai-quality`
- `PUT /api/v1/admin/feedback/{id}`
