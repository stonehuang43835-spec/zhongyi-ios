import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

# Add rule-based name guesser before _extract_document_metadata
anchor = '''    async def _extract_document_metadata(
        self, text: str, title: str, doc_type: str
    ) -> Dict[str, Any]:'''
helper = '''    @staticmethod
    def _guess_patient_name(text: str) -> Optional[str]:
        """规则兜底：从“姓名/受检者/患者姓名”等标签后提取中文姓名。"""
        if not text:
            return None
        patterns = [
            r"(?:受检者姓名|患者姓名|病人姓名|客户姓名|姓名|受检者|受检人|就诊人)[\\s:：]*([\\u4e00-\\u9fa5·]{2,20})",
        ]
        for pattern in patterns:
            match = re.search(pattern, text)
            if match:
                name = match.group(1).strip()
                name = re.sub(r"(性别|年龄|日期|检查|报告|科室|门诊|住院).*$", "", name)
                if len(name) >= 2:
                    return name[:20]
        return None

    async def _extract_document_metadata(
        self, text: str, title: str, doc_type: str
    ) -> Dict[str, Any]:'''
assert anchor in s
s = s.replace(anchor, helper, 1)

# Use rule fallback in metadata defaults and after AI parse
s = s.replace(
    '''            "patient_name": None,
            "name_match": None,
            "source": "rule",''',
    '''            "patient_name": self._guess_patient_name(text),
            "name_match": None,
            "source": "rule",''',
    1,
)
s = s.replace(
    '''                patient_name = str(data.get("patient_name") or "").strip()
                if patient_name:
                    metadata["patient_name"] = patient_name[:80]''',
    '''                patient_name = str(data.get("patient_name") or "").strip()
                if patient_name:
                    metadata["patient_name"] = patient_name[:80]
                if not metadata.get("patient_name"):
                    metadata["patient_name"] = self._guess_patient_name(text)''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('rule name fallback')
