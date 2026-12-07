import hashlib
import re
import struct
from uuid import UUID, uuid4

from fastapi import UploadFile
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.ai.spreadsheet import CSV_MIME, XLSX_MIME, SpreadsheetError, check_xlsx, decode_csv
from app.modules.files.models import StoredFile
from app.modules.files.schemas import FileOut, SignedDownloadOut, SignedUploadIn, SignedUploadOut
from app.modules.files.storage import PrivateStorageClient
from app.shared.ownership import get_owned

FILE_NOT_FOUND = "FILE_NOT_FOUND"
MAX_IMAGE_DIM = 10_000
MAX_PDF_PAGES = 25

_EXT_TO_MIME = {
    ".pdf": "application/pdf",
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".xlsx": XLSX_MIME,
    ".csv": CSV_MIME,
}
_MIME_TO_EXT = {
    "application/pdf": ".pdf",
    "image/png": ".png",
    "image/jpeg": ".jpg",
    XLSX_MIME: ".xlsx",
    CSV_MIME: ".csv",
}
_PDF_SCRIPT_MARKERS = re.compile(rb"/(?:JavaScript|JS|Launch|RichMedia)\b", re.IGNORECASE)
_PDF_PAGE_MARKER = re.compile(rb"/Type\s*/Page\b")


def assert_safe_filename(filename: str | None) -> str:
    """Rejects path traversal & control sequences; returns validated lowercase extension."""
    if not filename or "\x00" in filename:
        raise AppError(422, "VALIDATION_ERROR", "Invalid file name.", {"filename": "Provide a valid file name."})
    if ".." in filename or "/" in filename or "\\" in filename:
        raise AppError(422, "VALIDATION_ERROR", "Path traversal is not allowed.", {"filename": "Unsafe file path."})
    ext = "." + filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
    if ext not in _EXT_TO_MIME:
        raise AppError(415, "UNSUPPORTED_MEDIA_TYPE", "Upload a PDF, PNG, JPEG, Excel (.xlsx) or CSV file.")
    return ext


def _sniff_magic_and_safety(data: bytes, expected_mime: str) -> None:
    if expected_mime in (XLSX_MIME, CSV_MIME):
        try:
            check_xlsx(data) if expected_mime == XLSX_MIME else decode_csv(data)
        except SpreadsheetError as exc:
            raise AppError(422, "VALIDATION_ERROR", str(exc), {"file": "Invalid spreadsheet."}) from exc
    elif expected_mime == "image/png":
        if len(data) < 24 or not data.startswith(b"\x89PNG\r\n\x1a\n") or data[12:16] != b"IHDR":
            raise AppError(
                422, "VALIDATION_ERROR", "File contents do not match a valid PNG image.", {"file": "Corrupt PNG."}
            )
        width, height = struct.unpack(">II", data[16:24])
        if width <= 0 or height <= 0 or width > MAX_IMAGE_DIM or height > MAX_IMAGE_DIM:
            raise AppError(
                422, "VALIDATION_ERROR", "Image dimensions exceed allowed limits.", {"file": "Image too large."}
            )
    elif expected_mime == "image/jpeg":
        if len(data) < 4 or not data.startswith(b"\xff\xd8\xff"):
            raise AppError(
                422, "VALIDATION_ERROR", "File contents do not match a valid JPEG image.", {"file": "Corrupt JPEG."}
            )
    elif expected_mime == "application/pdf":
        if len(data) < 8 or not data.lstrip().startswith(b"%PDF-"):
            raise AppError(
                422, "VALIDATION_ERROR", "File contents do not match a valid PDF document.", {"file": "Corrupt PDF."}
            )
        if _PDF_SCRIPT_MARKERS.search(data):
            raise AppError(
                422,
                "VALIDATION_ERROR",
                "Active scripts or launch actions in PDFs are blocked.",
                {"file": "Unsafe PDF."},
            )
        page_count = len(_PDF_PAGE_MARKER.findall(data))
        if page_count > MAX_PDF_PAGES:
            raise AppError(
                422, "VALIDATION_ERROR", f"PDFs must be {MAX_PDF_PAGES} pages or fewer.", {"file": "Too many pages."}
            )


def validate_timetable_upload(filename: str | None, content_type: str | None, data: bytes) -> tuple[str, str, str]:
    """Validates extension, MIME, magic signature, safety limits, and returns `(mime, safe_ext, sha256)`."""
    s = get_settings()
    if not data:
        raise AppError(422, "VALIDATION_ERROR", "Uploaded file is empty.", {"file": "File cannot be empty."})
    if len(data) > s.upload_max_bytes:
        raise AppError(413, "PAYLOAD_TOO_LARGE", f"File must be {s.upload_max_bytes // (1024 * 1024)} MB or smaller.")

    ext = assert_safe_filename(filename)
    ext_mime = _EXT_TO_MIME[ext]
    declared_mime = (content_type or "").split(";")[0].strip().lower()
    if declared_mime == "image/jpg":
        declared_mime = "image/jpeg"
    if ext == ".csv" and declared_mime in {"application/vnd.ms-excel", "text/plain", "application/csv"}:
        declared_mime = CSV_MIME  # browsers/Windows label .csv inconsistently
    if declared_mime == "application/octet-stream":
        declared_mime = ""  # unknown type: trust the extension + magic check below
    if declared_mime and declared_mime != ext_mime:
        raise AppError(
            422, "VALIDATION_ERROR", "File extension does not match content type.", {"file": "Type mismatch."}
        )

    _sniff_magic_and_safety(data, ext_mime)
    sha = hashlib.sha256(data).hexdigest()
    return ext_mime, _MIME_TO_EXT[ext_mime], sha


def safe_storage_key(user_id: UUID, safe_ext: str) -> str:
    return f"{user_id}/{uuid4()}{safe_ext}"


async def find_reusable_import_by_sha256(db: AsyncSession, user_id: UUID, sha256: str) -> tuple[UUID, UUID] | None:
    """Returns `(file_id, import_id)` when this user already imported an identical file cleanly."""
    from app.modules.timetable_import.models import TimetableImport

    row = (
        await db.execute(
            select(StoredFile.id, TimetableImport.id)
            .join(TimetableImport, TimetableImport.file_id == StoredFile.id)
            .where(
                StoredFile.user_id == user_id,
                StoredFile.sha256 == sha256,
                StoredFile.status.in_(("uploaded", "processed")),
                TimetableImport.status.in_(("processing", "review_required", "confirmed")),
            )
            .order_by(TimetableImport.created_at.desc())
            .limit(1)
        )
    ).first()
    return (row[0], row[1]) if row is not None else None


async def create_signed_upload(
    db: AsyncSession, user_id: UUID, body: SignedUploadIn, *, storage: PrivateStorageClient
) -> SignedUploadOut:
    ext = assert_safe_filename(body.filename)
    if _EXT_TO_MIME[ext] != body.mime:
        raise AppError(422, "VALIDATION_ERROR", "Extension and MIME type do not match.", {"mime": "Mismatch."})

    reusable = await find_reusable_import_by_sha256(db, user_id, body.sha256)
    if reusable is not None:
        return SignedUploadOut(
            file_id=reusable[0],
            storage_path="deduplicated",
            expires_in=get_settings().signed_url_expires_seconds,
            deduplicated=True,
            existing_import_id=reusable[1],
        )

    s = get_settings()
    path = safe_storage_key(user_id, _MIME_TO_EXT[body.mime])
    file_row = StoredFile(
        user_id=user_id,
        storage_path=path,
        mime=body.mime,
        size=body.size,
        sha256=body.sha256,
        status="pending_upload",
    )
    db.add(file_row)
    await db.flush()
    signed_url, token = await storage.create_signed_upload_url(s.storage_bucket_uploads, path)
    return SignedUploadOut(
        file_id=file_row.id,
        storage_path=path,
        upload_url=signed_url,
        token=token,
        expires_in=s.signed_url_expires_seconds,
    )


async def issue_signed_download_url(
    db: AsyncSession, user_id: UUID, file_id: UUID, *, storage: PrivateStorageClient
) -> SignedDownloadOut:
    file_row = await get_owned(db, StoredFile, file_id, user_id, FILE_NOT_FOUND)
    if file_row.status not in {"uploaded", "processed"}:
        raise AppError(409, "INVALID_STATUS_TRANSITION", "File upload has not completed.")
    s = get_settings()
    signed = await storage.create_signed_download_url(
        s.storage_bucket_uploads, file_row.storage_path, expires_in=s.signed_url_expires_seconds
    )
    return SignedDownloadOut(file_id=file_row.id, signed_url=signed, expires_in=s.signed_url_expires_seconds)


async def upload_private_file(
    db: AsyncSession, user_id: UUID, upload: UploadFile, *, storage: PrivateStorageClient
) -> FileOut:
    """Validates and stores a private user file directly via signed upload, returning its file record."""
    s = get_settings()
    raw = await upload.read(s.upload_max_bytes + 1)
    mime, safe_ext, sha = validate_timetable_upload(upload.filename, upload.content_type, raw)
    path = safe_storage_key(user_id, safe_ext)
    row = StoredFile(user_id=user_id, storage_path=path, mime=mime, size=len(raw), sha256=sha, status="pending_upload")
    db.add(row)
    await db.flush()
    signed_url, _ = await storage.create_signed_upload_url(s.storage_bucket_uploads, path)
    await storage.upload_with_signed_url(signed_url, raw, mime=mime)
    row.status = "uploaded"
    await db.flush()
    return FileOut.model_validate(row)
