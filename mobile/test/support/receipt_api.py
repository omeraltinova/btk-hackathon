"""Local integration fixture: real backend/database, fake receipt OCR and storage.

Run only with a disposable database; this is never imported by the app.
"""

import sys
from collections.abc import Sequence
from datetime import UTC, datetime
from decimal import Decimal
from pathlib import Path
from uuid import UUID

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "backend"))

from app.main import app
from app.models.category import Category
from app.routers.receipts import get_receipt_ocr_service, get_receipt_storage
from app.schemas.receipt import ReceiptCandidateRead, ReceiptItemRead
from app.services.minio import StoredReceipt


class FixtureStorage:
    def save_receipt(
        self, *, user_id: UUID, filename: str, content: bytes, content_type: str
    ) -> StoredReceipt:
        assert filename == "fixture.png"
        assert content == bytes([137, 80, 78, 71])
        assert content_type == "image/png"
        return StoredReceipt(
            object_name=f"receipts/{user_id}/fixture.png",
            public_url=f"https://fixture.invalid/receipts/{user_id}/fixture.png",
        )


class FixtureOcr:
    def analyze(
        self,
        *,
        content: bytes,
        content_type: str,
        filename: str,
        receipt_image_url: str,
        categories: Sequence[Category],
    ) -> ReceiptCandidateRead:
        category = next(
            category for category in categories if category.name == "Market"
        )
        return ReceiptCandidateRead(
            merchant="Test Market",
            amount=Decimal("125.50"),
            occurred_at=datetime(2026, 5, 15, 10, 0, tzinfo=UTC),
            category_id=category.id,
            category_name=category.name,
            description="Test fişi",
            receipt_image_url=receipt_image_url,
            raw_ocr_data={"fixture": True},
            items=[
                ReceiptItemRead(
                    name="Ekmek", quantity=Decimal(1), amount=Decimal("10.00")
                )
            ],
            confidence=Decimal("0.90"),
        )


app.dependency_overrides[get_receipt_storage] = lambda: FixtureStorage()
app.dependency_overrides[get_receipt_ocr_service] = lambda: FixtureOcr()

if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="127.0.0.1", port=18000, access_log=False)
