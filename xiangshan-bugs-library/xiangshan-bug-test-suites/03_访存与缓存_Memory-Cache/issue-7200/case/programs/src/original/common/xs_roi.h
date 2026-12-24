/* Place xs_roi_begin("name") and xs_roi_end("name") around a region.
 * Names may contain letters, digits, '_', '-' and '.', up to 63 bytes.
 * Define XS_ROI_HPM_COUNTER (3..31) before including this header to add HPM.
 * CSR samples precede UART output. The interval includes begin-marker output.
 * Use one begin/end pair per name when selecting a waveform by name.
 * Uses platform OBS printers, validated on Kunminghu-v3@3c75c53c9.
 */
#ifndef XSVERIFY_ROI_H
#define XSVERIFY_ROI_H

#include "platform.h"
#include "hpm_perf.h"

static inline void xs_roi_mark(const char *tag, const char *name) {
  uint64_t cycle = csrr_mcycle();
  uint64_t instret = csrr_minstret();
  (void)tag;
#ifdef XS_ROI_HPM_COUNTER
  uint64_t hpm = hpm_read(XS_ROI_HPM_COUNTER);
#endif
  char key[68] = "roi.";
  unsigned i = 4;
  if (!*name) { obs_begin(tag); obs_end(); return; }
  while (*name && i < sizeof(key) - 1) {
    char ch = *name;
    if (!((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
          (ch >= '0' && ch <= '9') || ch == '_' || ch == '-' || ch == '.'))
      break;
    key[i++] = ch;
    ++name;
  }
  /* Invalid names leave no name field, so xsrun can reject the record. */
  obs_begin(tag);
  if (i > 4 && !*name)
    obs_kv(key, 1);
  obs_kv("cycle", cycle);
  obs_kv("instret", instret);
#ifdef XS_ROI_HPM_COUNTER
  obs_kv("hpm_idx", XS_ROI_HPM_COUNTER);
  obs_kv("hpm", hpm);
#endif
  obs_end();
}

static inline void xs_roi_begin(const char *name) {
  xs_roi_mark("roi_begin", name);
}

static inline void xs_roi_end(const char *name) {
  xs_roi_mark("roi_end", name);
}
#endif
