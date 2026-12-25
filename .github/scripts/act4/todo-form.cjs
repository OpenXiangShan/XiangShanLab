'use strict';

const {createHash} = require('node:crypto');
const {parseSections} = require('../common/form.cjs');
const {same, hasLabel} = require('../common/identity.cjs');

const bugLink = /^https:\/\/github\.com\/OpenXiangShan\/XiangShanLab\/(issues|pull)\/([1-9]\d{0,8})\/?$/i;
const issueLink = /^https:\/\/github\.com\/riscv\/riscv-arch-test\/issues\/([1-9]\d{0,8})\/?$/i;
const hash = values => createHash('sha256').update(JSON.stringify(values)).digest('hex');

function parseTodoForm(body) {
  const {sections, errors} = parseSections(body);
  const raw = key => sections.get(key) || '';
  const field = key => raw(key) === '_No response_' ? '' : raw(key);
  const points = Number(raw('质押积分'));
  if (!/^[1-9]\d*$/.test(raw('质押积分')) || !Number.isSafeInteger(points)) errors.push('「质押积分」应为正整数。');
  const level = field('任务难度');
  if (!['低','中','高'].includes(level)) errors.push('请选择任务难度。');
  const checklist = raw('交付清单').replace(/\[[xX]\]/g,'[ ]');

  // Preserve the exact field order and empty-field markers used by existing claims.
  if (!sections.has('任务来源类型') && (sections.has('任务来源') || sections.has('TODO 位置'))) {
    const source = raw('任务来源') || raw('TODO 位置');
    const goal = raw('任务背景与目标');
    if (!field('任务背景与目标')) errors.push('请填写「任务背景与目标」。');
    if (!bugLink.test(source) && !/^https:\/\/github\.com\/riscv\/riscv-arch-test\/(?:blob|tree|issues|pull)\/\S+$/i.test(source)) {
      errors.push('请填写上游 TODO 的完整链接，或已完成的 XiangShanLab Bug 分析任务单或交付 PR 链接。');
    }
    return {errors, spec:{source,points,fingerprint:hash([source,goal,points,level,checklist,raw('补充信息')])}};
  }

  const sourceType = field('任务来源类型');
  const source = field('前置 Bug 任务');
  if (sourceType === '承接 Bug 分析') {
    if (!bugLink.test(source)) errors.push('请在「前置 Bug 任务」填写 XiangShanLab 已完成的 Bug 任务单或已合并的交付 PR 链接。');
  } else if (sourceType === '独立发起') {
    if (source) errors.push('独立发起时请留空「前置 Bug 任务」。如需承接 Bug 分析，请修改任务来源类型。');
  } else errors.push('请选择任务来源类型：承接 Bug 分析或独立发起。');
  const issue = field('上游 Issue');
  const upstreamIssue = issue.match(issueLink)?.[1];
  if (issue && !upstreamIssue) errors.push('「上游 Issue」请填写 riscv/riscv-arch-test 的 Issue 完整链接，或留空。');
  for (const name of ['任务背景','任务目标','验收要求','交付清单']) {
    if (!field(name)) errors.push(`请填写「${name}」。`);
  }
  const fingerprint = hash([sourceType,source,issue,field('任务背景'),field('任务目标'),field('验收要求'),
    field('参考资料'),checklist,level,points,field('补充信息')]);
  const spec = {sourceType,source,points,fingerprint};
  if (upstreamIssue) spec.upstreamIssue = Number(upstreamIssue);
  return {errors,spec};
}

// Only query the fixed repositories. The submitted URLs supply identifiers, never API endpoints.
async function validateBug(source, {issues,pulls,repo}) {
  const link = source.match(bugLink);
  if (!link) return '请填写有效的前置 Bug 任务链接。';
  let number = Number(link[2]);
  if (link[1].toLowerCase() === 'pull') {
    const {data:pr} = await pulls.get({...repo,pull_number:number});
    if (pr?.number !== number || !pr.merged || !same(pr.base?.repo?.full_name,`${repo.owner}/${repo.repo}`)) {
      return '前置 Bug 交付 PR 必须已合并到 XiangShanLab。';
    }
    const refs = [...(pr.body || '').matchAll(/^[ \t]*Refs[ \t]+#([1-9]\d{0,8})[ \t]*$/gim)];
    if (refs.length !== 1) return '前置 Bug 交付 PR 正文须用独立一行 `Refs #任务编号` 关联唯一的 Bug 任务。';
    number = Number(refs[0][1]);
  }
  const {data:bug} = await issues.get({...repo,issue_number:number});
  if (bug?.number !== number || bug.pull_request || bug.state !== 'closed' ||
      !hasLabel(bug,'bug-task') || !hasLabel(bug,'bug-task/completed')) {
    return `前置任务 #${number} 必须已关闭，且同时带有 \`bug-task\` 和 \`bug-task/completed\` 标签。`;
  }
}

async function validateLinks(spec, api) {
  const errors = [];
  if (!spec.sourceType) return errors; // Older forms treated the source as a reference only.
  if (spec.sourceType === '承接 Bug 分析') {
    try {
      const error = await validateBug(spec.source,api);
      if (error) errors.push(error);
    } catch (error) {
      if (error.status !== 404) throw error;
      errors.push('未找到前置 Bug 任务或交付 PR，请检查链接和任务编号。');
    }
  }
  if (spec.upstreamIssue) {
    const number = spec.upstreamIssue;
    try {
      const {data:item} = await api.issues.get({owner:'riscv',repo:'riscv-arch-test',issue_number:number});
      if (item?.number !== number || item.pull_request || !same(item.html_url,`https://github.com/riscv/riscv-arch-test/issues/${number}`)) {
        errors.push('预填的上游链接必须指向 riscv/riscv-arch-test 中真实的 Issue，不能是 PR。');
      }
    } catch (error) {
      if (error.status !== 404) throw error;
      errors.push('未找到预填的上游 Issue，请核对链接。');
    }
  }
  return errors;
}

module.exports = {parseTodoForm,validateLinks};
