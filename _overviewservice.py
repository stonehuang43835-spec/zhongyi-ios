import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\service\records_service.py'
s = io.open(p, encoding='utf-8').read()

anchor = '''    async def update_profile(
        self, account_id: Any, member_id: Any, payload: dict
    ) -> dict:'''
method = '''    async def get_health_overview(
        self, account_id: Any, member_id: Any, refresh: bool = False
    ) -> dict:
        """档案概览：从档案、体检、文档、时间线生成可解释的评分与建议。

        规则计算，不调用大模型，保证每次打开都有稳定结果；数据变化后重新计算。
        """
        record = await self.get_full_record(account_id, member_id, include_document_content=False)
        member = record.get("member") or {}
        profile = record.get("profile") or {}
        checkups = record.get("checkups") or []
        documents = record.get("documents") or []
        events = record.get("events") or []
        basic = profile.get("basic_info") or {}
        member_name = str(member.get("name") or basic.get("name") or basic.get("display_name") or "当前成员")
        now = datetime.now()

        # 1. 档案完整度
        sections = {
            "basic_info": bool(basic.get("gender") and basic.get("birth_date")),
            "height_weight": bool(basic.get("height_cm") and basic.get("weight_kg")),
            "allergies": bool(profile.get("allergies")),
            "medications": bool(profile.get("medications")),
            "past_history": bool(profile.get("past_history")),
            "family_history": bool(profile.get("family_history")),
            "surgeries": bool(profile.get("surgeries")),
            "vaccinations": bool(profile.get("vaccinations")),
            "lifestyle": bool(profile.get("lifestyle")),
            "constitution": bool(profile.get("constitution")),
        }
        completeness = round(sum(1 for value in sections.values() if value) * 100 / len(sections))

        # 2. 体检指标风险
        abnormal_items = []
        total_items = 0
        latest_checkup_date = None
        for checkup in checkups:
            checkup_date = _as_date(checkup.get("checkup_date"))
            if checkup_date and (latest_checkup_date is None or checkup_date > latest_checkup_date):
                latest_checkup_date = checkup_date
            for item in checkup.get("items") or []:
                total_items += 1
                if item.get("abnormal") or str(item.get("flag") or "").strip() not in ("", "normal", "阴性", "N"):
                    abnormal_items.append({
                        "name": item.get("item_name") or "指标",
                        "value": item.get("value_num") if item.get("value_num") is not None else item.get("value_text"),
                        "unit": item.get("unit") or "",
                        "reference": item.get("ref_text") or (
                            f"{item.get('ref_low')}~{item.get('ref_high')}" if item.get("ref_low") is not None and item.get("ref_high") is not None else ""
                        ),
                        "checkup_date": checkup.get("checkup_date"),
                    })
        abnormal_count = len(abnormal_items)
        if total_items == 0:
            indicator_score = 55
            indicator_detail = "暂无体检指标，建议补充一次基础体检"
        else:
            indicator_score = max(15, 100 - round(abnormal_count * 100 / max(total_items, 1) * 1.8))
            indicator_detail = f"共 {total_items} 项指标，异常 {abnormal_count} 项"

        # 3. 检查依从性
        if latest_checkup_date is None:
            followup_score = 20
            followup_detail = "没有体检记录，无法判断近期健康变化"
        else:
            days = (now.date() - latest_checkup_date).days
            if days <= 180:
                followup_score, followup_detail = 100, f"最近一次体检在 {days} 天内"
            elif days <= 365:
                followup_score, followup_detail = 78, f"最近一次体检在 {days} 天前"
            elif days <= 730:
                followup_score, followup_detail = 45, f"最近一次体检已 {days} 天，建议复查"
            else:
                followup_score, followup_detail = 20, f"最近一次体检已超过 2 年（{days} 天）"

        # 4. 日常监测/记录
        parsed_docs = sum(1 for doc in documents if doc.get("status") == "parsed")
        failed_docs = sum(1 for doc in documents if doc.get("status") == "failed")
        event_count = len(events)
        monitoring_score = min(100, 25 + min(parsed_docs, 6) * 10 + min(event_count, 15) * 2)
        monitoring_detail = f"已解析文档 {parsed_docs} 份，健康事件 {event_count} 条"
        if failed_docs:
            monitoring_detail += f"，解析失败 {failed_docs} 份"

        # 5. 生活方式
        lifestyle = profile.get("lifestyle") or {}
        lifestyle_filled = sum(1 for key in ("sleep", "diet", "exercise", "smoking", "alcohol", "mood") if lifestyle.get(key))
        lifestyle_score = round(40 + lifestyle_filled * 10)
        lifestyle_detail = "生活方式信息较完整" if lifestyle_filled >= 4 else "生活方式信息不足，建议补充作息/饮食/运动"

        dimensions = [
            {"key": "archive", "label": "档案完整度", "score": completeness, "detail": f"已填写 {sum(1 for v in sections.values() if v)}/{len(sections)} 项"},
            {"key": "indicators", "label": "指标风险", "score": indicator_score, "detail": indicator_detail},
            {"key": "followup", "label": "检查依从性", "score": followup_score, "detail": followup_detail},
            {"key": "monitoring", "label": "日常监测", "score": monitoring_score, "detail": monitoring_detail},
            {"key": "lifestyle", "label": "生活方式", "score": lifestyle_score, "detail": lifestyle_detail},
        ]
        score = round(
            completeness * 0.20
            + indicator_score * 0.30
            + followup_score * 0.15
            + monitoring_score * 0.20
            + lifestyle_score * 0.15
        )
        if score >= 85:
            label, tone = "优秀", "good"
        elif score >= 70:
            label, tone = "良好", "good"
        elif score >= 55:
            label, tone = "需关注", "warn"
        else:
            label, tone = "风险较高", "danger"

        strengths = []
        weaknesses = []
        advice = []
        if sections.get("basic_info"):
            strengths.append("基础身份和出生信息已建立")
        if sections.get("past_history") or sections.get("medications"):
            strengths.append("既往史/用药信息已有记录，便于判断风险")
        if total_items and abnormal_count == 0:
            strengths.append("现有体检指标未发现异常")
        if latest_checkup_date and (now.date() - latest_checkup_date).days <= 365:
            strengths.append("近一年内有体检记录，能反映近期状态")
        if parsed_docs >= 3:
            strengths.append(f"已归档 {parsed_docs} 份可解析文档")
        if not sections.get("allergies"):
            weaknesses.append("缺少过敏史，用药和饮食建议存在盲区")
        if not sections.get("family_history"):
            weaknesses.append("缺少家族史，慢病风险评估不完整")
        if not basic.get("height_cm") or not basic.get("weight_kg"):
            weaknesses.append("身高/体重不完整，无法计算 BMI")
        if abnormal_items:
            names = "、".join(item["name"] for item in abnormal_items[:5])
            weaknesses.append(f"体检发现 {abnormal_count} 项异常：{names}")
            advice.append("针对异常指标尽快安排专科复核，并携带原始报告")
        if followup_score < 60:
            weaknesses.append(followup_detail)
            advice.append("安排一次近期体检，至少覆盖血常规、肝肾功能、血脂、血糖和血压")
        if failed_docs:
            weaknesses.append(f"有 {failed_docs} 份文档解析失败")
            advice.append("重新上传失败的文档，优先上传清晰图片或带文字层的 PDF")
        if lifestyle_filled < 4:
            weaknesses.append("生活方式记录不足")
            advice.append("补齐睡眠、饮食、运动、烟酒和情绪五项")
        if sections.get("constitution"):
            advice.append(f"结合当前体质「{profile.get('constitution')}」做日常调护")
        if not advice:
            advice.append("保持当前记录频率，每 6-12 个月复查一次基础指标")
        if not strengths:
            strengths.append("已建立健康档案，可继续积累记录")
        if not weaknesses:
            weaknesses.append("暂未发现明显短板，继续保持记录")

        summary = f"{member_name}当前综合健康评分 {score} 分（{label}）。"
        summary += f"{strengths[0]}；{weaknesses[0]}。"
        summary += f"建议：{advice[0]}。"
        result = {
            "member_id": str(member.get("id") or member_id),
            "member_name": member_name,
            "score": score,
            "label": label,
            "tone": tone,
            "summary": summary,
            "dimensions": dimensions,
            "strengths": strengths[:4],
            "weaknesses": weaknesses[:5],
            "recommendations": advice[:5],
            "abnormal_items": abnormal_items[:10],
            "data_sources": {
                "checkups": len(checkups),
                "checkup_items": total_items,
                "documents": len(documents),
                "parsed_documents": parsed_docs,
                "failed_documents": failed_docs,
                "events": event_count,
                "profile_completeness": completeness,
            },
            "disclaimer": "本概览基于档案与已上传检查记录自动生成，用于日常康养管理，不替代医生诊断。",
            "generated_at": now.isoformat(),
        }
        return result

    async def update_profile(
        self, account_id: Any, member_id: Any, payload: dict
    ) -> dict:'''
assert anchor in s
s = s.replace(anchor, method, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('overview service')
