import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\chat_servcie.py'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    'lines: list[str] = ["【健康文档（按业务日期，最新在前）】"]',
    'lines: list[str] = [\n            "【健康文档（按业务日期，最新在前）】",\n            "【分析顺序要求】先说明最近一次体检/文档的日期和结论，再按日期先后说明之前记录与变化趋势；不要只给平均值或忽略最新一次。",\n        ]',
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('ai instruction')
