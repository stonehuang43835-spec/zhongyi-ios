import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

# Add document date helper before serialize_document
anchor = "def serialize_document(document: HealthDocument, include_content: bool = False) -> dict:\n"
helper = '''def _document_date(document: HealthDocument) -> str:
    """文档的业务日期：优先报告/检查日期，回退上传日期。"""
    extracted = getattr(document, "extracted", None) or {}
    meta = extracted.get("document_meta") if isinstance(extracted, dict) else None
    if isinstance(meta, dict):
        for key in ("exam_date", "document_date", "report_date"):
            value = meta.get(key)
            if value:
                text = str(value).strip()
                if len(text) >= 10:
                    return text[:10]
    created = getattr(document, "created_at", None)
    return created.date().isoformat() if created else ""


def serialize_document(document: HealthDocument, include_content: bool = False) -> dict:
'''
assert anchor in s
s = s.replace(anchor, helper, 1)

# Add derived fields in serialize_document
old = '''        "status": document.status,
        "error": document.error,
        "extracted": _json_safe(document.extracted or {}),'''
new = '''        "status": document.status,
        "error": document.error,
        "document_date": _document_date(document),
        "exam_date": ((document.extracted or {}).get("document_meta") or {}).get("exam_date")
        if isinstance(document.extracted, dict) else None,
        "institution": ((document.extracted or {}).get("document_meta") or {}).get("institution")
        if isinstance(document.extracted, dict) else None,
        "extracted": _json_safe(document.extracted or {}),'''
assert old in s
s = s.replace(old, new, 1)

# Sort dossier docs by document date
old = '''            documents_stmt = (
                select(HealthDocument)
                .where(HealthDocument.member_id == member_uuid)
                .order_by(HealthDocument.created_at.desc())
                .limit(10)
            )
            documents = (await session.exec(documents_stmt)).all()'''
new = '''            documents_stmt = (
                select(HealthDocument)
                .where(HealthDocument.member_id == member_uuid)
                .order_by(HealthDocument.created_at.desc())
                .limit(50)
            )
            documents = list((await session.exec(documents_stmt)).all())
            documents.sort(key=lambda doc: (_document_date(doc), doc.created_at or datetime.min), reverse=True)
            documents = documents[:10]'''
assert old in s
s = s.replace(old, new, 1)

# Sort list_documents by date
old = '''            documents = (
                await session.exec(
                    select(HealthDocument)
                    .where(HealthDocument.member_id == member_uuid)
                    .order_by(HealthDocument.created_at.desc())
                    .limit(limit)
                )
            ).all()
            return {"items": [serialize_document(d) for d in documents], "total": len(documents)}'''
new = '''            documents = list(
                (
                    await session.exec(
                        select(HealthDocument)
                        .where(HealthDocument.member_id == member_uuid)
                        .order_by(HealthDocument.created_at.desc())
                        .limit(max(limit, 100))
                    )
                ).all()
            )
            documents.sort(key=lambda doc: (_document_date(doc), doc.created_at or datetime.min), reverse=True)
            documents = documents[:limit]
            return {"items": [serialize_document(d) for d in documents], "total": len(documents)}'''
assert old in s
s = s.replace(old, new, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('records sorting')
