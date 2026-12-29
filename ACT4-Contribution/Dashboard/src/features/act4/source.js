// Keep the validators and the exact state they describe together. Never apply a
// live delta to the embedded snapshot or to a different /api/state response.
export async function fetchAct4(staticMode, previous, signal) {
  const headers = {}
  if (previous?.etag) headers['If-None-Match'] = previous.etag
  else if (previous?.modified) headers['If-Modified-Since'] = previous.modified

  const response = await fetch(staticMode ? './state.json' : '/api/act4?delta=1', {
    cache: 'no-store', headers, signal,
  })
  if (response.status === 304 && previous) return previous
  if (!response.ok) throw new Error(`ACT4 同步失败（HTTP ${response.status}）`)
  const value = await response.json()
  let state = staticMode ? value.act4 : value
  if (!staticMode && value.changes) {
    const tests = value.changes.length ? previous.state.tests.slice() : previous.state.tests
    for (const [index, test] of value.changes) tests[index] = test
    state = {meta: value.meta, summary: value.summary, tests}
  }
  if (!Array.isArray(state?.tests)) throw new Error('缺少 ACT4 测试结果')
  return {
    state,
    etag: response.headers.get('ETag'),
    modified: response.headers.get('Last-Modified'),
  }
}
