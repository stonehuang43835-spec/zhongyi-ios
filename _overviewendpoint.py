import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\controller\records_controller.py'
s = io.open(p, encoding='utf-8').read()
anchor = '''@router.get("/members/{member_id}/versions", summary="档案版本历史（分页，新→旧）")'''
endpoint = '''@router.get("/members/{member_id}/health-overview", summary="健康档案概览：评分/优势/短板/建议")
async def health_overview(
    member_id: str,
    request: Request,
    refresh: bool = Query(False, description="是否强制重新计算"),
):
    data = await records_service.get_health_overview(_account_id(), member_id, refresh=refresh)
    return _ok(request, data, "获取健康概览成功")


@router.get("/members/{member_id}/versions", summary="档案版本历史（分页，新→旧）")'''
assert anchor in s
s = s.replace(anchor, endpoint, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('overview endpoint')
