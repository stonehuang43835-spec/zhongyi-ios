import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

# Add validation helper after _person_names_match
anchor = '''def serialize_document(document: HealthDocument, include_content: bool = False) -> dict:'''
helper = '''def _sanitize_patient_name(value: Any) -> str:
    """过滤 OCR/表单里的伪姓名（病历号、科室、日期等），只接受真实人名形态。"""
    text = str(value or "").strip()
    text = re.sub(r"[\\s:：,，;；.。\\-—_()（）\\[\\]【】]", "", text)
    if not text or len(text) < 2 or len(text) > 20:
        return ""
    bad = (
        "病历号", "住院号", "门诊号", "编号", "床号", "科室", "医院", "日期",
        "报告", "检查", "性别", "年龄", "出生", "身份证", "电话", "地址", "科别",
        "病案", "就诊", "样本", "条码", "ID", "id", "No", "NO",
    )
    if any(item in text for item in bad):
        return ""
    if re.search(r"\\d", text):
        return ""
    return text


def serialize_document(document: HealthDocument, include_content: bool = False) -> dict:'''
assert anchor in s
s = s.replace(anchor, helper, 1)

# Sanitize rule fallback result
s = s.replace(
    '''                if len(name) >= 2:
                    return name[:20]
        return None''',
    '''                name = _sanitize_patient_name(name)
                if name:
                    return name[:20]
        return None''',
    1,
)

# Sanitize AI/rule patient name before validation
s = s.replace(
    '''            document_name = str(metadata.get("patient_name") or "").strip()
            if document_name and archive_names and not _person_names_match(document_name, archive_names):''',
    '''            document_name = _sanitize_patient_name(metadata.get("patient_name"))
            metadata["patient_name"] = document_name or None
            if document_name and archive_names and not _person_names_match(document_name, archive_names):''',
    1,
)

# Sanitize when AI returns name
s = s.replace(
    '''                if patient_name:
                    metadata["patient_name"] = patient_name[:80]
                if not metadata.get("patient_name"):
                    metadata["patient_name"] = self._guess_patient_name(text)''',
    '''                patient_name = _sanitize_patient_name(patient_name)
                if patient_name:
                    metadata["patient_name"] = patient_name[:80]
                if not metadata.get("patient_name"):
                    metadata["patient_name"] = self._guess_patient_name(text)''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('sanitize names')
