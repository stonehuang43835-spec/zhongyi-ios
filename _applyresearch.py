import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\knowledge_harvest\apply.py'
s = io.open(p, encoding='utf-8').read()

# Add research topic apply before apply_item
anchor = '''async def apply_item(item: Any) -> dict:'''
method = '''async def _apply_research_topic(item: Any) -> tuple[str, str, dict, str]:
    """B 级文献/试验/健康主题审核通过后 -> health_topics（只存标题/摘要/链接/引用）。"""
    from app.src.knowledge_harvest.pipeline import content_fingerprint

    version = (content_fingerprint(item) or "")[:16] or "v1"
    source = str(getattr(item, "source", "") or "research")
    labels = {
        "pubmed_recent": ("研究文献", "研究"),
        "pubmed_case_reports": ("病例报告", "case_report"),
        "clinicaltrials_gov": ("临床试验", "trial"),
        "medlineplus_whatsnew": ("健康主题", "topic"),
    }
    category, topic_type = labels.get(source, ("研究文献", "research"))
    async with async_db_manager.get_session() as session:
        existing = None
        if item.url:
            existing = (await session.exec(
                select(HealthTopic).where(HealthTopic.source == source, HealthTopic.url == item.url)
            )).first()
        if existing is not None:
            return "health_topics", str(existing.id), {
                "target": "health_topics", "pk": str(existing.id), "created": False,
                "old": {}, "applied_version": version, "vector_point_ids": [],
            }, version
        row = HealthTopic(
            id=uuid4(),
            title=(item.title or "医学文献")[:400],
            category=category,
            topic_type=topic_type,
            summary=_text(item.summary),
            content=_text(item.summary),
            url=item.url or None,
            language=item.language or "en",
            source=source[:40],
            related_terms={
                "harvest": True,
                "batch_id": getattr(item, "batch_id", None),
                "citations": getattr(item, "citations", []) or [],
                "risk_level": getattr(item, "risk_level", "medium"),
                "review": "ai_auto_b",
            },
            content_hash=item.dedup_hash or None,
            created_at=datetime.now(),
        )
        session.add(row)
        await session.commit()
        await session.refresh(row)
        return "health_topics", str(row.id), {
            "target": "health_topics", "pk": str(row.id), "created": True,
            "old": {}, "applied_version": version, "vector_point_ids": [],
        }, version


async def apply_item(item: Any) -> dict:'''
assert anchor in s
s = s.replace(anchor, method, 1)

s = s.replace(
    '''        elif item.source in ("natcm_policies", "pubmed_recent", "clinicaltrials_gov",
                             "medlineplus_whatsnew"):
            result.update(status="review_only", applied_target="review_only",
                          applied_id=None, applied_version="v1")''',
    '''        elif item.source in ("pubmed_recent", "pubmed_case_reports",
                             "clinicaltrials_gov", "medlineplus_whatsnew"):
            target, applied_id, rollback, version = await _apply_research_topic(item)
            result.update(status="applied", applied_target=target, applied_id=applied_id,
                          rollback_payload=rollback, applied_version=version)
        elif item.source == "natcm_policies":
            result.update(status="review_only", applied_target="review_only",
                          applied_id=None, applied_version="v1")''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('apply research topics')
