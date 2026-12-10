import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

anchor = '''    async def update_profile(
        self, account_id: Any, member_id: Any, payload: dict
    ) -> dict:'''
method = '''    async def get_health_overview_ai(
        self, account_id: Any, member_id: Any, refresh: bool = False
    ) -> dict:
        """在规则概览基础上生成 AI 综合解读；失败时返回 available=false，不影响规则概览。"""
        record = await self.get_full_record(account_id, member_id, include_document_content=False)
        base = await self.get_health_overview(account_id, member_id, refresh=False)
        member = record.get("member") or {}
        profile = record.get("profile") or {}
        basic = profile.get("basic_info") if isinstance(profile.get("basic_info"), dict) else {}
        checkups = record.get("checkups") or []
        documents = record.get("documents") or []
        events = record.get("events") or []
        member_name = str(member.get("name") or basic.get("name") or "当前成员")
        checkup_lines = []
        for checkup in checkups[:5]:
            abnormal = [
                f"{item.get('item_name')}={item.get('value_num', item.get('value_text'))}{item.get('unit') or ''}"
                for item in (checkup.get("items") or []) if item.get("abnormal")
            ]
            checkup_lines.append(
                f"{str(checkup.get('checkup_date') or '')[:10]} {checkup.get('institution') or ''} "
                f"异常: {('、'.join(abnormal) if abnormal else '无')}"
            )
        document_lines = [
            f"{str(doc.get('document_date') or doc.get('exam_date') or doc.get('created_at') or '')[:10]} "
            f"{doc.get('title') or doc.get('file_name') or '文档'} 状态={doc.get('status')}"
            for doc in documents[:8]
        ]
        event_lines = [
            f"{str(event.get('event_time') or '')[:10]} {event.get('title') or ''}：{str(event.get('summary') or '')[:120]}"
            for event in events[:15]
        ]
        prompt = {
            "成员": {
                "姓名": member_name,
                "性别": member.get("gender") or basic.get("gender"),
                "出生日期": member.get("birth_date") or basic.get("birth_date"),
                "身高": basic.get("height_cm"),
                "体重": basic.get("weight_kg"),
                "体质": profile.get("constitution"),
                "过敏": profile.get("allergies"),
                "用药": profile.get("medications"),
                "既往史": profile.get("past_history"),
                "家族史": profile.get("family_history"),
                "生活方式": profile.get("lifestyle"),
            },
            "规则概览": {
                "综合分": base.get("score"),
                "等级": base.get("label"),
                "维度": base.get("dimensions"),
                "短板": base.get("weaknesses"),
                "建议": base.get("recommendations"),
                "异常指标": base.get("abnormal_items"),
            },
            "体检记录": checkup_lines,
            "健康文档": document_lines,
            "近期事件": event_lines,
        }
        system_prompt = (
            "你是中医康养档案综合分析助手。请只依据用户提供的档案、体检、文档和事件，"
            "从医学与康养角度做综合评析。禁止编造数据，禁止做疾病诊断或开具处方，"
            "不要使用‘确诊/患某某病/必须服用某药’等表述。输出严格 JSON，字段："
            "overall（2-4句总体评价，含最新记录日期和数据局限）、"
            "body_quality（对身体素质、体质倾向、脏腑状态的评析，2-4句）、"
            "situation（当前主要健康情况和风险点，2-4句）、"
            "key_findings（3-5条关键发现，每条引用具体记录或指标）、"
            "suggestions（3-5条可执行的康养/复查/生活方式建议）、"
            "watch_items（2-4条需要关注或尽快复核的事项）。"
            "如果数据不足，要直接说明‘当前记录不足’，不要猜测。"
        )
        cache_key = f"{member_id}:{base.get('generated_at')}:{base.get('score')}"
        now_ts = datetime.now().timestamp()
        cached = _AI_OVERVIEW_CACHE.get(str(member_id))
        if not refresh and cached and now_ts - cached[0] < 1800 and cached[1] == cache_key:
            return cached[2]
        try:
            from langchain_core.messages import HumanMessage, SystemMessage
            from langchain_openai import ChatOpenAI

            api_key = os.getenv("OPENAI_API_KEY") or os.getenv("LLM_DEFAULT_API_KEY")
            base_url = os.getenv("OPENAI_BASE_URL") or os.getenv("LLM_DEFAULT_BASE_URL")
            model_name = os.getenv("AI_OVERVIEW_MODEL") or "deepseek-v4-flash"
            if not api_key or not base_url:
                return {"available": False, "error": "AI 综合分析服务未配置", "generated_at": datetime.now().isoformat()}
            llm = ChatOpenAI(model=model_name, api_key=api_key, base_url=base_url,
                             temperature=0.2, timeout=60, max_retries=1)
            response = await llm.ainvoke([
                SystemMessage(content=system_prompt),
                HumanMessage(content=json.dumps(prompt, ensure_ascii=False, default=str)),
            ])
            raw = getattr(response, "content", "") or ""
            if isinstance(raw, list):
                raw = "".join(str(part.get("text") or "") for part in raw if isinstance(part, dict))
            raw = str(raw).strip()
            raw = re.sub(r"^```(?:json)?\\s*|\\s*```$", "", raw, flags=re.IGNORECASE)
            match = re.search(r"\\{.*\\}", raw, re.DOTALL)
            if not match:
                raise ValueError("AI 未返回 JSON")
            data = json.loads(match.group(0))
            result = {
                "available": True,
                "model": model_name,
                "generated_at": datetime.now().isoformat(),
                "overall": str(data.get("overall") or "").strip()[:1200],
                "body_quality": str(data.get("body_quality") or "").strip()[:1200],
                "situation": str(data.get("situation") or "").strip()[:1200],
                "key_findings": [str(item)[:300] for item in (data.get("key_findings") or [])][:6],
                "suggestions": [str(item)[:400] for item in (data.get("suggestions") or [])][:6],
                "watch_items": [str(item)[:300] for item in (data.get("watch_items") or [])][:5],
                "disclaimer": "AI 综合解读仅基于已记录档案和检查资料，用于康养参考，不替代医生诊断。",
            }
            _AI_OVERVIEW_CACHE[str(member_id)] = (now_ts, cache_key, result)
            return result
        except Exception as exc:  # noqa: BLE001 - AI 失败不阻塞规则概览
            logger.warning("[records] AI 综合解读失败: %s", exc)
            return {"available": False, "error": str(exc)[:200], "generated_at": datetime.now().isoformat()}

    async def update_profile(
        self, account_id: Any, member_id: Any, payload: dict
    ) -> dict:'''
assert anchor in s
s = s.replace(anchor, method, 1)

# cache global near logger
s = s.replace('logger = get_logger("records_service")', 'logger = get_logger("records_service")\n_AI_OVERVIEW_CACHE: Dict[str, Tuple[float, str, dict]] = {}', 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('AI overview service')
