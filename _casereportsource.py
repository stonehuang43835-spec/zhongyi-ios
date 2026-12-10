import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\knowledge_harvest\sources.py'
s = io.open(p, encoding='utf-8').read()

# Add case report source after pubmed_recent spec block
anchor = '''    "clinicaltrials_gov": SourceSpec('''
new_spec = '''    "pubmed_case_reports": SourceSpec(
        source_id="pubmed_case_reports",
        name="PubMed 病例报告/医案（B 级）",
        kind="api",
        url="https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi",
        license="PubMed/NLM (metadata+abstract, attribution)",
        license_risk="medium",
        risk_level="medium",
        auto_apply=False,
        language="en",
        content_type="case_report",
    ),
    "clinicaltrials_gov": SourceSpec('''
assert anchor in s
s = s.replace(anchor, new_spec, 1)

# parse_pubmed_summary source parameter
s = s.replace(
    '''def parse_pubmed_summary(payload: dict) -> list[HarvestItem]:
    """esummary JSON -> HarvestItem（标题/期刊/日期/作者/摘要链接）。"""
    spec = SOURCES["pubmed_recent"]''',
    '''def parse_pubmed_summary(payload: dict, source_id: str = "pubmed_recent") -> list[HarvestItem]:
    """esummary JSON -> HarvestItem（标题/期刊/日期/作者/摘要链接）。"""
    spec = SOURCES[source_id]''',
    1,
)

# Fetch branch for case reports (copy PubMed with separate term)
anchor2 = '''        if source_id == "clinicaltrials_gov":'''
new_branch = '''        if source_id == "pubmed_case_reports":
            term = os.getenv(
                "HARVEST_PUBMED_CASE_TERM",
                '("case reports"[Publication Type]) AND '
                '(traditional chinese medicine OR acupuncture OR rehabilitation OR '
                'hypertension OR diabetes OR "health preservation")')
            search = await _get(client, PUBMED_BASE + "/esearch.fcgi", params={
                "db": "pubmed", "term": term,
                "retmax": str(max(1, min(int(max_items or 50), 100))),
                "retmode": "json", "sort": "date",
            }, expected="json")
            pmids = parse_pubmed_search(search)[:max_items]
            if not pmids:
                return []
            summary = await _get(client, PUBMED_BASE + "/esummary.fcgi", params={
                "db": "pubmed", "id": ",".join(pmids), "retmode": "json",
            }, expected="json")
            return parse_pubmed_summary(summary, source_id="pubmed_case_reports")[:max_items]
        if source_id == "clinicaltrials_gov":'''
assert anchor2 in s
s = s.replace(anchor2, new_branch, 1)

# Broaden regular PubMed query to wellness/prevention/中医
s = s.replace(
    '''                '(hypertension OR diabetes OR "coronary heart disease") AND (treatment OR guideline)')''',
    '''                '(hypertension OR diabetes OR "coronary heart disease" OR '
                '"traditional chinese medicine" OR acupuncture OR rehabilitation OR '
                '"health preservation") AND (treatment OR guideline OR review OR '
                '"randomized controlled trial")')''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('case report source')
