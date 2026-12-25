'use strict';

const {hasLabel} = require('../common/identity.cjs');

const BUG_TASK_LABEL = 'bug-task';

const hasBugTaskLabel = issue => hasLabel(issue, BUG_TASK_LABEL);
const isBugTask = issue => !issue.pull_request &&
  /^\[TASK\]\s+\S/.test(issue.title || '') && hasBugTaskLabel(issue);

module.exports = {BUG_TASK_LABEL, hasBugTaskLabel, isBugTask};
