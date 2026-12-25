'use strict';

const {runTaskWorkflow} = require('../common/runner.cjs');
const {makeApi, isTask, labelSpecs, isLabelEvent} = require('./task.cjs');

async function run({github, context, core}) {
  return runTaskWorkflow({
    github, context, core,
    config: {
      displayName: 'ACT4',
      isTask,
      makeApi,
      labelSpecs,
      isLabelEvent,
    },
  });
}

module.exports = {run};
