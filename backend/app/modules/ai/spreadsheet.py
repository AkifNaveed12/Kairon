"""Turns uploaded spreadsheets (.xlsx / .csv) into plain text an LLM can read exactly.

Spreadsheets are already structured, so a text model reading cell values beats a vision model
guessing grid columns from pixels. Merged cells are copied into every column they span, so a
class covering slots 1-6 shows up under each of those slot headers.
"""

import csv
import io
import zipfile

from openpyxl import load_workbook

XLSX_MIME = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
CSV_MIME = "text/csv"
SPREADSHEET_MIMES = frozenset({XLSX_MIME, CSV_MIME})

MAX_SHEETS = 5
MAX_ROWS = 200
MAX_COLS = 60
MAX_TEXT_CHARS = 60_000
MAX_UNZIPPED_BYTES = 30 * 1024 * 1024  # zip-bomb guard for .xlsx


class SpreadsheetError(ValueError):
    pass


def decode_csv(data: bytes) -> str:
    if b"\x00" in data:
        raise SpreadsheetError("CSV contains binary data.")
    for enc in ("utf-8-sig", "cp1252"):
        try:
            return data.decode(enc)
        except UnicodeDecodeError:
            continue
    raise SpreadsheetError("CSV is not valid text.")


def check_xlsx(data: bytes) -> None:
    try:
        with zipfile.ZipFile(io.BytesIO(data)) as zf:
            names = set(zf.namelist())
            if "xl/workbook.xml" not in names:
                raise SpreadsheetError("Not an Excel workbook.")
            if sum(i.file_size for i in zf.infolist()) > MAX_UNZIPPED_BYTES:
                raise SpreadsheetError("Workbook is too large once unpacked.")
            if any(n.startswith("xl/vbaProject") or n.endswith(".bin") for n in names):
                raise SpreadsheetError("Workbooks with macros or embedded binaries are blocked.")
    except zipfile.BadZipFile as exc:
        raise SpreadsheetError("Not an Excel workbook.") from exc


def _rows_to_text(rows: list[list[str]]) -> str:
    # "C3=value" keeps column alignment explicit, so a model can match a class to its header time slot.
    lines = []
    for r in rows[:MAX_ROWS]:
        cells = [f"C{i}={c.strip().replace(chr(10), ' ')}" for i, c in enumerate(r[:MAX_COLS], 1) if c.strip()]
        if cells:
            lines.append(" | ".join(cells))
    return "\n".join(lines)


def spreadsheet_to_text(data: bytes, mime: str) -> str:
    if mime == CSV_MIME:
        text = _rows_to_text([list(r) for r in csv.reader(io.StringIO(decode_csv(data)))])
    elif mime == XLSX_MIME:
        check_xlsx(data)
        wb = load_workbook(io.BytesIO(data), data_only=True)  # data_only: cached values, never formulas
        parts: list[str] = []
        for ws in wb.worksheets[:MAX_SHEETS]:
            grid = [["" if v is None else str(v) for v in row] for row in ws.iter_rows(values_only=True)]
            for rng in ws.merged_cells.ranges:
                value = grid[rng.min_row - 1][rng.min_col - 1] if rng.min_row <= len(grid) else ""
                for r in range(rng.min_row - 1, min(rng.max_row, len(grid))):
                    for c in range(rng.min_col - 1, min(rng.max_col, len(grid[r]))):
                        grid[r][c] = value
            parts.append(f"## Sheet: {ws.title}\n{_rows_to_text(grid)}")
        text = "\n\n".join(parts)
    else:
        raise SpreadsheetError("Unsupported spreadsheet type.")
    if not text.strip():
        raise SpreadsheetError("The spreadsheet is empty.")
    return text[:MAX_TEXT_CHARS]
