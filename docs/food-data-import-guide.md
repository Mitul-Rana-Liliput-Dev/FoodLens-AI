# Food data import

Authorized admins upload CSV or JSON through `POST /api/v1/admin/foods/import`.
The endpoint validates the required identity fields (`name_en`, `name_bn`,
`category_id`, `food_type`, and `food_state`) and returns a preview containing
new, invalid, and missing-nutrition counts. The preview is stored as an import
job and is not published automatically.

Imports must be reviewed and approved by an administrator before records become
verified. Use stable source identifiers and the database uniqueness constraints
to make repeated imports idempotent. XLSX is intentionally not enabled until a
reviewed parser dependency is added.
