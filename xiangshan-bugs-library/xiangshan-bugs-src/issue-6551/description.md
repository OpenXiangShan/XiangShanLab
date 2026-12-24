Hold the local counter-overflow request for one additional cycle and prioritize it over mip/sip/vsip writes, preventing stale CSR RMW writeback from losing a newly generated LCOFIP request.

Cherry-pick from https://github.com/OpenXiangShan/XiangShan/pull/6522
