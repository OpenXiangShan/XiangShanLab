'use strict';

const {BOT} = require('../common/identity.cjs');
const {isBugTask} = require('./identity.cjs');
const {STATUSES, STATUS_KEYS, PREFIX, isManagedLabel} = require('./labels.cjs');
const {BUG_TASK_MARKER, LEGACY_MARKER} = require('./task.cjs');

const markerPattern = marker => new RegExp(`^<!-- ${marker}:([A-Za-z0-9+/=]+) -->`);

function readComment(comment, marker, number) {
  if (comment.user?.login !== BOT) return null;
  const match = (comment.body || '').match(markerPattern(marker));
  if (!match) return null;
  const state = JSON.parse(Buffer.from(match[1], 'base64').toString('utf8'));
  return state.number === number ? {comment, state} : null;
}

function labelsOf(issue) {
  return (issue.labels || []).map(label => typeof label === 'string' ? label : label?.name || '');
}

function planIssue(issue, comments) {
  const labels = labelsOf(issue);
  let current = null;
  let legacy = null;
  for (const comment of comments) {
    const next = readComment(comment, BUG_TASK_MARKER, issue.number);
    if (next) current = next;
    const old = readComment(comment, LEGACY_MARKER, issue.number);
    if (old?.state?.kind === 'bug') legacy = old;
  }
  const record = current || legacy;
  if (!record) return {skip: '缺少机器人状态评论'};

  let status = record.state.status;
  if (!Object.hasOwn(STATUSES, status || '')) {
    status = STATUS_KEYS.find(key => labels.includes(`${PREFIX}${key}`)) ||
      STATUS_KEYS.find(key => labels.includes(`act4/${key}`));
  }
  if (!Object.hasOwn(STATUSES, status || '')) return {skip: '无法识别任务状态'};

  const desired = `${PREFIX}${status}`;
  const add = labels.includes(desired) ? [] : [desired];
  const remove = [...new Set(labels.filter(name => isManagedLabel(name) && name !== desired))];

  let commentUpdate = null;
  if (!current && legacy) {
    const encoded = Buffer.from(JSON.stringify({...legacy.state, kind: 'bug'})).toString('base64');
    const body = legacy.comment.body.replace(
      markerPattern(LEGACY_MARKER),
      `<!-- ${BUG_TASK_MARKER}:${encoded} -->`,
    );
    commentUpdate = {comment: legacy.comment, body};
  }

  return {status, add, remove, commentUpdate};
}

async function migrate({github, context, core, apply = false}) {
  const {repo} = context;
  const write = apply === true || apply === 'true';
  const issues = await github.paginate(github.rest.issues.listForRepo, {
    ...repo, state: 'all', labels: 'bug-task', per_page: 100,
  });
  const report = {scanned: 0, migrated: 0, skipped: [], failures: []};
  for (const issue of issues.filter(isBugTask)) {
    report.scanned++;
    try {
      const comments = await github.paginate(github.rest.issues.listComments, {
        ...repo, issue_number: issue.number, per_page: 100,
      });
      const plan = planIssue(issue, comments);
      if (plan.skip) {
        report.skipped.push({number: issue.number, reason: plan.skip});
        core.info(`跳过 #${issue.number}：${plan.skip}`);
        continue;
      }
      const changed = Boolean(plan.add.length || plan.remove.length || plan.commentUpdate);
      if (!changed) {
        core.info(`#${issue.number} 已是 bug-task/${plan.status}，无需迁移。`);
        continue;
      }
      if (write) {
        if (plan.commentUpdate) {
          await github.rest.issues.updateComment({
            ...repo,
            comment_id: plan.commentUpdate.comment.id,
            body: plan.commentUpdate.body,
          });
        }
        if (plan.add.length) {
          await github.rest.issues.addLabels({...repo, issue_number: issue.number, labels: plan.add});
        }
        for (const name of plan.remove) {
          await github.rest.issues.removeLabel({...repo, issue_number: issue.number, name});
        }
      }
      report.migrated++;
      const detail = [
        plan.add.length ? `+${plan.add.join(',+')}` : '',
        plan.remove.length ? `-${plan.remove.join(',-')}` : '',
        plan.commentUpdate ? '更新状态评论标记' : '',
      ].filter(Boolean).join(' ');
      core.info(`${write ? '[apply]' : '[dry-run]'} #${issue.number}: bug-task/${plan.status} ${detail}`);
    } catch (error) {
      report.failures.push({number: issue.number, error: error.message});
      core.error(`#${issue.number} 迁移失败：${error.message}`);
    }
  }
  core.info(`${write ? '已应用' : '预演'}：扫描 ${report.scanned}，变更 ${report.migrated}，跳过 ${report.skipped.length}，失败 ${report.failures.length}。`);
  if (report.failures.length) {
    core.setFailed(`Bug 任务迁移失败：${report.failures.map(item => `#${item.number}`).join(', ')}`);
  }
  return report;
}

module.exports = {migrate, planIssue};
