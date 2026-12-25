from datetime import datetime, timezone
from uuid import uuid4

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.permissions import require_admin
from app.core.supabase import SupabaseRepository, get_repository
from app.schemas.feedback import AdminFeedbackUpdate, AnalysisFeedbackCreate, FeedbackCreate, FeedbackUpdate

router = APIRouter(tags=["feedback"])


@router.post("/feedback", status_code=status.HTTP_201_CREATED)
async def submit_feedback(
    payload: FeedbackCreate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    return await repository.upsert("user_feedback", {"user_id": user.id, **payload.model_dump(mode="json")})


@router.get("/feedback")
async def list_my_feedback(
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> list[dict]:
    return await repository.list("user_feedback", {"user_id": f"eq.{user.id}", "select": "*", "order": "created_at.desc"})


@router.put("/feedback/{feedback_id}")
async def update_my_feedback(
    feedback_id: str,
    payload: FeedbackUpdate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    records = await repository.list("user_feedback", {"id": f"eq.{feedback_id}", "user_id": f"eq.{user.id}", "select": "id,status"})
    if not records or records[0]["status"] not in {"submitted", "under_review", "in_progress"}:
        raise HTTPException(status_code=404, detail="Feedback is not editable")
    return await repository.upsert("user_feedback", {"id": feedback_id, "description": payload.description})


@router.post("/analysis-feedback", status_code=status.HTTP_201_CREATED)
async def submit_analysis_feedback(
    payload: AnalysisFeedbackCreate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    return await repository.upsert("ai_analysis_feedback", {"user_id": user.id, **payload.model_dump(mode="json")})


@router.post("/feedback/screenshot", status_code=status.HTTP_201_CREATED)
async def upload_screenshot(
    file: UploadFile = File(...),
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, str]:
    allowed = {"image/png", "image/jpeg", "image/webp"}
    if file.content_type not in allowed:
        raise HTTPException(status_code=415, detail="Only PNG, JPEG, and WebP screenshots are supported")
    content = await file.read()
    if len(content) > 5 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="Screenshot must be 5 MB or smaller")
    extension = {"image/png": "png", "image/jpeg": "jpg", "image/webp": "webp"}[file.content_type]
    path = f"{user.id}/{uuid4()}.{extension}"
    return {"screenshot_reference": await repository.upload_storage("feedback-screenshots", path, content, file.content_type)}


@router.get("/admin/feedback")
async def admin_feedback(
    status_filter: str | None = Query(default=None, alias="status"),
    category: str | None = None,
    repository: SupabaseRepository = Depends(get_repository),
    _: AuthenticatedUser = Depends(require_admin),
) -> list[dict]:
    params = {"select": "*", "order": "created_at.desc", "limit": "100"}
    if status_filter:
        params["status"] = f"eq.{status_filter}"
    if category:
        params["category"] = f"eq.{category}"
    return await repository.list("user_feedback", params)


@router.get("/admin/feedback/stats")
async def feedback_stats(
    repository: SupabaseRepository = Depends(get_repository),
    _: AuthenticatedUser = Depends(require_admin),
) -> dict:
    records = await repository.list("user_feedback", {"select": "rating,category,status,created_at", "limit": "1000"})
    ratings = [row["rating"] for row in records if row.get("rating") is not None]
    categories: dict[str, int] = {}
    statuses: dict[str, int] = {}
    for row in records:
        categories[row["category"]] = categories.get(row["category"], 0) + 1
        statuses[row["status"]] = statuses.get(row["status"], 0) + 1
    return {
        "total": len(records),
        "average_rating": round(sum(ratings) / len(ratings), 2) if ratings else None,
        "categories": categories,
        "statuses": statuses,
    }


@router.get("/admin/feedback/ai-quality")
async def ai_quality_stats(
    repository: SupabaseRepository = Depends(get_repository),
    _: AuthenticatedUser = Depends(require_admin),
) -> dict:
    records = await repository.list("ai_analysis_feedback", {"select": "outcome,problem_types,created_at", "limit": "1000"})
    outcomes: dict[str, int] = {}
    problems: dict[str, int] = {}
    for row in records:
        outcome = row["outcome"]
        outcomes[outcome] = outcomes.get(outcome, 0) + 1
        for problem in row.get("problem_types") or []:
            problems[problem] = problems.get(problem, 0) + 1
    return {"total": len(records), "outcomes": outcomes, "problems": problems}


@router.put("/admin/feedback/{feedback_id}")
async def update_admin_feedback(
    feedback_id: str,
    payload: AdminFeedbackUpdate,
    user: AuthenticatedUser = Depends(require_admin),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    update = {"id": feedback_id, **payload.model_dump(exclude_none=True)}
    if payload.status == "resolved":
        update["resolved_at"] = datetime.now(timezone.utc).isoformat()
    return await repository.upsert("user_feedback", update)
