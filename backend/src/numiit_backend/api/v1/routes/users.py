from fastapi import APIRouter, Depends
from numiit_backend.api.deps import get_current_user
from numiit_backend.models.user import User
from numiit_backend.schemas.user import UserRead

router = APIRouter()


@router.get("/me", response_model=UserRead)
def read_current_user(current_user: User = Depends(get_current_user)) -> UserRead:
    return current_user
