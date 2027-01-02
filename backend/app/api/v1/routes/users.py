from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy.orm import Session
from app.api.deps import get_current_user, get_current_admin_user
from app.core.storage import delete_user_files
from app.db.session import get_db
from app.models.user import User
from app.schemas.user import UserRead

router = APIRouter()


@router.get("/me", response_model=UserRead)
def read_current_user(current_user: User = Depends(get_current_user)) -> UserRead:
    return current_user


@router.get("", response_model=list[UserRead])
@router.get("/", response_model=list[UserRead], include_in_schema=False)
def list_users(
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_admin_user),
) -> list[UserRead]:
    return db.query(User).order_by(User.id.asc()).all()


@router.put("/{id}/role", response_model=UserRead)
def update_user_role(
    id: int,
    role: str,
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_admin_user),
) -> UserRead:
    if role not in ["user", "admin"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid role. Must be 'user' or 'admin'."
        )
    user = db.query(User).filter(User.id == id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found"
        )

    if user.id == admin_user.id and role != "admin":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot remove your own administrator privileges."
        )

    admin_count = db.query(User).filter(User.role == "admin").count()
    if user.role == "admin" and role != "admin" and admin_count <= 2:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A minimum of two administrator accounts must be preserved."
        )

    user.role = role
    db.commit()
    db.refresh(user)
    return user


@router.delete("/{id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_user(
    id: int,
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_admin_user),
):
    user = db.query(User).filter(User.id == id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found"
        )
    if user.id == admin_user.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot delete yourself"
        )

    if user.role == "admin":
        admin_count = db.query(User).filter(User.role == "admin").count()
        if admin_count <= 2:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Cannot delete an administrator when only two admin accounts exist."
            )

    target_user_id = user.id
    db.delete(user)
    db.commit()
    delete_user_files(target_user_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)

