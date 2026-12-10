import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

# Add fingerprint helper near _AI_OVERVIEW_CACHE
s = s.replace(
    '_AI_OVERVIEW_CACHE: Dict[str, Tuple[float, str, dict]] = {}',
    '''_AI_OVERVIEW_CACHE: Dict[str, Tuple[float, str, dict]] = {}


def _overview_data_version(record: dict) -> str:
    """档案指纹：记录数量/版本变化即触发 AI 概览重新生成。"""
    profile = record.get("profile") or {}
    checkups = record.get("checkups") or []
    documents = record.get("documents") or []
    events = record.get("events") or []
    updated = str(profile.get("updated_at") or "")
    latest_doc = max((str(d.get("updated_at") or d.get("created_at") or "") for d in documents), default="")
    latest_checkup = max((str(c.get("created_at") or c.get("checkup_date") or "") for c in checkups), default="")
    return (
        f"profile={profile.get('version')}|{updated}|checkups={len(checkups)}|{latest_checkup}|"
        f"docs={len(documents)}|{latest_doc}|events={len(events)}"
    )''',
    1,
)

# Insert snapshot lookup after base computed
old = '''        cache_key = (
            f"{member_id}:{profile.get('version')}:{len(checkups)}:{len(documents)}:"
            f"{len(events)}:{base.get('score')}:{profile.get('updated_at')}"
        )
        now_ts = datetime.now().timestamp()
        cached = _AI_OVERVIEW_CACHE.get(str(member_id))
        if not refresh and cached and now_ts - cached[0] < 1800 and cached[1] == cache_key:
            return cached[2]'''
new = '''        data_version = _overview_data_version(record)
        if not refresh:
            try:
                async with async_db_manager.get_session() as session:
                    snapshot = await session.get(HealthOverviewSnapshot, to_uuid(member_id, "member_id"))
                    if (snapshot is not None and snapshot.data_version == data_version
                            and snapshot.payload and (datetime.now() - snapshot.generated_at) < timedelta(hours=30)):
                        return snapshot.payload
            except Exception as exc:  # noqa: BLE001 - 快照读取失败继续实时生成
                logger.warning("[records] AI 概览快照读取失败: %s", exc)
        cache_key = f"{member_id}:{data_version}"
        now_ts = datetime.now().timestamp()
        cached = _AI_OVERVIEW_CACHE.get(str(member_id))
        if not refresh and cached and now_ts - cached[0] < 1800 and cached[1] == cache_key:
            return cached[2]'''
assert old in s
s = s.replace(old, new, 1)

# Save snapshot on success
old = '''            _AI_OVERVIEW_CACHE[str(member_id)] = (now_ts, cache_key, result)
            return result'''
new = '''            _AI_OVERVIEW_CACHE[str(member_id)] = (now_ts, cache_key, result)
            try:
                async with async_db_manager.get_session() as session:
                    member_uuid = to_uuid(member_id, "member_id")
                    snapshot = await session.get(HealthOverviewSnapshot, member_uuid)
                    if snapshot is None:
                        snapshot = HealthOverviewSnapshot(member_id=member_uuid)
                    snapshot.data_version = data_version
                    snapshot.score = int(base.get("score") or 0)
                    snapshot.payload = _json_safe(result)
                    snapshot.generated_at = datetime.now()
                    session.add(snapshot)
                    await session.commit()
            except Exception as exc:  # noqa: BLE001 - 快照写失败不阻塞返回
                logger.warning("[records] AI 概览快照保存失败: %s", exc)
            return result'''
assert old in s
s = s.replace(old, new, 1)

# Add invalidation helper and public refresh method after get_health_overview_ai
anchor = '''    async def update_profile(
        self, account_id: Any, member_id: Any, payload: dict
    ) -> dict:'''
method = '''    async def invalidate_health_overview(self, member_id: Any) -> None:
        """档案有新记录时删除 AI 概览快照，下次打开自动重新分析。"""
        try:
            async with async_db_manager.get_session() as session:
                snapshot = await session.get(HealthOverviewSnapshot, to_uuid(member_id, "member_id"))
                if snapshot is not None:
                    await session.delete(snapshot)
                    await session.commit()
        except Exception as exc:  # noqa: BLE001 - 失效失败不阻塞写入
            logger.info("[records] AI 概览快照失效失败: %s", exc)

    async def refresh_health_overview_ai_internal(self, member_id: Any, owner_account_id: Any) -> dict:
        """供每日 Celery 任务预生成快照，不要求登录态。"""
        return await self.get_health_overview_ai(owner_account_id, member_id, refresh=True)

    async def update_profile(
        self, account_id: Any, member_id: Any, payload: dict
    ) -> dict:'''
assert anchor in s
s = s.replace(anchor, method, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('snapshot service')
