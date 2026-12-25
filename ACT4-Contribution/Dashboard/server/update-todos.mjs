import {writeFile} from 'node:fs/promises'
import {fetchTodoCatalog} from './todos.mjs'

const value=await fetchTodoCatalog()
await writeFile(new URL('../data/todos.json',import.meta.url),JSON.stringify(value,null,2)+'\n')
console.log(`TODO catalog: ${value.community.length} community items, ${value.openIssues.length} open issues, ${value.code.length} code markers at ${value.meta.revision.slice(0,8)}`)
