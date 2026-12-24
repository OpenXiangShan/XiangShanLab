# Commit Log
- Issue: #3533
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/3533
- Issue state: closed
- Tested RTL commit: -
- Related PR: #3533
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/3533
- Changed files: 2
- Additions: 72
- Deletions: 0

## Files
- `.github/filters.yaml`
- `.github/workflows/perf.yml`

## Diff
```diff
diff --git a/.github/filters.yaml b/.github/filters.yaml
index 97bf63639a1..9eff4f4897f 100644
--- a/.github/filters.yaml
+++ b/.github/filters.yaml
@@ -2,6 +2,8 @@ core:
   - "!.github/ISSUE_TEMPLATE/**"
   - "!.github/CODEOWNERS"
   - "!.github/filters.yaml"
+  - "!.github/workflows/nightly.yml"
+  - "!.github/workflows/perf.yml"
   - "!**/*.md"
   - "!LICENSE"
   - "!images/**"
diff --git a/.github/workflows/perf.yml b/.github/workflows/perf.yml
new file mode 100644
index 00000000000..d3c1fcbd8f4
--- /dev/null
+++ b/.github/workflows/perf.yml
@@ -0,0 +1,70 @@
+name: Performance Regression
+on:
+  schedule:
+    #run at 15:30 UTC (23:30 UTC+8) on Friday
+    # - cron: '30 15 * * 5'
+    #run at 15:30 UTC (23:30 UTC+8) Every two weeks
+    - cron: '30 15 13,27 * *'
+  #run it manually when the workflow is in the default branch
+  workflow_dispatch:
+
+jobs:
+  run:
+    runs-on: node
+    continue-on-error: false
+    #At most 2 days to finish
+    timeout-minutes: 2880
+    name: Performance Regression - Checkpoints
+    steps:
+      - uses: actions/checkout@v2
+        with:
+          submodules: 'recursive'
+      - name: Set env
+        run: |
+          SHORT_SHA=$(git rev-parse --short HEAD)
+          DATE=$(git show -s --format=%cd --date=format:%y%m%d HEAD)  
+          echo "NOOP_HOME=$GITHUB_WORKSPACE" >> $GITHUB_ENV
+          echo "NEMU_HOME=/nfs/home/share/ci-workloads/NEMU" >> $GITHUB_ENV
+          echo "AM_HOME=/nfs/home/share/ci-workloads/nexus-am" >> $GITHUB_ENV
+          echo "PERF_HOME=/nfs/home/share/ci-workloads/env-scripts/perf" >> $GITHUB_ENV
+          echo "SPEC_DIR=/nfs/home/ci-runner/master-perf-report/cr${DATE}-${SHORT_SHA}" >> $GITHUB_ENV
+      - name: Clean up
+        run: |
+          python3 $GITHUB_WORKSPACE/scripts/xiangshan.py --clean
+      - name: Build EMU with DRAMsim3
+        run: |
+          python3 $GITHUB_WORKSPACE/scripts/xiangshan.py --build          \
+            --dramsim3 /nfs/home/share/ci-workloads/DRAMsim3              \
+            --with-dramsim3 --threads 16                                  \
+            --pgo $GITHUB_WORKSPACE/ready-to-run/coremark-2-iteration.bin \
+            --llvm-profdata llvm-profdata
+      - name: Run SPEC CPU2006 checkpoints
+        run: |
+          cd $PERF_HOME
+          python3 xs_autorun_multiServer.py \
+            /nfs/home/share/checkpoints_profiles/spec06_rv64gcb_O3_20m_gcc12.2.0-intFpcOff-jeMalloc/checkpoint-0-0-0 \
+            /nfs/home/share/checkpoints_profiles/spec06_rv64gcb_O3_20m_gcc12.2.0-intFpcOff-jeMalloc/checkpoint-0-0-0/cluster-0-0.json \
+            --xs $NOOP_HOME --threads 16 --dir $SPEC_DIR --resume \
+            -L "node033 node034 node036 node037 node038 node039 node040 node041 node042"
+          mv $NOOP_HOME/*.vcd $SPEC_DIR
+      - name: Report SPEC CPU2006 score
+        run: |
+          cd $PERF_HOME
+          python3 xs_autorun_multiServer.py \
+            /nfs/home/share/checkpoints_profiles/spec06_rv64gcb_O3_20m_gcc12.2.0-intFpcOff-jeMalloc/checkpoint-0-0-0 \
+            /nfs/home/share/checkpoints_profiles/spec06_rv64gcb_O3_20m_gcc12.2.0-intFpcOff-jeMalloc/checkpoint-0-0-0/cluster-0-0.json \
+            --xs $NOOP_HOME --threads 16 --dir $SPEC_DIR \
+            --check --dump-json-path $SPEC_DIR/err_ckps.json
+          python3 xs_autorun_multiServer.py \
+            /nfs/home/share/checkpoints_profiles/spec06_rv64gcb_O3_20m_gcc12.2.0-intFpcOff-jeMalloc/checkpoint-0-0-0 \
+            /nfs/home/share/checkpoints_profiles/spec06_rv64gcb_O3_20m_gcc12.2.0-intFpcOff-jeMalloc/checkpoint-0-0-0/cluster-0-0.json \
+            --xs $NOOP_HOME --threads 16 --dir $SPEC_DIR --report \
+            > $SPEC_DIR/score.txt
+          mkdir $GITHUB_WORKSPACE/result
+          cp $SPEC_DIR/err_ckps.json $GITHUB_WORKSPACE/result/err_ckps.json
+          cp $SPEC_DIR/score.txt $GITHUB_WORKSPACE/result/score.txt
+      - name: Upload result
+        uses: actions/upload-artifact@v4
+        with:
+          name: result
+          path: result
```
