The s2 data-ECC bankSel call passed s2_valid (a Bool) as the blkEndOffset argument of getBankSel, so bankIdxHigh was always 0.

Fix: Latch the real block end offset into s2_blkEndOffset and use it for the ECC bank select.
