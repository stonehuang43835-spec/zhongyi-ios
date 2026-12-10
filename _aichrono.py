import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\chat_servcie.py'
s = io.open(p, encoding='utf-8').read()

old = '''    @staticmethod
    def _format_document_context(record: Optional[dict]) -> str:
        """最近上传文档的 OCR/全文，作为体检表之外的补充档案上下文。"""
        documents = (record or {}).get("documents") or []
        lines: list[str] = []
        for document in documents[:2]:
            raw_text = document.get("raw_text") or ""
            if not raw_text:
                continue
            lines.append(
                f"【上传文档】{document.get('title') or document.get('file_name') or '文档'}\\n"
                + str(raw_text)[:12000]
            )
        return "\\n\\n".join(lines)[:18000]'''
new = '''    @staticmethod
    def _format_document_context(record: Optional[dict]) -> str:
        """最近上传文档的 OCR/全文，按业务日期从新到旧注入。"""
        documents = list((record or {}).get("documents") or [])
        documents.sort(
            key=lambda document: (
                str(document.get("document_date") or document.get("exam_date") or document.get("created_at") or "")[:10],
                str(document.get("created_at") or ""),
            ),
            reverse=True,
        )
        lines: list[str] = ["【健康文档（按业务日期，最新在前）】"]
        for document in documents[:5]:
            raw_text = document.get("raw_text") or ""
            date = str(document.get("document_date") or document.get("exam_date") or document.get("created_at") or "")[:10]
            title = document.get("title") or document.get("file_name") or "文档"
            lines.append(f"{date or '日期未明确'} · {title}")
            if raw_text:
                lines.append(str(raw_text)[:12000])
        return "\\n".join(lines)[:24000]'''
assert old in s
s = s.replace(old, new, 1)

# Sort checkups latest first in context
old = '''        checkups = (record or {}).get("checkups") or []
        if not checkups:
            return ""
        lines: list[str] = []
        used = 0
        for checkup in checkups[:2]:'''
new = '''        checkups = list((record or {}).get("checkups") or [])
        if not checkups:
            return ""
        checkups.sort(key=lambda item: str(item.get("checkup_date") or ""), reverse=True)
        lines: list[str] = []
        used = 0
        for checkup in checkups[:3]:'''
assert old in s
s = s.replace(old, new, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('AI chronological context')
