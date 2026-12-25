'use strict';

// Never derive repositories, branch prefixes or commit IDs from Issue text.
const upstream = {owner:'riscv', repo:'riscv-arch-test'};
const community = {owner:'XiangShanLab', repo:'riscv-arch-test'};
const main = 'heads/act4';

function taskBranch(number) {
  if (!Number.isSafeInteger(number) || number < 1) throw new Error('无效的 XiangShanLab 任务单号');
  return `task-${number}`;
}

function commit({data}, ref) {
  if (data?.ref !== `refs/${ref}` || data.object?.type !== 'commit' || !/^[0-9a-f]{40}$/.test(data.object.sha)) {
    throw new Error(`无法核对 ${ref} 的提交`);
  }
  return data.object.sha;
}

function requireWriter(writer) {
  if (!writer) throw new Error('缺少 ACT4_FORK_TOKEN，无法写入香山团队仓库');
}

async function syncFork(reader, writer) {
  const current = commit(await reader.getRef({...community, ref:main}), main);
  const sha = commit(await reader.getRef({...upstream, ref:main}), main);
  if (current === sha) return sha;
  requireWriter(writer);
  // GitHub checks ancestry atomically. Never merge or reset a diverged fork.
  const result = await writer.updateRef({...community, ref:main, sha, force:false});
  if (commit(result, main) !== sha) throw new Error('团队 act4 未快进到预期的上游提交');
  return sha;
}

async function ensureTaskBranch(reader, writer, number) {
  const ref = `heads/${taskBranch(number)}`;
  const read = async () => commit(await reader.getRef({...community, ref}), ref);
  try {
    return await read(); // Claims, retries and reassignments must preserve existing work.
  } catch (error) {
    if (error.status !== 404) throw error;
  }
  requireWriter(writer);
  const sha = await syncFork(reader, writer);
  try {
    const result = await writer.createRef({...community, ref:`refs/${ref}`, sha});
    if (commit(result, ref) !== sha) throw new Error(`无法核对新建的 ${ref} 分支`);
    return sha;
  } catch (error) {
    // Another run can create the same branch between our GET and POST.
    if (![409,422].includes(error.status)) throw error;
    try { return await read(); } catch { throw error; }
  }
}

// Only these two writes use the separate fork credential. Never forward it on a redirect.
function forkWriter(token) {
  if (!token) return;
  const url = `https://api.github.com/repos/${community.owner}/${community.repo}/git/refs`;
  async function write(method, suffix, body) {
    const response = await fetch(url+suffix, {
      method, redirect:'error', signal:AbortSignal.timeout(30000),
      headers:{authorization:`Bearer ${token}`,accept:'application/vnd.github+json','content-type':'application/json'},
      body:JSON.stringify(body),
    });
    if (!response.ok) {
      const {status} = response;
      const why = [409,422].includes(status) ? '请检查分支冲突、快进条件和目标提交' :
        [401,403,404].includes(status) ? '请检查 ACT4_FORK_TOKEN 的仓库写权限和分支保护规则' : '请稍后重试';
      throw Object.assign(new Error(`写入香山团队仓库失败（HTTP ${status}），${why}`),{status});
    }
    return {data:await response.json()};
  }
  return {
    updateRef:({sha})=>write('PATCH',`/${main}`,{sha,force:false}),
    createRef:({ref,sha})=>write('POST','',{ref,sha}),
  };
}

module.exports = {upstream, community, taskBranch, syncFork, ensureTaskBranch, forkWriter};
