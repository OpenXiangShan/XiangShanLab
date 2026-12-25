'use strict';

const {STATUSES, STATUS_KEYS} = require('../common/labels.cjs');

const PREFIX = 'bug-task/';
const LEGACY_CATEGORY = 'act4/bug-task';

const labelSpecs = STATUS_KEYS.map(key => ({
  name: `${PREFIX}${key}`,
  description: STATUSES[key][0],
  color: STATUSES[key][1],
}));

const desiredLabels = status => status ? [`${PREFIX}${status}`] : [];

// Only status labels and the retired ACT4 Bug labels are managed here. The
// manual `bug-task` classification label is never added or removed.
function isManagedLabel(name) {
  if (typeof name !== 'string') return false;
  if (name === LEGACY_CATEGORY) return true;
  if (STATUS_KEYS.some(key => name === `act4/${key}`)) return true;
  return name.startsWith(PREFIX) && Object.hasOwn(STATUSES, name.slice(PREFIX.length));
}

const isLabelEvent = name => typeof name === 'string' && name.startsWith(PREFIX) &&
  Object.hasOwn(STATUSES, name.slice(PREFIX.length));

module.exports = {STATUSES, STATUS_KEYS, PREFIX, LEGACY_CATEGORY, labelSpecs, desiredLabels, isManagedLabel, isLabelEvent};
