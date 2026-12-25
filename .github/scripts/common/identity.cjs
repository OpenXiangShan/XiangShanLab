'use strict';

const BOT = 'github-actions[bot]';

const same = (left, right) => Boolean(left && right) &&
  String(left).toLowerCase() === String(right).toLowerCase();

function hasLabel(issue, name) {
  const target = String(name).toLowerCase();
  return (issue.labels || []).some(label =>
    String(typeof label === 'string' ? label : label?.name || '').toLowerCase() === target);
}

module.exports = {BOT, same, hasLabel};
