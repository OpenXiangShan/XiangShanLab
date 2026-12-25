import {readFile} from 'node:fs/promises'

const baselineUrl = new URL('../data/todos.json', import.meta.url)

export async function loadTodoBaseline() {
  const value = JSON.parse(await readFile(baselineUrl, 'utf8'))
  const {live, ...meta} = value.meta
  return {...value, meta: {...meta, source: 'git-baseline'}}
}
