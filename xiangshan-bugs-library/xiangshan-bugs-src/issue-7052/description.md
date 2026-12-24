Use L0 priority for the N bit in stage1 and HPTW responses to avoid
combining an ordinary-page PPN with NAPOT metadata. Allow L0/SP double
hits when the SP entry is NAPOT.

Fixes #7030
