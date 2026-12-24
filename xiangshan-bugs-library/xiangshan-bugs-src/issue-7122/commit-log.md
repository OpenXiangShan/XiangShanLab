# Commit Log
- Issue: #7122
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7122
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7122
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7122
- Changed files: 2
- Additions: 3
- Deletions: 3

## Files
- `.github/workflows/release.yml`
- `difftest`

## Diff
```diff
diff --git a/.github/workflows/release.yml b/.github/workflows/release.yml
index 983412017ce..446e0099c16 100644
--- a/.github/workflows/release.yml
+++ b/.github/workflows/release.yml
@@ -118,10 +118,10 @@ jobs:
         run: |
           echo "Checking picker command..."
           picker --check || echo "picker not exist"
-      - name: build XSPdb 
+      - name: build XSPdb
         run: |
           source ${{ env.UNITYCHIP_ENV }}/activate
-          make pdb
+          make pdb CC=clang CXX=clang++
           make package-pdb
           mv ${{ env.PDB_HOME }}/XSPdb.tar.bz2 "${{ env.PDB_HOME }}/${{ env.FILE_NAME }}"
       - name: test run pdb (PR only)
diff --git a/difftest b/difftest
index e84e4f900ad..6cb8ca36c1a 160000
--- a/difftest
+++ b/difftest
@@ -1 +1 @@
-Subproject commit e84e4f900ad280f76fc49c38bd98a350de168621
+Subproject commit 6cb8ca36c1a8a468304b310cd22b3b994d25177a
```
