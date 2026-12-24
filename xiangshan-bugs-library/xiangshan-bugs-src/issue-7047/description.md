A speculative DCache error on an uncached access can keep the load out of the uncache queue after the pipeline has already decided against writeback. Preserve the incoming exceptions on these passes and gate the delayed error and replay decisions on DCache use.

Keep the NC attribute on fast replay and identify a data return by its input port.

Fixes OpenXiangShan/XiangShan#7027
