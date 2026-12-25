'use strict';

const {runTaskWorkflow} = require('../common/runner.cjs');
const {makeApi, isTask, isReview, categoryFor, labelSpecs, isLabelEvent} = require('./task.cjs');
const {forkWriter} = require('./branches.cjs');

async function run({github, context, core, forkToken}) {
  // External PR events do not reach this repository. Limit frequent polls to open TODOs.
  const poll = context.eventName === 'schedule' && context.payload.schedule === '8,23,38,53 * * * *';
  const filter = poll ? issue => categoryFor(issue) === 'todo-task' :
    context.eventName === 'workflow_run' ? isReview : isTask;
  return runTaskWorkflow({
    github, context, core,
    config: {
      displayName: 'ACT4',
      listOptions: poll ? {state: 'open', labels: 'act4/todo-task'} : undefined,
      isTask: filter,
      makeApi: () => makeApi(github, context, context.ref === 'refs/heads/master' ? forkWriter(forkToken) : undefined),
      labelSpecs, isLabelEvent,
    },
  });
}

module.exports = {run};
