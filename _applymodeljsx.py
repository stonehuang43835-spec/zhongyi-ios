import io, json, re

# Generate modelTextExtra.ts
data = json.load(open(r'D:\DSH\zhongyi\_model_jsx_all.json', encoding='utf-8'))
lines = ["import type { LanguageCode } from './index';", '', 'type Dict = Record<string, string>;', '', 'export const MODEL_EXTRA: Record<string, Dict> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';', '']
io.open(r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\modelTextExtra.ts', 'w', encoding='utf-8', newline='').write('\n'.join(lines))

# Update tm fallback
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\modelText.ts'
s = io.open(p, encoding='utf-8').read()
s = s.replace("import { currentLanguage } from './index';", "import { currentLanguage } from './index';\nimport { MODEL_EXTRA } from './modelTextExtra';", 1)
s = s.replace("  return (dict && dict[text]) || text;", "  return (dict && dict[text]) || (MODEL_EXTRA[lang] && MODEL_EXTRA[lang][text]) || text;", 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# Fix double tm and wrap JSX text
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Public\PublicModelManagementPage.tsx'
s = io.open(p, encoding='utf-8').read()
s = re.sub(r'tm\(tm\("([^"]*)"\)\)', r'tm("\1")', s)
targets = json.load(open(r'D:\DSH\zhongyi\_model_jsx.json', encoding='utf-8'))
for text in targets:
    escaped = re.escape(text)
    s = re.sub(r'>(\s*)' + escaped + r'(\s*)<',
               lambda m: '>' + m.group(1) + '{tm("' + text.replace('"', '\\"') + '")}' + m.group(2) + '<', s)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('model page i18n applied')
