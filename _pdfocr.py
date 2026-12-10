import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

# PDF fallback to rendered-page OCR
old = '''            if not text:
                raise RecordsValidationError(
                    "PDF 没有可提取的文字（可能是扫描件）；请上传图片或文本版本"
                )
            return text, "pdf"'''
new = '''            if not text:
                text = await self._ocr_pdf_pages(data)
                if not text:
                    raise RecordsValidationError(
                        "PDF 没有可提取的文字，OCR 也未识别出内容；请上传清晰图片或文本版本"
                    )
                return text, "pdf-vision"
            return text, "pdf"'''
assert old in s
s = s.replace(old, new, 1)

# Insert OCR PDF method before _ocr_image
anchor = '''    async def _ocr_image(self, data: bytes, mime_type: str) -> str:'''
method = '''    async def _ocr_pdf_pages(self, data: bytes, max_pages: int = 10) -> str:
        """扫描版 PDF：用 PyMuPDF 渲染页面后走多模态 OCR。"""
        try:
            import fitz  # PyMuPDF
        except Exception as exc:  # pragma: no cover
            raise RecordsValidationError(
                "扫描版 PDF 需要 OCR 组件（PyMuPDF），请上传图片或文本版本"
            ) from exc
        try:
            document = fitz.open(stream=data, filetype="pdf")
        except Exception as exc:
            raise RecordsValidationError(f"PDF 打开失败：{exc}") from exc
        pages = []
        try:
            page_count = min(len(document), max_pages)
            for index in range(page_count):
                page = document.load_page(index)
                pixmap = page.get_pixmap(dpi=140, colorspace=fitz.csRGB, alpha=False)
                png = pixmap.tobytes("png")
                try:
                    page_text = await self._ocr_image(png, "image/png")
                except Exception as exc:  # noqa: BLE001 - 单页失败继续其它页
                    logger.warning("[records] PDF 第 %s 页 OCR 失败: %s", index + 1, exc)
                    continue
                if page_text.strip():
                    pages.append(page_text.strip())
                if sum(len(item) for item in pages) > 30000:
                    break
        finally:
            document.close()
        text = "\\n\\n".join(pages).strip()
        if len(document.page_count if hasattr(document, "page_count") else []) if False else False:
            pass
        return text[:30000]

    async def _ocr_image(self, data: bytes, mime_type: str) -> str:'''
assert anchor in s
s = s.replace(anchor, method, 1)

# Retry OCR once inside _ocr_image
old = '''        response = await llm.ainvoke(
            [
                SystemMessage(
                    content=(
                        "你是医疗文档 OCR 助手。请把图片中的全部文字按自然顺序逐行转写为纯文本，"
                        "保留化验单/体检表的“项目 数值 单位 参考范围”结构；不要解释、不要总结、"
                        "不要编造图片中不存在的内容。"
                    )
                ),
                HumanMessage(
                    content=[
                        {"type": "image_url", "image_url": {"url": data_url}},
                        {"type": "text", "text": "请转写这张医疗文档图片中的文字。"},
                    ]
                ),
            ]
        )'''
new = '''        messages = [
            SystemMessage(
                content=(
                    "你是医疗文档 OCR 助手。请把图片中的全部文字按自然顺序逐行转写为纯文本，"
                    "保留化验单/体检表的“项目 数值 单位 参考范围”结构；不要解释、不要总结、"
                    "不要编造图片中不存在的内容。"
                )
            ),
            HumanMessage(
                content=[
                    {"type": "image_url", "image_url": {"url": data_url}},
                    {"type": "text", "text": "请转写这张医疗文档图片中的文字。"},
                ]
            ),
        ]
        response = None
        last_error = None
        for attempt in range(2):
            try:
                response = await llm.ainvoke(messages)
                break
            except Exception as exc:  # noqa: BLE001 - OCR 网络/模型抖动重试一次
                last_error = exc
                if attempt == 0:
                    await asyncio.sleep(1.5)
        if response is None:
            raise RecordsValidationError(f"OCR 调用失败：{last_error}")'''
assert old in s
s = s.replace(old, new, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('pdf ocr')
