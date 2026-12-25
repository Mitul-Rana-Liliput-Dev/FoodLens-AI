# Food verification

New food records and nutrient rows start as `draft` or `pending_review`.
Admins review names, food state, edible-weight basis, source license,
transformations, and missing values before verification.

Only records with `verification_status = verified` are visible through public
food queries. Verification and rejection create review-history records with
the reviewer and notes. A missing nutrient remains missing; reviewers must not
enter zero unless the source explicitly reports zero.
