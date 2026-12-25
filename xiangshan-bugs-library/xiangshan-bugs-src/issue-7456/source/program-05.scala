val wakeup_req_valid = OneCycleValid(
  wakeup_req_delay_valid,
  flush || (l0Refill && l0RefillIdx === wakeup_req_delay.setIndex && l0VictimWayOH === wakeup_req_delay.way_info)
)
