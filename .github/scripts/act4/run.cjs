'use strict';
const {makeApi, isReview, LABELS} = require('./task.cjs');

async function ensureLabels(github, repo) {
  const issues = github.rest.issues;
  const labels = await github.paginate(issues.listLabelsForRepo, {...repo, per_page:100});
  const existing = new Set(labels.map(l => l.name.toLowerCase()));
  for (const [key, [description, color]] of Object.entries(LABELS)) {
    const name = `act4/${key}`;
    if (!existing.has(name)) await issues.createLabel({...repo, name, description, color});
  }
}

// No PR checkout, artifacts, or event-provided review verdicts. Reconcile from
// GitHub's current data, including commands missed by coalesced workflow runs.
async function run({github, context, core}) {
  const {repo, payload} = context;
  if (`${repo.owner}/${repo.repo}` !== 'OpenXiangShan/XiangShanLab') return;
  const candidates = payload.issue ? [payload.issue] :
    await github.paginate(github.rest.issues.listForRepo, {...repo, state:'all', per_page:100});
  const tasks = candidates.filter(isReview);
  if (!tasks.length) return;
  const api = makeApi(github, context);
  let labelsReady = false;
  const failures = [];
  for (const issue of tasks) {
    try {
      if (!(await api.canWrite(issue.user))) continue;
      if (!labelsReady) {
        await ensureLabels(github, repo);
        labelsReady = true;
      }
      await api.process(issue.number);
    } catch (error) {
      failures.push(issue.number);
      core.error(`ACT4 #${issue.number} 同步失败：${error.message}`);
    }
  }
  if (failures.length) core.setFailed(`请重试 ACT4 任务：${failures.join(', ')}`);
}
module.exports = {run};
