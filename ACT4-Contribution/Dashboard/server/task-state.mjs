export function mergeTaskState(base, {lab, bugTasks, todoTasks = []}, time = new Date().toISOString()) {
  return {
    ...base,
    lab,
    bugTasks,
    todoTasks,
    time: {...base.time, lab: time, bugTasks: time, todoTasks: time, bugs: time},
  }
}
