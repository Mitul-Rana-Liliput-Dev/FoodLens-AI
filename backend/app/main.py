import logging
import time
from collections import defaultdict, deque

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.api.v1.router import router as v1_router
from app.core.config import get_settings

logger = logging.getLogger("foodlens.api")
logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")

settings = get_settings()
app = FastAPI(title=settings.app_name, version="0.1.0")

cors_origins = [origin.strip() for origin in settings.cors_origins.split(",") if origin.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins,
    allow_credentials=bool(cors_origins),
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)

_request_windows: dict[str, deque[float]] = defaultdict(deque)
_WINDOW_SECONDS = 60.0


@app.middleware("http")
async def rate_limit_and_log(request: Request, call_next):
    start = time.monotonic()
    client_ip = request.client.host if request.client else "unknown"
    limit = max(1, get_settings().rate_limit_requests_per_minute)

    if request.url.path != f"{settings.api_prefix}/health":
        now = time.monotonic()
        bucket = _request_windows[client_ip]
        while bucket and now - bucket[0] > _WINDOW_SECONDS:
            bucket.popleft()
        if len(bucket) >= limit:
            logger.warning("rate_limit_exceeded method=%s path=%s status=429", request.method, request.url.path)
            return JSONResponse(status_code=429, content={"detail": "Too many requests. Please try again shortly."})
        bucket.append(now)

    response = await call_next(request)
    duration_ms = round((time.monotonic() - start) * 1000, 1)
    logger.info("request method=%s path=%s status=%s duration_ms=%s", request.method, request.url.path, response.status_code, duration_ms)
    return response


app.include_router(v1_router, prefix=settings.api_prefix)
