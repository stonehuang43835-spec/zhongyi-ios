import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    "  const [overviewLoading, setOverviewLoading] = useState(false);",
    "  const [overviewLoading, setOverviewLoading] = useState(false);\n  const [aiOverview, setAiOverview] = useState<any | null>(null);\n  const [aiLoading, setAiLoading] = useState(false);",
    1,
)

anchor = "  const loadOverview = useCallback(async (refresh = false) => {"
helper = '''  const loadAiOverview = useCallback(async (refresh = false) => {
    if (!memberId) return;
    setAiLoading(true);
    try {
      setAiOverview(await recordsApi.getHealthOverviewAi(memberId, refresh));
    } catch {
      // AI 解读失败不影响规则概览
    } finally {
      setAiLoading(false);
    }
  }, [memberId]);

  const loadOverview = useCallback(async (refresh = false) => {'''
assert anchor in s
s = s.replace(anchor, helper, 1)

s = s.replace(
    '''      const data = await recordsApi.getHealthOverview(memberId, refresh);
      setHealthOverview(data);''',
    '''      const data = await recordsApi.getHealthOverview(memberId, refresh);
      setHealthOverview(data);
      void loadAiOverview(refresh);''',
    1,
)
s = s.replace("  }, [memberId]);\n\n  useEffect(() => {\n    void loadOverview();", "  }, [memberId, loadAiOverview]);\n\n  useEffect(() => {\n    void loadOverview();", 1)

# refresh button also refresh AI
s = s.replace(
    "onClick={() => void loadOverview(true)}",
    "onClick={() => { void loadOverview(true); void loadAiOverview(true); }}",
    1,
)

# Insert AI block after dimensions grid closing and before healthOverview && strengths columns
anchor2 = '''            {healthOverview && (
              <div className="mt-4 grid grid-cols-1 gap-3 md:grid-cols-3">'''
block = '''            {(aiOverview || aiLoading) && (
              <div className="mt-4 rounded-2xl border border-[#E7E3F2] bg-[#FAF9FF] p-4 dark:border-white/10 dark:bg-white/5">
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-semibold text-[#4B3A6B] dark:text-purple-200">AI 综合解读</span>
                    <span className="rounded-full bg-[#EDE8FB] px-2 py-0.5 text-[9px] text-[#6B4FA0]">
                      {aiLoading ? '生成中…' : aiOverview?.model || 'AI'}
                    </span>
                  </div>
                  {!aiLoading && aiOverview && (
                    <button
                      type="button"
                      onClick={() => void loadAiOverview(true)}
                      className="text-[11px] text-[#6B4FA0]"
                    >
                      重新解读
                    </button>
                  )}
                </div>
                {aiLoading && !aiOverview && (
                  <p className="mt-2 text-xs text-[#6B5A86]">正在结合档案、体检、文档和近期记录生成综合评析…</p>
                )}
                {aiOverview?.available === false && (
                  <p className="mt-2 text-xs text-[#B65A1C]">AI 解读暂不可用：{aiOverview?.error || '服务未配置'}</p>
                )}
                {aiOverview?.available && (
                  <div className="mt-2 space-y-2.5 text-[12px] leading-relaxed text-[#4B3A6B] dark:text-purple-100">
                    {aiOverview.overall && <p>{aiOverview.overall}</p>}
                    {aiOverview.body_quality && (
                      <p><span className="font-semibold">身体综合素质：</span>{aiOverview.body_quality}</p>
                    )}
                    {aiOverview.situation && (
                      <p><span className="font-semibold">当前情况与风险：</span>{aiOverview.situation}</p>
                    )}
                    {aiOverview.key_findings?.length > 0 && (
                      <div>
                        <div className="font-semibold">关键发现</div>
                        <ul className="mt-1 space-y-1">
                          {aiOverview.key_findings.map((item: string, index: number) => <li key={index}>· {item}</li>)}
                        </ul>
                      </div>
                    )}
                    {aiOverview.watch_items?.length > 0 && (
                      <div>
                        <div className="font-semibold text-[#B65A1C]">需要重点关注</div>
                        <ul className="mt-1 space-y-1">
                          {aiOverview.watch_items.map((item: string, index: number) => <li key={index}>· {item}</li>)}
                        </ul>
                      </div>
                    )}
                    {aiOverview.suggestions?.length > 0 && (
                      <div>
                        <div className="font-semibold text-[#2E6B57]">综合建议</div>
                        <ul className="mt-1 space-y-1">
                          {aiOverview.suggestions.map((item: string, index: number) => <li key={index}>· {item}</li>)}
                        </ul>
                      </div>
                    )}
                    {aiOverview.disclaimer && <p className="text-[9px] text-[#9A93AB]">{aiOverview.disclaimer}</p>}
                  </div>
                )}
              </div>
            )}

            {healthOverview && (
              <div className="mt-4 grid grid-cols-1 gap-3 md:grid-cols-3">'''
assert anchor2 in s
s = s.replace(anchor2, block, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('pc ai ui')
