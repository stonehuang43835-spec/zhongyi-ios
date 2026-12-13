# 体检记录删除重导复核（2026-12-11）

用户授权：可删除黄磊账户体检记录，重新导入并复核。

## 1) 备份（删除前）

```text
_scratch/backup/checkups_20261211-143120.csv   176,962 bytes（28 条检查记录）
_scratch/backup/items_20261211-143120.csv       30,712 bytes（156 条指标）
```

用 `psql \copy ... TO STDOUT WITH CSV HEADER` 经 SSH 直接落本地，不写服务器临时文件。
备份脚本：`_scratch/backup_checkups2.py`；删除脚本：`_scratch/purge_checkups.py`。

## 2) 删除

```text
items before 156 → DELETE 156
checkups before 28 → DELETE 28
items after 0 / checkups after 0
```

## 3) 重新导入（走真实 App 接口）

`_scratch/reimport_checkup.py`：multipart 上传同一份 PDF →
`POST /api/v1/records/documents/{id}/parse` → 统计分类/参考范围/异常。

## 4) 复核过程中又发现并修掉 4 个问题

| 问题 | 表现 | 修复 |
|---|---|---|
| 机构名带落款破折号 | `————和祐医院体检中心` | `lstrip("—-─=_*·•　 ")` |
| 标题选了免责声明 | 标题=「本体检报告只作为临床参考…」 | 优先「体检报告/检验报告/检查报告」行，跳过「本体检报告/本报告/声明」 |
| 名称自带数字被拆 | `细胞角蛋白19 片段 2.03` → 名称「细胞角蛋白1」、值 9 | `parse_table_row` 识别「名称尾数字」并跳过；`_generic_candidate` 不再抢先执行 |
| 名称尾数字+小数 | `糖类抗原125 20.99` → 名称「糖类抗原」、值 125、单位 20 | 名称后紧跟「空格+带小数点数值」时，尾数字归名称 |
| 空候选未判空 | 改优先级后 `candidate=None` → 500 | `if candidate is None: continue` |

另外把「阳性/阴性」这类状态词与 `≤COI＜` 判读串碎片彻底排除出指标名。

## 5) 最终结果（生产库）

```text
health_checkups          1 条
  id 9e8a9d9b-…  2026-04-27  和祐医院体检中心  68 项
health_checkup_items     68 项
  有参考范围 63 / 异常 6 / 分类 11 类
```

分类：

```text
血常规 24 · 肝功能 11 · 血脂 8 · 乙肝两对半 6 · 肿瘤标志物 6
肾功能 3 · 心肌酶 3 · 体格检查 3 · 尿常规 2 · 血糖 1 · 生命体征 1
```

异常项（6）：

```text
乙型肝炎病毒 DNA   1.87E+04   ＜3.00E+01   high
乙肝E 抗体          0.00       阴性        positive
乙肝E 抗原          <0.10      阴性        positive
乙肝核心抗体        0.01       阴性        positive
乙肝表面抗体        <2.00      阴性        positive
低密度脂蛋白        3.45       0.00-3.37   high
```

样例（参考范围、单位、异常判定齐全）：

```text
血常规 红细胞     4.80   4.30～5.80   normal
血常规 血红蛋白   147 g/L 130-175     normal
肿瘤   细胞角蛋白19 片段 2.03 ng/mL ≤3.30  normal
肿瘤   糖类抗原125 20.99 U/mL ≤35.00     normal
乙肝   乙肝表面抗原 … COI 阴性<0.9       high
```

## 6) 对比

| 指标 | 修复前 | 修复后 |
|---|---|---|
| 检查记录条数 | 28（含 6 条「未标注日期」空壳） | **1** |
| 单份报告指标 | 73（仅 14 项有范围） | **68（63 项有范围）** |
| 分类 | 8 类，「其他」48 项 | **11 类，无「其他」** |
| 异常标记 | 0 | **6** |
| 机构名 | 空 / 带「姓名: 黄磊…」 | **和祐医院体检中心** |

## 7) 部署

```text
service/metric_extraction.py
service/records_service.py
```

生产 health 200。App 未发版（USB 调试期只 adb install）。
