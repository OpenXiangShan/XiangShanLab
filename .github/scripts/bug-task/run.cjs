'use strict';

const {runTaskWorkflow} = require('../common/runner.cjs');
const {makeApi, isTask, labelSpecs, isLabelEvent} = require('./task.cjs');

async function run({github, context, core}) {
  return runTaskWorkflow({
    github, context, core,
    config: {
      displayName: 'Bug 分析任务',
      isTask,
      makeApi,
      labelSpecs,
      isLabelEvent,
    },
  });
}

module.exports = {run};
