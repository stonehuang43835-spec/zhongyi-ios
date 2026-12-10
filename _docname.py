import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

# Add name helpers after _document_date helper
anchor = '''def serialize_document(document: HealthDocument, include_content: bool = False) -> dict:'''
helpers = '''def _normalize_person_name(value: Any) -> str:
    text = str(value or "").strip()
    if not text:
        return ""
    for suffix in ("先生", "女士", "小姐", "同志"):
        if text.endswith(suffix) and len(text) > len(suffix):
            text = text[: -len(suffix)]
    return re.sub(r"[\\s·,，.。:：;；\\-—_()（）\\[\\]【】*]", "", text).lower()


def _person_names_match(document_name: str, archive_names: list[str]) -> bool:
    doc = _normalize_person_name(document_name)
    if not doc:
        return True
    for raw in archive_names:
        archive = _normalize_person_name(raw)
        if not archive:
            continue
        if doc == archive or doc in archive or archive in doc:
            return True
    return False


def serialize_document(document: HealthDocument, include_content: bool = False) -> dict:'''
assert anchor in s
s = s.replace(anchor, helpers, 1)

# Add patient name to metadata default and extraction
s = s.replace(
    '''            "report_title": title,
            "report_summary": None,
            "source": "rule",''',
    '''            "report_title": title,
            "report_summary": None,
            "patient_name": None,
            "name_match": None,
            "source": "rule",''',
    1,
)
s = s.replace(
    '''                '"is_checkup":true或false,"report_title":"报告标题",' ''',
    '''                '"is_checkup":true或false,"report_title":"报告标题",'
                '"patient_name":"报告上的受检者/患者姓名，没有则空字符串",' ''',
    1,
)
s = s.replace(
    '''                report_summary = str(data.get("report_summary") or "").strip()
                if report_summary:
                    metadata["report_summary"] = report_summary[:2000]''',
    '''                report_summary = str(data.get("report_summary") or "").strip()
                if report_summary:
                    metadata["report_summary"] = report_summary[:2000]
                patient_name = str(data.get("patient_name") or "").strip()
                if patient_name:
                    metadata["patient_name"] = patient_name[:80]''',
    1,
)

# Insert validation after metadata assigned and before checkup date
old = '''            metadata = await self._extract_document_metadata(text or "", title, doc_type)
            checkup_date = _as_date(metadata.get("exam_date"))
            institution = metadata.get("institution")'''
new = '''            metadata = await self._extract_document_metadata(text or "", title, doc_type)
            # 姓名核对：文档有姓名时，必须与健康档案姓名一致；档案无姓名则默认当前上传者档案。
            member_row = await session.get(FamilyMember, member_id)
            profile_row = (
                await session.exec(select(MemberProfile).where(MemberProfile.member_id == member_id))
            ).first()
            archive_names = []
            if member_row is not None and getattr(member_row, "name", None):
                archive_names.append(str(member_row.name))
            if profile_row is not None and isinstance(profile_row.basic_info, dict):
                for key in ("name", "display_name", "real_name"):
                    value = profile_row.basic_info.get(key)
                    if value:
                        archive_names.append(str(value))
            archive_names = list(dict.fromkeys(name.strip() for name in archive_names if str(name).strip()))
            document_name = str(metadata.get("patient_name") or "").strip()
            if document_name and archive_names and not _person_names_match(document_name, archive_names):
                document.status = "failed"
                document.error = (
                    f"文档姓名「{document_name}」与健康档案姓名「{'、'.join(archive_names)}」不一致，已拒绝归档"
                )
                document.raw_text = text
                metadata["name_match"] = "mismatch"
                extracted["document_meta"] = metadata
                document.extracted = _json_safe(extracted)
                session.add(document)
                await session.flush()
                return serialize_document(document, include_content=True)
            metadata["name_match"] = (
                "archive_unnamed" if not archive_names else ("document_unnamed" if not document_name else "matched")
            )
            if not archive_names:
                metadata["archive_name_source"] = "uploader_default"
            checkup_date = _as_date(metadata.get("exam_date"))
            institution = metadata.get("institution")'''
assert old in s
s = s.replace(old, new, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('name validation')
