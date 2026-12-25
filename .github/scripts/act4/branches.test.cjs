'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {syncFork,ensureTaskBranch,forkWriter} = require('./branches.cjs');

const fork = {owner:'XiangShanLab',repo:'riscv-arch-test'};
const base = 'a'.repeat(40), latest = 'b'.repeat(40), work = 'c'.repeat(40);
const error = status => Object.assign(new Error(`GitHub ${status}`),{status});
const response = (ref,sha) => ({data:{ref:`refs/${ref}`,object:{type:'commit',sha}}});

// Only the fork is writable. Keep task commits distinct from both act4 tips.
function pilot() {
  const refs = new Map([['heads/act4',base]]);
  const writes = [];
  const upstream = {sha:latest};
  const reader = {async getRef({owner,repo,ref}) {
    assert.equal(repo,fork.repo);
    if(owner==='riscv') {
      assert.equal(ref,'heads/act4');
      return response(ref,upstream.sha);
    }
    assert.equal(owner,fork.owner);
    if(!refs.has(ref)) throw error(404);
    return response(ref,refs.get(ref));
  }};
  const writer = {
    async updateRef(args) {
      writes.push(args);
      assert.deepEqual(args,{...fork,ref:'heads/act4',sha:upstream.sha,force:false});
      if(refs.get(args.ref)===work) throw error(422); // divergent fork
      refs.set(args.ref,args.sha);
      return response(args.ref,args.sha);
    },
    async createRef(args) {
      writes.push(args);
      const ref = args.ref.slice('refs/'.length);
      assert.deepEqual(args,{...fork,ref:`refs/${ref}`,sha:refs.get('heads/act4')});
      if(refs.has(ref)) throw error(422);
      refs.set(ref,args.sha);
      return response(ref,args.sha);
    },
  };
  return {reader,writer,refs,writes,upstream};
}

test('act4 只快进到上游提交，再次同步无需写入',async ()=>{
  const {reader,writer,refs,writes} = pilot();
  assert.equal(await syncFork(reader,writer),latest);
  assert.equal(refs.get('heads/act4'),latest);
  assert.equal(await syncFork(reader,writer),latest);
  assert.deepEqual(writes,[{...fork,ref:'heads/act4',sha:latest,force:false}]);
});

test('每个新任务从当时的最新 act4 创建，不混入其他任务的改动',async ()=>{
  const {reader,writer,refs,writes,upstream} = pilot();
  assert.equal(await ensureTaskBranch(reader,writer,217),latest);
  refs.set('heads/task-217',work);
  upstream.sha = 'd'.repeat(40);
  assert.equal(await ensureTaskBranch(reader,writer,218),upstream.sha);
  assert.equal(refs.get('heads/task-217'),work);
  assert.equal(refs.get('heads/task-218'),upstream.sha);
  assert.deepEqual(writes.map(x=>x.ref),['heads/act4','refs/heads/task-217','heads/act4','refs/heads/task-218']);
});

test('重新处理已有任务时保留分支上的提交，不需要写权限',async ()=>{
  const {reader,writer,refs,writes} = pilot();
  refs.set('heads/task-217',work);
  assert.equal(await ensureTaskBranch(reader,writer,217),work);
  assert.equal(await ensureTaskBranch(reader,undefined,217),work);
  assert.deepEqual(writes,[]);
});

test('act4 有独有提交无法快进：不强推、不从旧基线建任务分支',async ()=>{
  const {reader,writer,refs,writes} = pilot();
  refs.set('heads/act4',work);
  await assert.rejects(ensureTaskBranch(reader,writer,217));
  assert.deepEqual(writes,[{...fork,ref:'heads/act4',sha:latest,force:false}]);
  assert.deepEqual([...refs],[['heads/act4',work]]);
});

test('创建时遇到并发写入：重读任务分支，保留先到的提交',async ()=>{
  const {reader,writer,refs,writes} = pilot();
  const create = writer.createRef;
  writer.createRef = args=>{
    refs.set('heads/task-217',work);
    return create(args);
  };
  assert.equal(await ensureTaskBranch(reader,writer,217),work);
  assert.equal(refs.get('heads/task-217'),work);
  assert.deepEqual(writes.map(x=>x.ref),['heads/act4','refs/heads/task-217']);
});

test('创建失败且重读仍无分支，不能将 422 当作成功',async ()=>{
  const {reader,writer,refs} = pilot();
  writer.createRef = async ()=>{throw error(422);};
  await assert.rejects(ensureTaskBranch(reader,writer,217));
  assert.equal(refs.has('heads/task-217'),false);
});

test('权限、上游读取或任务分支查询失败时不写入',async ()=>{
  for(const [owner,ref,status] of [['XiangShanLab','heads/task-217',403],['riscv','heads/act4',404],['riscv','heads/act4',503]]) {
    const {reader,writer,writes} = pilot();
    const read = reader.getRef;
    reader.getRef = async args=>{
      if(args.owner===owner && args.ref===ref) throw error(status);
      return read(args);
    };
    await assert.rejects(ensureTaskBranch(reader,writer,217));
    assert.deepEqual(writes,[]);
  }
});

test('上游返回的引用名称、对象类型或 SHA 异常时不允许写入',async ()=>{
  for(const data of [
    {ref:'refs/heads/other',object:{type:'commit',sha:latest}},
    {ref:'refs/heads/act4',object:{type:'tag',sha:latest}},
    {ref:'refs/heads/act4',object:{type:'commit',sha:'abc'}},
  ]) {
    const {reader,writer,writes} = pilot();
    const read = reader.getRef;
    reader.getRef = async args=>args.owner==='riscv' ? {data} : read(args);
    await assert.rejects(syncFork(reader,writer));
    assert.deepEqual(writes,[]);
  }
});

test('缺少写权限时不能报告已同步或已建分支',async ()=>{
  const {reader,refs} = pilot();
  await assert.rejects(syncFork(reader,undefined));
  refs.set('heads/act4',latest);
  await assert.rejects(ensureTaskBranch(reader,undefined,217));
  assert.equal(refs.has('heads/task-217'),false);
});

test('非法任务编号不能触发同步或创建分支',async ()=>{
  const {reader,writer,writes} = pilot();
  for(const n of [0,-1,1.5,NaN,Number.MAX_SAFE_INTEGER+1,'217/other',null,undefined]) {
    await assert.rejects(async ()=>ensureTaskBranch(reader,writer,n));
  }
  assert.deepEqual(writes,[]);
});

test('forkWriter 仅向团队仓库快进和建分支，缺少授权或请求失败时不误报成功',async t=>{
  const {reader} = pilot();
  const endpoint = 'https://api.github.com/repos/XiangShanLab/riscv-arch-test/git/refs';
  const calls = [];
  let failure;
  t.mock.method(globalThis,'fetch',async (url,options)=>{
    const body = JSON.parse(options.body);
    calls.push([options.method,url,body]);
    assert.equal(options.redirect,'error');
    assert.equal(options.headers.authorization,'Bearer mock-only');
    if (failure) return {ok:false,status:failure};
    const ref = options.method === 'PATCH' ? 'heads/act4' : 'heads/task-217';
    return {ok:true,json:async ()=>response(ref,body.sha).data};
  });
  await assert.rejects(ensureTaskBranch(reader,forkWriter(''),217),/缺少 ACT4_FORK_TOKEN/);
  assert.equal(calls.length,0);
  const writer = forkWriter('mock-only');
  assert.equal(await ensureTaskBranch(reader,writer,217),latest);
  assert.deepEqual(calls,[
    ['PATCH',`${endpoint}/heads/act4`,{sha:latest,force:false}],
    ['POST',endpoint,{ref:'refs/heads/task-217',sha:latest}],
  ]);
  for (const [status,hint] of [[403,/写权限/],[422,/快进条件/],[503,/稍后重试/]]) {
    calls.length = 0;
    failure = status;
    await assert.rejects(ensureTaskBranch(reader,writer,217),err=>{
      assert.equal(err.status,status);
      assert.match(err.message,hint);
      assert.doesNotMatch(err.message,/mock-only/);
      return true;
    });
    assert.deepEqual(calls.map(([method])=>method),['PATCH']);
  }
});
