from typing import Any

from fastapi import Query
from pydantic import BaseModel
from sqlalchemy import Select, func, select
from sqlalchemy.ext.asyncio import AsyncSession


class PageParams(BaseModel):
    page: int
    limit: int


def page_params(page: int = Query(1, ge=1, le=10_000), limit: int = Query(20, ge=1, le=100)) -> PageParams:
    return PageParams(page=page, limit=limit)


async def paginate(db: AsyncSession, query: Select[Any], params: PageParams) -> dict[str, Any]:
    """API spec §17 page format. `query` must already be owner-filtered and ordered."""
    total = (await db.execute(select(func.count()).select_from(query.order_by(None).subquery()))).scalar_one()
    rows = (await db.execute(query.limit(params.limit).offset((params.page - 1) * params.limit))).scalars().all()
    return {
        "items": rows,
        "pagination": {
            "page": params.page,
            "limit": params.limit,
            "total": total,
            "has_next": params.page * params.limit < total,
        },
    }
