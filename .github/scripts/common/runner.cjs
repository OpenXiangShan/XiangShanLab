'use strict';

async function ensureLabels(github, repo, labelSpecs) {
  const issues = github.rest.issues;
  const labels = await github.paginate(issues.listLabelsForRepo, {...repo, per_page: 100});
  const existing = new Set(labels.map(label => label.name.toLowerCase()));
  for (const spec of labelSpecs) {
    if (existing.has(spec.name.toLowerCase())) continue;
    await issues.createLabel({...repo, ...spec});
    existing.add(spec.name.toLowerCase());
  }
}

// No PR checkout, artifacts, or event-provided review verdicts. Reconcile from
// GitHub's current data, including commands missed by coalesced workflow runs.
async function runTaskWorkflow({github, context, core, config}) {
  const {repo, payload, eventName} = context;
  if (`${repo.owner}/${repo.repo}` !== 'OpenXiangShan/XiangShanLab') return;
  // Bootstrap the catalog before the first task; repair deleted labels and their assignments.
  if (eventName === 'label' && !config.isLabelEvent(payload.label?.name)) return;
  let labelsReady = false;
  if (['push', 'label', 'workflow_dispatch', 'schedule'].includes(eventName)) {
    await ensureLabels(github, repo, config.labelSpecs);
    if (eventName === 'push') return;
    labelsReady = true;
  }
  const candidates = payload.issue ? [payload.issue] :
    await github.paginate(github.rest.issues.listForRepo, {...repo, state: 'all', ...config.listOptions, per_page: 100});
  const tasks = candidates.filter(config.isTask);
  if (!tasks.length) return;
  const api = config.makeApi(github, context);
  const failures = [];
  for (const issue of tasks) {
    try {
      if (!(await api.canWrite(issue.user))) continue;
      if (!labelsReady) {
        await ensureLabels(github, repo, config.labelSpecs);
        labelsReady = true;
      }
      await api.process(issue.number);
    } catch (error) {
      failures.push(issue.number);
      core.error(`${config.displayName} #${issue.number} 同步失败：${error.message}`);
    }
  }
  if (failures.length) core.setFailed(`请重试 ${config.displayName} 任务：${failures.join(', ')}`);
}

module.exports = {ensureLabels, runTaskWorkflow};
