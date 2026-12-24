# Commit Log
- Issue: #6802
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6802
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6802
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6802
- Changed files: 3
- Additions: 1
- Deletions: 5

## Files
- `.github/workflows/emu-performance.yml`
- `.github/workflows/emu.yml`
- `difftest`

## Diff
```diff
diff --git a/.github/workflows/emu-performance.yml b/.github/workflows/emu-performance.yml
index f1fddb8d3cc..b7453a02d09 100644
--- a/.github/workflows/emu-performance.yml
+++ b/.github/workflows/emu-performance.yml
@@ -130,12 +130,10 @@ jobs:
         id: run
         shell: bash
         run: |
-          # TODO: remove --disable-fork to enable lightSSS when gsim supports it
           python3 ${GITHUB_WORKSPACE}/scripts/xiangshan.py \
             --wave-dump ${PERF_HOME} \
             --numa --threads 1 \
             --max-instr 5000000 \
-            --disable-fork \
             "${{ matrix.path }}" \
             2> stderr.log | tee stdout.log
           IPC_FILE="${PERF_HOME}/ipc-${{ matrix.prefix }}${{ matrix.name }}_${{ matrix.point }}"
diff --git a/.github/workflows/emu.yml b/.github/workflows/emu.yml
index 8b1a8b1bf0f..93984a2f3b3 100644
--- a/.github/workflows/emu.yml
+++ b/.github/workflows/emu.yml
@@ -81,11 +81,9 @@ jobs:
           fi
       - name: GSIM Test - Linux
         run: |
-          # TODO: remove --disable-fork to enable lightSSS when gsim supports it
           python3 ${GITHUB_WORKSPACE}/scripts/xiangshan.py \
             --wave-dump ${PERF_HOME} \
             --numa --threads 1 \
-            --disable-fork \
             --ci linux-hello-opensbi \
             2> stderr.log
           cat stderr.log | sort
diff --git a/difftest b/difftest
index 99f77ff4557..ecdf41e225a 160000
--- a/difftest
+++ b/difftest
@@ -1 +1 @@
-Subproject commit 99f77ff455766d18cd05927b144641bd9744b19a
+Subproject commit ecdf41e225a93699b9a1141ec4d0fc1ff485b890
```
