import io

# 1. Add snapshot model to records_models.py
p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\model\records_models.py'
s = io.open(p, encoding='utf-8').read()
anchor = '''class MemberProfileVersion(SQLModel, table=True):'''
model = '''class HealthOverviewSnapshot(SQLModel, table=True):
    """健康档案概览/AI 解读持久快照；每日 00:00 刷新，记录变化时失效。"""

    __tablename__ = "health_overview_snapshots"

    member_id: UUID = Field(foreign_key="family_members.id", primary_key=True)
    data_version: str = Field(default="", max_length=200)
    score: int = Field(default=0)
    payload: Dict[str, Any] = Field(default_factory=dict, sa_column=Column(JSON, default=dict))
    generated_at: datetime = Field(default_factory=datetime.now)


class MemberProfileVersion(SQLModel, table=True):'''
assert anchor in s
s = s.replace(anchor, model, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. Export model
p = r'D:\DSH\zhongyi\zhongyi-agentic\backend\app\src\model\__init__.py'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    'ProfileUpdate, HealthCheckup, HealthCheckupItem, ConversationMemberLink, MemberProfileVersion,',
    'ProfileUpdate, HealthCheckup, HealthCheckupItem, ConversationMemberLink, MemberProfileVersion, HealthOverviewSnapshot,',
    1,
)
s = s.replace(
    '"ProfileUpdate", "HealthCheckup", "HealthCheckupItem", "ConversationMemberLink", "MemberProfileVersion",',
    '"ProfileUpdate", "HealthCheckup", "HealthCheckupItem", "ConversationMemberLink", "MemberProfileVersion", "HealthOverviewSnapshot",',
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

print('snapshot model')
