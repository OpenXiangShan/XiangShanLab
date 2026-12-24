'use strict';

const DOCUMENTS = ['01-rtl-analysis.md', '02-test-description.md', '03-review.md'];
const login = name => String(name || '').toLowerCase();

// Only the upstream PR and optional zero-based subtask identify the directory.
function reviewDir({upstream, subtask}) {
  return `ACT4-Contribution/Review/${upstream}/` + (subtask == null ? '' : `${subtask}/`);
}

// Bug analysis deliverables live in the selected course chapter.
function bugDir({course, upstream}) {
  return `xiangshan-course/docs/${course}/xiangshan-issue-${upstream}/`;
}

function commonErrors({task, pr, repo, defaultBranch}) {
  const errors = [];
  if (!task.claimant || login(pr.user?.login) !== login(task.claimant)) {
    errors.push('请由本任务的认领人创建交付 PR。');
  }
  if (!repo || login(pr.base?.repo?.full_name) !== login(repo) || pr.base?.ref !== defaultBranch) {
    errors.push(`交付 PR 的目标必须是 ${repo} 的 ${defaultBranch} 分支。`);
  }
  if (pr.draft || (pr.state !== 'open' && pr.merged !== true)) {
    errors.push('交付 PR 必须已准备好审核；草稿和关闭但未合并的 PR 不能验收。');
  }
  const body = pr.body || '';
  const refs = [...body.matchAll(/^[ \t]*Refs[ \t]+#(\d+)[ \t]*$/gim)];
  if (refs.length !== 1 || refs[0][1] !== String(task.number)) {
    errors.push(`请在 PR 正文用独立一行写 Refs #${task.number}，每个交付 PR 只对应一个任务。`);
  }
  return errors;
}

// Inspect GitHub's PR metadata only. Never check out or run the contributor's code.
function validateDelivery({task, pr, files, defaultBranch, repo}) {
  const errors = commonErrors({task, pr, repo, defaultBranch});
  const body = pr.body || '';
  const versions = body.match(/\b[0-9a-f]{40}\b/gi) || [];
  if (!versions.some(sha => sha.toLowerCase() === task.sha?.toLowerCase())) {
    errors.push(`PR 正文需包含任务指定的上游完整 SHA：${task.sha}。`);
  }

  const root = reviewDir(task);
  if (files.length !== pr.changed_files) {
    errors.push('未获取到完整的 PR 变更清单，暂时无法验收。');
  }
  if (files.some(file => !['added', 'modified'].includes(file.status) || file.previous_filename)) {
    errors.push('交付 PR 只能新增或修改文件，不能删除、移动或重命名文件。');
  }
  // Only collapse the missing-file errors if changing the directory alone would pass.
  const actual = files[0]?.filename.match(/^ACT4-Contribution\/Review\/[1-9]\d*\/(?:\d+\/)?/)?.[0];
  if (!errors.length && actual && actual !== root && !documentErrors(files, actual).length) {
    return [`三份文档的文件名都正确，无需改名。请将本次提交的文件从 \`${actual}\` 移到 \`${root}\`，更新 PR 后回到 Issue #${task.number} 重新评论 \`/complete #${pr.number ?? '交付PR号'}\`。`];
  }
  return errors.concat(documentErrors(files, root));
}

function insideDir(filename, root) {
  if (!filename.startsWith(root)) return false;
  const rest = filename.slice(root.length);
  return Boolean(rest) && rest.split('/').every(part => part && part !== '.' && part !== '..');
}

function bugDocumentErrors(files, root, versions) {
  const errors = [];
  const inside = files.filter(file => insideDir(file.filename, root));
  const outside = files.filter(file => !insideDir(file.filename, root) && file.filename !== versions);
  if (outside.length) {
    errors.push(`请只提交 \`${root}\` 下的交付材料，并可按任务要求更新 \`${versions}\`。`);
  }
  if (!inside.length) {
    errors.push(`缺少交付材料：请在 \`${root}\` 中提交分析文档、复现程序、运行脚本和关键日志。`);
  } else {
    const docs = inside.filter(file => /\.(?:md|markdown)$/i.test(file.filename));
    if (!docs.length) {
      errors.push(`缺少分析文档：请在 \`${root}\` 中提交一份 Markdown 文档（例如 analysis.md 或 README.md）。`);
    } else if (!docs.some(file => (file.additions > 0) && (file.patch == null || /^\+[^\r\n]*\S/m.test(file.patch)))) {
      errors.push(`请在 \`${root}\` 的分析文档中提交非空内容。`);
    }
  }
  const versionFile = files.find(file => file.filename === versions);
  if (versionFile && (!(versionFile.additions > 0) || (versionFile.patch != null && !/^\+[^\r\n]*\S/m.test(versionFile.patch)))) {
    errors.push(`请在 \`${versions}\` 中写入本次案例的版本索引。`);
  }
  return errors;
}

// Inspect GitHub's PR metadata only. Never check out or run the contributor's code.
function validateBugDelivery({task, pr, files, defaultBranch, repo}) {
  const errors = commonErrors({task, pr, repo, defaultBranch});
  if (!task.course || !task.upstream) return errors.concat(['任务表单缺少所属目录或香山 Issue，无法核对交付目录。']);
  if (files.length !== pr.changed_files) {
    errors.push('未获取到完整的 PR 变更清单，暂时无法验收。');
  }
  if (files.some(file => !['added', 'modified'].includes(file.status) || file.previous_filename)) {
    errors.push('交付 PR 只能新增或修改文件，不能删除、移动或重命名文件。');
  }
  const root = bugDir(task);
  const versions = `xiangshan-course/docs/${task.course}/VERSIONS.md`;
  const actual = files.map(file => file.filename.match(/^xiangshan-course\/docs\/[^/]+\/xiangshan-issue-[1-9]\d*\//)?.[0]).find(Boolean);
  if (!errors.length && actual && actual !== root &&
      files.every(file => insideDir(file.filename, actual) || file.filename === versions) &&
      !bugDocumentErrors(files, actual, `xiangshan-course/docs/${actual.split('/')[2]}/VERSIONS.md`).length) {
    return [`交付材料目录应为 \`${root}\`。请将本次提交的文件从 \`${actual}\` 移到 \`${root}\`，更新 PR 后回到 Issue #${task.number} 重新评论 \`/complete #${pr.number ?? '交付PR号'}\`。`];
  }
  return errors.concat(bugDocumentErrors(files, root, versions));
}

function documentErrors(files, root) {
  const errors = [];
  const required = DOCUMENTS.map(name => root + name);
  if (files.some(({filename}) => !required.includes(filename) &&
    !(filename.startsWith(root + 'assets/') && filename.split('/').every(p => p && p !== '.' && p !== '..')))) {
    errors.push(`请只提交 ${root} 下的三份指定文档和 assets/ 内的证据文件。`);
  }
  for (const path of required) {
    const file = files.find(f => f.filename === path);
    if (!file) {
      errors.push(`缺少交付文档：${path}。`);
    } else if (!(file.additions > 0) || (file.patch != null && !/^\+[^\r\n]*\S/m.test(file.patch))) {
      errors.push(`请在 ${path} 中提交非空的分析内容。`);
    }
  }
  return errors;
}

function verdicts(body) {
  const results = new Map();
  for (const line of (body || '').split(/\r?\n/)) {
    const match = line.trim().match(/^(?:[-*+]\s+)?0([123])\s*[:：]\s*(通过[。.]?|补充.*)$/u);
    if (!match) continue;
    const index = Number(match[1]) - 1;
    // A conflicting verdict in the same review must not silently clear a request.
    if (results.get(index) !== '补充') results.set(index, match[2].slice(0, 2));
  }
  return results;
}

function reviewSummary({reviews, head, claimant, maintainers}) {
  const allowed = new Set(maintainers.map(login));
  allowed.delete(login(claimant));
  const latest = new Map();
  const stale = new Set();
  // pulls.listReviews supplies reviews in chronological order. A comment is
  // not a decision; a dismissed decision must not resurrect an older vote.
  for (const review of reviews) {
    const who = login(review.user?.login);
    if (!who || !allowed.has(who)) continue;
    if (!['APPROVED', 'CHANGES_REQUESTED', 'DISMISSED'].includes(review.state)) continue;
    const decisions = verdicts(review.body);
    if (!head || review.commit_id !== head) {
      if (review.state !== 'DISMISSED') for (const i of decisions.keys()) stale.add(i);
      continue;
    }
    latest.set(who, {review, decisions});
  }

  const counts = [0, 0, 0];
  const changes = new Set();
  const approved = [];
  let blocked = false;
  for (const {review, decisions} of latest.values()) {
    if (review.state === 'DISMISSED') continue;
    if (review.state === 'CHANGES_REQUESTED') blocked = true;
    else approved.push(review.user.login);
    for (const [i, verdict] of decisions) {
      if (verdict === '补充') changes.add(i);
      else counts[i]++;
    }
  }
  const items = counts.map((count, i) => {
    if (changes.has(i)) return '待补充';
    if (count >= (i === 2 ? 2 : 1)) return '通过';
    return stale.has(i) ? '待复核' : '待审核';
  });
  return {items, approved, blocked, ready: !blocked && approved.length >= 2 && items.every(s => s === '通过')};
}

// Bug tasks accept any non-empty deliverable set; two reviewers must approve the current head.
function bugSummary({reviews, head, claimant, maintainers}) {
  const allowed = new Set(maintainers.map(login));
  allowed.delete(login(claimant));
  const latest = new Map();
  for (const review of reviews) {
    const who = login(review.user?.login);
    if (!who || !allowed.has(who)) continue;
    if (!['APPROVED', 'CHANGES_REQUESTED', 'DISMISSED'].includes(review.state)) continue;
    if (!head || review.commit_id !== head) continue;
    latest.set(who, review);
  }
  const approved = [];
  let blocked = false;
  for (const review of latest.values()) {
    if (review.state === 'DISMISSED') continue;
    if (review.state === 'CHANGES_REQUESTED') blocked = true;
    else approved.push(review.user.login);
  }
  const ready = !blocked && approved.length >= 2;
  return {items: [blocked ? '待补充' : ready ? '通过' : '待审核'], approved, blocked, ready};
}

module.exports = {DOCUMENTS, validateDelivery, validateBugDelivery, reviewSummary, bugSummary, reviewDir, bugDir};
