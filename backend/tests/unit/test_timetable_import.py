import struct
from uuid import uuid4

import pytest

from app.core.errors import AppError
from app.modules.files.service import safe_storage_key, validate_timetable_upload


def _valid_png(width: int = 100, height: int = 100) -> bytes:
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + ihdr + b"\x00\x00\x00\x00"


def test_file_security_pipeline_validation_and_safe_keys() -> None:
    uid = uuid4()
    key = safe_storage_key(uid, ".png")
    assert key.startswith(f"{uid}/") and key.endswith(".png") and ".." not in key

    # Valid PNG & PDF
    mime, ext, sha = validate_timetable_upload("timetable.png", "image/png", _valid_png())
    assert (mime, ext) == ("image/png", ".png") and len(sha) == 64

    pdf_mime, pdf_ext, _ = validate_timetable_upload("sched.pdf", "application/pdf", b"%PDF-1.4\n/Type /Page\n%%EOF")
    assert (pdf_mime, pdf_ext) == ("application/pdf", ".pdf")

    # Path traversal rejected
    for evil in ("../../secret.png", "dir/sub.png", r"dir\sub.png", "bad\x00.png"):
        with pytest.raises(AppError) as exc:
            validate_timetable_upload(evil, "image/png", _valid_png())
        assert exc.value.status == 422

    # Content-type spoofing (HTML disguised as .png) rejected
    with pytest.raises(AppError) as exc_spoof:
        validate_timetable_upload("hack.png", "image/png", b"<html><script>alert(1)</script></html>")
    assert exc_spoof.value.status == 422

    # Extension mismatch (jpg bytes / pdf extension) rejected
    with pytest.raises(AppError) as exc_ext:
        validate_timetable_upload("hack.pdf", "image/jpeg", b"\xff\xd8\xff\xe0hello")
    assert exc_ext.value.status == 422

    # Decompression bomb PNG rejected
    with pytest.raises(AppError) as exc_bomb:
        validate_timetable_upload("huge.png", "image/png", _valid_png(25000, 25000))
    assert exc_bomb.value.status == 422

    # Scripted PDF rejected
    with pytest.raises(AppError) as exc_js:
        validate_timetable_upload("evil.pdf", "application/pdf", b"%PDF-1.7\n/Type /Action /S /JavaScript\n")
    assert exc_js.value.status == 422

    # Oversized rejected (413)
    with pytest.raises(AppError) as exc_big:
        validate_timetable_upload("big.png", "image/png", _valid_png() + b"0" * (10 * 1024 * 1024 + 1))
    assert exc_big.value.status == 413
