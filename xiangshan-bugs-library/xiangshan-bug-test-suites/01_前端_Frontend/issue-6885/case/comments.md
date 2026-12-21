# Comments for #6885

## EasySilicon @ 2026-11-08T04:49:35Z

Here is the ELF and WAVE (.fst) files and some logs.

[incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip](https://github.com/user-attachments/files/34537695/incorrect_mtval2_htval_for_PTE_fetch_faults_6885.zip)

## ngc7331 @ 2026-11-11T10:45:35Z

Hi, thanks for reporting this, the v2 fix has been merged, and the v3 one is under review process.

I noticed your testcase does not reproduce on the v3 trunk, it appears that the new BP, prefetch conditions, and FtqOffset definitions in v3 happen to result in a total offset of 0. So I wrote my own reproducer at https://github.com/OpenXiangShan/nexus-am/commit/1f5522a67fa5be1d93180bccbc4330681144db30.

Feel free to provide any additional information if you'd like to. This issue will be closed once the v3 fix is merged.
