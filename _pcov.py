import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()

# state
s = s.replace(
    "  const [pendingCount, setPendingCount] = useState(0);",
    "  const [pendingCount, setPendingCount] = useState(0);\n  const [healthOverview, setHealthOverview] = useState<any | null>(null);\n  const [overviewLoading, setOverviewLoading] = useState(false);",
    1,
)

# load helper before reload
anchor = "  const reload = useCallback(async () => {"
helper = '''  const loadOverview = useCallback(async (refresh = false) => {
    if (!memberId) return;
    setOverviewLoading(true);
    try {
      const data = await recordsApi.getHealthOverview(memberId, refresh);
      setHealthOverview(data);
    } catch {
      // 概览失败不影响档案主体
    } finally {
      setOverviewLoading(false);
    }
  }, [memberId]);

  useEffect(() => {
    void loadOverview();
  }, [loadOverview]);

  const reload = useCallback(async () => {'''
assert anchor in s
s = s.replace(anchor, helper, 1)

# reload overview after dossier reload
s = s.replace(
    "      setDossier(data);\n      setPendingCount((previous) => (data.pendingUpdateCount ? data.pendingUpdateCount : previous));\n      setError('');",
    "      setDossier(data);\n      setPendingCount((previous) => (data.pendingUpdateCount ? data.pendingUpdateCount : previous));\n      setError('');\n      void loadOverview(true);",
    1,
)

# insert overview card after overview stats grid opening
anchor2 = '''          {/* 概览统计 */}
          <div className="grid grid-cols-2 gap-2.5 md:grid-cols-3 xl:grid-cols-6">'''
card = '''          {/* 医学/康养综合概览 */}
          <section className="rounded-3xl border border-[#E2ECE3] bg-white p-5 dark:border-white/10 dark:bg-white/5">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="flex items-center gap-4">
                <div
                  className={
                    'flex h-20 w-20 flex-col items-center justify-center rounded-full border-4 ' +
                    (healthOverview?.tone === 'danger'
                      ? 'border-red-300 bg-red-50 text-red-700'
                      : healthOverview?.tone === 'warn'
                        ? 'border-amber-300 bg-amber-50 text-amber-700'
                        : 'border-[#BFDCC6] bg-[#EFF7EC] text-[#2E6B57]')
                  }
                >
                  <span className="text-2xl font-bold">{healthOverview?.score ?? '--'}</span>
                  <span className="text-[9px]">综合评分</span>
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <h2 className="font-serif-sc text-lg font-semibold text-[#14211C] dark:text-zinc-100">健康档案综合概览</h2>
                    {healthOverview?.label && (
                      <span className="rounded-full bg-[#EFF7EC] px-2 py-0.5 text-[10px] font-semibold text-[#2E6B57]">
                        {healthOverview.label}
                      </span>
                    )}
                  </div>
                  <p className="mt-1 max-w-2xl text-xs leading-relaxed text-[#52665B] dark:text-gray-300">
                    {healthOverview?.summary || (overviewLoading ? '正在根据档案、体检、文档和日常记录生成概览…' : '暂无足够数据生成概览。')}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => void loadOverview(true)}
                disabled={overviewLoading}
                className="rounded-full border border-[#DCE8DE] px-3 py-1.5 text-[11px] text-[#2E6B57] disabled:opacity-50"
              >
                {overviewLoading ? '分析中…' : '刷新分析'}
              </button>
            </div>

            {healthOverview?.dimensions?.length > 0 && (
              <div className="mt-4 grid grid-cols-1 gap-2 sm:grid-cols-2 xl:grid-cols-5">
                {healthOverview.dimensions.map((dimension: any) => (
                  <div key={dimension.key} className="rounded-2xl bg-[#F8FBF4] p-3 dark:bg-white/5">
                    <div className="flex items-center justify-between text-[11px] font-semibold text-[#3F5147] dark:text-gray-200">
                      <span>{dimension.label}</span>
                      <span>{dimension.score}</span>
                    </div>
                    <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-[#E2ECE3] dark:bg-white/10">
                      <div className="h-full rounded-full bg-[#2E6B57]" style={{ width: `${Math.max(0, Math.min(100, dimension.score))}%` }} />
                    </div>
                    <div className="mt-1.5 text-[9px] leading-relaxed text-[#7B8D82]">{dimension.detail}</div>
                  </div>
                ))}
              </div>
            )}

            {healthOverview && (
              <div className="mt-4 grid grid-cols-1 gap-3 md:grid-cols-3">
                <div className="rounded-2xl bg-[#F1F8F2] p-3 dark:bg-emerald-500/10">
                  <div className="text-[10px] font-bold uppercase tracking-wide text-[#2E6B57]">优势</div>
                  <ul className="mt-1.5 space-y-1 text-[11px] leading-relaxed text-[#3F5147] dark:text-gray-200">
                    {(healthOverview.strengths || []).map((item: string, index: number) => <li key={index}>· {item}</li>)}
                  </ul>
                </div>
                <div className="rounded-2xl bg-[#FFF8F1] p-3 dark:bg-amber-500/10">
                  <div className="text-[10px] font-bold uppercase tracking-wide text-[#B65A1C]">短板 / 风险</div>
                  <ul className="mt-1.5 space-y-1 text-[11px] leading-relaxed text-[#6B4A2E] dark:text-amber-100">
                    {(healthOverview.weaknesses || []).map((item: string, index: number) => <li key={index}>· {item}</li>)}
                  </ul>
                </div>
                <div className="rounded-2xl bg-[#F5F2FF] p-3 dark:bg-purple-500/10">
                  <div className="text-[10px] font-bold uppercase tracking-wide text-[#6B4FA0]">康养建议</div>
                  <ul className="mt-1.5 space-y-1 text-[11px] leading-relaxed text-[#4B3A6B] dark:text-purple-100">
                    {(healthOverview.recommendations || []).map((item: string, index: number) => <li key={index}>· {item}</li>)}
                  </ul>
                </div>
              </div>
            )}
            {healthOverview?.disclaimer && (
              <p className="mt-3 text-[9px] text-[#9AA99F]">{healthOverview.disclaimer}</p>
            )}
          </section>

          {/* 概览统计 */}
          <div className="grid grid-cols-2 gap-2.5 md:grid-cols-3 xl:grid-cols-6">'''
assert anchor2 in s
s = s.replace(anchor2, card, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('pc overview ui')
