import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\knowledge_harvest\pipeline.py'
s = io.open(p, encoding='utf-8').read()

# Insert auto review after staging apply logic
old = '''                apply_rows = [row for row in staging_rows if row.status == "auto_approved"]
                if spec.auto_apply and apply_rows:
                    await _apply_auto_items(apply_rows, stats)
                elif not spec.auto_apply:
                    stats["pending"] = len(new_records)'''
new = '''                apply_rows = [row for row in staging_rows if row.status == "auto_approved"]
                if spec.auto_apply and apply_rows:
                    await _apply_auto_items(apply_rows, stats)
                elif not spec.auto_apply:
                    # B 级文献/医案：AI 自动审核后入库；C 级仍人工审核。
                    ai_review_enabled = os.getenv("HARVEST_AI_REVIEW", "true").lower() not in ("0", "false", "no")
                    pending_rows = [row for row in staging_rows if row.status == "pending"]
                    if ai_review_enabled and spec.risk_level == "medium" and pending_rows:
                        from app.src.knowledge_harvest.auto_review import review_items

                        review_targets = pending_rows[:40]
                        decisions = await review_items(review_targets)
                        approved_rows = []
                        for row in review_targets:
                            decision = decisions.get(str(row.id))
                            if not decision:
                                continue
                            row.review_notes = str(decision.get("reason") or "")[:2000]
                            if decision.get("decision") == "approve":
                                row.status = "approved"
                                approved_rows.append(row)
                            elif decision.get("decision") == "reject":
                                row.status = "rejected"
                        if approved_rows:
                            async with async_db_manager.get_session() as session:
                                for row in review_targets:
                                    current = await session.get(KnowledgeStagingItem, row.id)
                                    if current is not None:
                                        current.status = row.status
                                        current.review_notes = row.review_notes
                                        await session.commit()
                            await _apply_auto_items(approved_rows, stats)
                            for row in approved_rows:
                                if row.status == "applied":
                                    stats["applied"] = stats.get("applied", 0) + 1
                        else:
                            async with async_db_manager.get_session() as session:
                                for row in review_targets:
                                    current = await session.get(KnowledgeStagingItem, row.id)
                                    if current is not None and row.status == "rejected":
                                        current.status = "rejected"
                                        current.review_notes = row.review_notes
                                        await session.commit()
                    stats["pending"] = len([row for row in staging_rows if row.status == "pending"])'''
assert old in s
s = s.replace(old, new, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('pipeline auto review')
