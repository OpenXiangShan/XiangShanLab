#include <cstdio>
#include <cstdint>
#include "VF1Top.h"
#include "verilated.h"

struct Sim {
  VF1Top* t;
  Sim() : t(new VF1Top) {
    t->reset = 1;
    t->io_reqValid = 0; t->io_poisonData = 0; t->io_sramHit0 = 1;
    t->io_isCross = 0; t->io_ifuReady = 1; t->io_missValid = 0;
    for (int i = 0; i < 6; i++) step();
    t->reset = 0;
    for (int i = 0; i < 4; i++) step();
  }
  ~Sim() { delete t; }
  void step() {
    t->clock = 0; t->eval();
    t->clock = 1; t->eval();
  }
};

// Case A: single-line hit, poisoned data, ifuReady stalled for `stall` cycles
static bool run_ifu_stall(int stall, bool poison, bool exp_err) {
  Sim s;
  s.t->io_reqValid = 1; s.t->io_poisonData = poison; s.t->io_sramHit0 = 1;
  s.t->io_isCross = 0; s.t->io_ifuReady = (stall == 0);
  s.step(); // s0 fires
  s.t->io_reqValid = 0;
  bool seen_corrupt = false, seen_beu = false;
  for (int c = 0; c < stall; c++) {
    s.step();
    if (s.t->io_corrupt0 || s.t->io_corrupt1) seen_corrupt = true;
    if (s.t->io_beuErr) seen_beu = true;
  }
  s.t->io_ifuReady = 1;
  for (int c = 0; c < 6; c++) {
    s.step();
    if (s.t->io_corrupt0 || s.t->io_corrupt1) seen_corrupt = true;
    if (s.t->io_beuErr) seen_beu = true;
  }
  bool ok = (seen_corrupt == exp_err) && (seen_beu == exp_err);
  printf("ifu_stall=%d poison=%d : corrupt=%d beu=%d exp=%d [%s]\n",
         stall, (int)poison, (int)seen_corrupt, (int)seen_beu, (int)exp_err, ok ? "ok" : "FAIL");
  return ok;
}

// Case B: cross-line fetch where line 0 misses (refilled after 4 cycles) and line 1 hits with poisoned data
static bool run_cross_miss_hit(bool poison, bool exp_err) {
  Sim s;
  s.t->io_reqValid = 1; s.t->io_poisonData = poison; s.t->io_sramHit0 = 0;
  s.t->io_isCross = 1; s.t->io_ifuReady = 1;
  s.step(); // s0 fires
  s.t->io_reqValid = 0;
  bool seen_corrupt = false, seen_beu = false;
  for (int c = 0; c < 4; c++) {
    s.step();
    if (s.t->io_corrupt0 || s.t->io_corrupt1) seen_corrupt = true;
    if (s.t->io_beuErr) seen_beu = true;
  }
  s.t->io_missValid = 1; s.step(); s.t->io_missValid = 0;
  for (int c = 0; c < 6; c++) {
    s.step();
    if (s.t->io_corrupt0 || s.t->io_corrupt1) seen_corrupt = true;
    if (s.t->io_beuErr) seen_beu = true;
  }
  bool ok = (seen_corrupt == exp_err) && (seen_beu == exp_err);
  printf("cross_miss_hit poison=%d : corrupt=%d beu=%d exp=%d [%s]\n",
         (int)poison, (int)seen_corrupt, (int)seen_beu, (int)exp_err, ok ? "ok" : "FAIL");
  return ok;
}

int main() {
  int errs = 0;
  if (!run_ifu_stall(0, false, false)) errs++;
  if (!run_ifu_stall(0, true,  true))  errs++;
  if (!run_ifu_stall(1, true,  true))  errs++;
  if (!run_ifu_stall(3, true,  true))  errs++;
  if (!run_ifu_stall(3, false, false)) errs++;
  if (!run_cross_miss_hit(false, false)) errs++;
  if (!run_cross_miss_hit(true,  true))  errs++;
  printf("errors=%d\n", errs);
  return 0;
}
