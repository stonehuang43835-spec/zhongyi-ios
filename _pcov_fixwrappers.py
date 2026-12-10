import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()

# Fix JSX text replacements by wrapping in braces
for key in ['ov.scoreUnit', 'ov.title', 'ov.aiTitle', 'ov.aiRedo', 'ov.aiLoading', 'ov.aiUnavailable',
            'ov.aiBody', 'ov.aiSituation', 'ov.aiFindings', 'ov.aiWatch', 'ov.aiAdvice',
            'ov.strengths', 'ov.weaknesses', 'ov.advice']:
    token = "t('" + key + "')"
    # If already directly inside braces, skip; otherwise wrap any raw occurrence.
    s = s.replace('>' + token + '<', '>{' + token + '}<')
    s = s.replace('>' + token + '{', '>{' + token + '}{')
    s = s.replace('>{' + token + '}</span>', '>{' + token + '}</span>')

# Ternary / expressions
s = s.replace("(overviewLoading ? 't('ov.analyzing')' : 't('ov.empty')')",
              "(overviewLoading ? t('ov.analyzing') : t('ov.empty'))")
s = s.replace("{overviewLoading ? '分析中…' : 't('ov.refresh')'}", "{overviewLoading ? '…' : t('ov.refresh')}")

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('fix jsx t wrappers')
