# -*- coding: utf-8 -*-
"""给 ios-ops.yml 增加 `ios-ops-ver-<version>-b<build>` 分支（提交 App Store 正式审核）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\.github\workflows\ios-ops.yml"
s = io.open(P, encoding="utf-8").read()
if "asc_submit_version.py" in s:
    print("已有 ver 分支")
    sys.exit(0)

OLD = '''          else
            export TARGET_BUILD="${SUFFIX#b}"
            echo "target build: $TARGET_BUILD"
            "$ASC_PY" tools/asc_finalize_build.py 2>&1 | tee "$RUNNER_TEMP/finalize.log"
          fi'''
NEW = '''          elif [[ "$SUFFIX" == ver-* || "$SUFFIX" == vercheck-* ]]; then
            REST="${SUFFIX#ver-}"
            MODE_CHECK=""
            if [[ "$SUFFIX" == vercheck-* ]]; then REST="${SUFFIX#vercheck-}"; MODE_CHECK="--check"; fi
            export TARGET_VERSION="${REST%-b*}"
            export TARGET_BUILD="${REST##*-b}"
            echo "appstore version=$TARGET_VERSION build=$TARGET_BUILD check=$MODE_CHECK"
            "$ASC_PY" tools/asc_submit_version.py $MODE_CHECK 2>&1 | tee "$RUNNER_TEMP/finalize.log"
          else
            export TARGET_BUILD="${SUFFIX#b}"
            echo "target build: $TARGET_BUILD"
            "$ASC_PY" tools/asc_finalize_build.py 2>&1 | tee "$RUNNER_TEMP/finalize.log"
          fi'''
if OLD not in s:
    print("未找到锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ ios-ops.yml 已加 ver-* 分支")
