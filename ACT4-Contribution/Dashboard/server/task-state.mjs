export function mergeTaskState(base, {lab, bugTasks}, time = new Date().toISOString()) {
  return {
    ...base,
    lab,
    bugTasks,
    time: {...base.time, lab: time, bugTasks: time, bugs: time},
  }
}
