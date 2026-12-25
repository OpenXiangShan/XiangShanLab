'use strict';

const STATUSES = {
  available: ['待认领', '238636'],
  pending: ['待确认', 'f9d0c4'],
  active: ['进行中', '0969da'],
  review: ['待验收', '8250df'],
  changes: ['待补充', 'cc5511'],
  ready: ['待合并', '1a7f37'],
  completed: ['已完成', '006b75'],
  invalid: ['待修正', 'b60205'],
};

const STATUS_KEYS = Object.keys(STATUSES);

module.exports = {STATUSES, STATUS_KEYS};
