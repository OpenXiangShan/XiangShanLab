* Since we only implement one time register to hold the value of `time`(used in non-virtual mode) and `time + htimedelta`(used in virtual mode), the value should be updated when virtual mode changes.
* Otherwise, when virtual mode changes and rtc clock tick does not assert, the value in `time` register does not match the current virtual mode.
