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

export function artifactUrl(path) {
  return new URL(`./act4-artifacts/${path}`, document.baseURI).href
}

export async function fetchAct4Analysis() {
  const response = await fetch(artifactUrl('act4-analysis.json'), {cache: 'no-store'})
  if (!response.ok) throw new Error(`分析结果加载失败（HTTP ${response.status}）`)
  return response.json()
}

export async function fetchArtifactJson(path) {
  const response = await fetch(artifactUrl(path), {cache: 'no-store'})
  if (!response.ok) throw new Error(`详情加载失败（HTTP ${response.status}）`)
  return response.json()
}

export async function fetchArtifactText(path) {
  const response = await fetch(artifactUrl(path), {cache: 'no-store'})
  if (!response.ok) throw new Error(`文本加载失败（HTTP ${response.status}）`)
  return response.text()
}

async function gunzipResponse(response) {
  if (!response.ok) throw new Error(`资源加载失败（HTTP ${response.status}）`)
  if (typeof DecompressionStream === 'undefined') throw new Error('当前浏览器不支持 gzip 解压，请直接下载 .gz 文件')
  return new Response(response.body.pipeThrough(new DecompressionStream('gzip')))
}

export async function fetchGzipText(path) {
  const response = await fetch(artifactUrl(path), {cache: 'no-store'})
  const decoded = await gunzipResponse(response)
  return decoded.text()
}

export async function downloadGzipFile(path, filename) {
  const response = await fetch(artifactUrl(path))
  const blob = await (await gunzipResponse(response)).blob()
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  link.click()
  URL.revokeObjectURL(url)
}
