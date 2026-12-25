'use strict';

const timing = require('../task-deadline.cjs');

const COURSE_DIRS = {
  'development-environment': '1-xiangshan-development-environment',
  'programming': '2-xiangshan-programming',
  'riscv-specification': '3-riscv-specification',
  'microarchitecture-analysis': '4-xiangshan-microarchitecture-analysis',
  'scenarios-analysis': '5-xiangshan-scenarios-analysis',
  'debug': '6-xiangshan-debug',
  'NoC': '7-xiangshan-NoC',
  'AI/basic-algorithm': '8-xiangshan-AI',
  'AIA': '9-xiangshan-AIA',
  'security': '10-xiangshan-security',
  'ddr': '11-xiangshan-ddr',
  'verification/uvm': '13-xiangshang-verification',
  'aglie-tools': '14-xiangshan-aglie-tools',
};

function resolveCourse(value) {
  if (Object.hasOwn(COURSE_DIRS, value)) return COURSE_DIRS[value];
  return /^\d+-[A-Za-z0-9-]+$/.test(value || '') ? value : null;
}

function parseSections(body) {
  const sections = new Map();
  const errors = [];
  for (const block of (body || '').replace(/\r/g, '').split(/^### /m).slice(1)) {
    const [title, ...lines] = block.split('\n');
    const key = title.trim();
    if (sections.has(key)) errors.push('表单标题重复，请保留每个字段一次。');
    sections.set(key, lines.join('\n').trim());
  }
  return {sections, errors};
}

const chinaTime = ms => timing.format(ms) + '（北京时间）';

module.exports = {COURSE_DIRS, resolveCourse, parseSections, chinaTime};
