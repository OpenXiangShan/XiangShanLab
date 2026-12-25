'use strict';

const {createHash} = require('node:crypto');
const {COURSE_DIRS, resolveCourse, parseSections} = require('../common/form.cjs');
const timing = require('../task-deadline.cjs');

function parseBugForm(body) {
  const {sections, errors} = parseSections(body);
  const section = key => sections.get(key) || '';
  const rawIssue = section('香山 Issue');
  const linked = rawIssue.match(/https:\/\/github\.com\/OpenXiangShan\/XiangShan\/issues\/([1-9]\d{0,8})\b/i);
  const numeric = rawIssue.match(/^#?([1-9]\d{0,8})$/);
  const upstream = linked ? Number(linked[1]) : numeric ? Number(numeric[1]) : null;
  if (!upstream) errors.push('请填写香山 Issue 编号或完整链接（https://github.com/OpenXiangShan/XiangShan/issues/<编号>）。');
  const rawDirectory = section('所属目录');
  const course = resolveCourse(rawDirectory);
  if (!course) errors.push('请选择有效的所属目录。');
  const goal = section('任务背景与目标');
  if (!goal || goal === '_No response_') errors.push('请填写「任务背景与目标」。');
  function integer(key, max) {
    const raw = section(key);
    if (!/^[1-9]\d*$/.test(raw) || Number(raw) > max) errors.push(`「${key}」应为 1 至 ${max} 的整数。`);
    return Number(raw);
  }
  const points = integer('质押积分', Number.MAX_SAFE_INTEGER);
  const level = section('任务难度');
  if (!['低', '中', '高'].includes(level)) errors.push('请选择任务难度。');
  const checklist = section('交付清单').replace(/\[[xX]\]/g, '[ ]');
  if (!(checklist.match(/^\s*[-*] \[ \] \S/gm) || []).length) errors.push('请在交付清单列出可勾选的交付项。');
  const rawHours = section('预估工时');
  let hours = null;
  if (rawHours && rawHours !== '_No response_') {
    try { hours = timing.estimatedHours(body); } catch (error) { errors.push(error.message); }
  }
  const fingerprint = createHash('sha256').update(JSON.stringify([
    upstream, rawDirectory, hours, points, level, checklist, goal, section('补充信息'),
  ])).digest('hex');
  return {errors, spec: {upstream, course, directory: rawDirectory, hours, points, level, fingerprint}};
}

module.exports = {COURSE_DIRS, resolveCourse, parseBugForm};
