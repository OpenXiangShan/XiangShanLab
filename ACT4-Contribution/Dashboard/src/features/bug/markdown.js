const LIST_RE = /^(\s*)([-*+]|\d+[.)])\s+(.*)$/
const SAFE_LINK = /^(https?:\/\/|mailto:)/i

function splitRow(line) {
  let text = line.trim()
  if (text.startsWith('|')) text = text.slice(1)
  if (text.endsWith('|') && !text.endsWith('\\|')) text = text.slice(0, -1)
  const cells = []
  let current = ''
  for (let i = 0; i < text.length; i++) {
    const ch = text[i]
    if (ch === '\\' && text[i + 1] === '|') {
      current += '|'
      i++
      continue
    }
    if (ch === '|') {
      cells.push(current.trim())
      current = ''
      continue
    }
    current += ch
  }
  cells.push(current.trim())
  return cells
}

function isTableSeparator(line) {
  if (!line.includes('|')) return false
  const cells = splitRow(line)
  return cells.length > 0 && cells.every(cell => /^:?-{3,}:?$/.test(cell))
}

function isBlockStart(lines, index) {
  const line = lines[index]
  if (!line.trim()) return true
  if (/^#{1,6}\s+/.test(line)) return true
  if (/^\s*(`{3,}|~{3,})/.test(line)) return true
  if (/^\s*>/.test(line)) return true
  if (/^\s*([-*_])(?:\s*\1){2,}\s*$/.test(line)) return true
  if (LIST_RE.test(line)) return true
  if (line.includes('|') && index + 1 < lines.length && isTableSeparator(lines[index + 1])) return true
  return false
}

function parseList(lines, start) {
  const items = []
  let ordered = null
  let i = start
  while (i < lines.length) {
    const line = lines[i]
    if (!line.trim()) {
      let next = i + 1
      while (next < lines.length && !lines[next].trim()) next++
      if (next < lines.length && (LIST_RE.test(lines[next]) || /^\s{2,}\S/.test(lines[next]))) {
        i = next
        continue
      }
      break
    }
    const match = line.match(LIST_RE)
    if (match) {
      if (ordered === null) ordered = /^\d/.test(match[2])
      const indent = match[1].replace(/\t/g, '  ').length
      let text = match[3]
      let checkbox = null
      const task = text.match(/^\[([ xX])\]\s+(.*)$/)
      if (task) {
        checkbox = task[1].toLowerCase() === 'x'
        text = task[2]
      }
      items.push({ level: Math.min(3, Math.floor(indent / 2)), checkbox, text })
      i++
      continue
    }
    if (items.length && /^\s+/.test(line)) {
      items[items.length - 1].text += '\n' + line.trim()
      i++
      continue
    }
    break
  }
  return {
    block: {
      type: 'list',
      ordered: Boolean(ordered),
      items: items.map(item => ({
        level: item.level,
        checkbox: item.checkbox,
        inline: parseInline(item.text),
      })),
    },
    next: i,
  }
}

function parseBlocks(lines) {
  const blocks = []
  let i = 0
  while (i < lines.length) {
    const line = lines[i]
    if (!line.trim()) {
      i++
      continue
    }

    const fence = line.match(/^\s*(`{3,}|~{3,})\s*([\w-]*)\s*$/)
    if (fence) {
      const marker = fence[1]
      const char = marker[0]
      const length = marker.length
      const code = []
      let j = i + 1
      while (j < lines.length) {
        const close = lines[j].match(/^\s*(`{3,}|~{3,})\s*$/)
        if (close && close[1][0] === char && close[1].length >= length) break
        code.push(lines[j])
        j++
      }
      blocks.push({ type: 'code', lang: fence[2] || '', text: code.join('\n') })
      i = j < lines.length ? j + 1 : j
      continue
    }

    const heading = line.match(/^(#{1,6})\s+(.*?)\s*#*\s*$/)
    if (heading) {
      blocks.push({ type: 'heading', level: heading[1].length, inline: parseInline(heading[2]) })
      i++
      continue
    }

    if (/^\s*([-*_])(?:\s*\1){2,}\s*$/.test(line)) {
      blocks.push({ type: 'hr' })
      i++
      continue
    }

    if (/^\s*>/.test(line)) {
      const inner = []
      while (i < lines.length && /^\s*>/.test(lines[i])) {
        inner.push(lines[i].replace(/^\s*>\s?/, ''))
        i++
      }
      blocks.push({ type: 'quote', blocks: parseBlocks(inner) })
      continue
    }

    if (line.includes('|') && i + 1 < lines.length && isTableSeparator(lines[i + 1])) {
      const head = splitRow(line)
      const rows = []
      let j = i + 2
      while (j < lines.length && lines[j].trim() && lines[j].includes('|')) {
        const cells = splitRow(lines[j])
        rows.push(head.map((_, index) => parseInline(cells[index] || '')))
        j++
      }
      blocks.push({ type: 'table', head: head.map(cell => parseInline(cell)), rows })
      i = j
      continue
    }

    if (LIST_RE.test(line)) {
      const result = parseList(lines, i)
      blocks.push(result.block)
      i = result.next
      continue
    }

    const paragraph = [line]
    i++
    while (i < lines.length && !isBlockStart(lines, i)) {
      paragraph.push(lines[i])
      i++
    }
    blocks.push({ type: 'paragraph', inline: parseInline(paragraph.join('\n')) })
  }
  return blocks
}

function findLink(text, start) {
  let i = start + 1
  let depth = 0
  let labelEnd = -1
  for (; i < text.length; i++) {
    const ch = text[i]
    if (ch === '\\') {
      i++
      continue
    }
    if (ch === '[') depth++
    else if (ch === ']') {
      if (depth === 0) {
        labelEnd = i
        break
      }
      depth--
    }
  }
  if (labelEnd === -1 || text[labelEnd + 1] !== '(') return null
  let j = labelEnd + 2
  let parens = 0
  let urlEnd = -1
  for (; j < text.length; j++) {
    const ch = text[j]
    if (ch === '\\') {
      j++
      continue
    }
    if (ch === '(') parens++
    else if (ch === ')') {
      if (parens === 0) {
        urlEnd = j
        break
      }
      parens--
    }
  }
  if (urlEnd === -1) return null
  const label = text.slice(start + 1, labelEnd)
  let url = text.slice(labelEnd + 2, urlEnd).trim()
  const titled = url.match(/^(\S+)\s+["'(].*["')]$/)
  if (titled) url = titled[1]
  return { label, url, end: urlEnd + 1 }
}

function parseInline(text, depth = 0) {
  if (!text) return []
  if (depth > 8) return [{ type: 'text', value: text }]
  const tokens = []
  let buffer = ''
  let i = 0
  const flush = () => {
    if (buffer) {
      tokens.push({ type: 'text', value: buffer })
      buffer = ''
    }
  }

  while (i < text.length) {
    const ch = text[i]

    if (ch === '\\' && i + 1 < text.length) {
      buffer += text[i + 1]
      i += 2
      continue
    }

    if (ch === '`') {
      let run = 1
      while (text[i + run] === '`') run++
      const marker = '`'.repeat(run)
      const end = text.indexOf(marker, i + run)
      if (end !== -1) {
        flush()
        tokens.push({ type: 'code', value: text.slice(i + run, end).trim() })
        i = end + run
        continue
      }
      buffer += marker
      i += run
      continue
    }

    if (ch === '<') {
      const auto = text.slice(i).match(/^<((?:https?:\/\/|mailto:)[^\s<>]+)>/i)
      if (auto) {
        flush()
        tokens.push({
          type: 'link',
          href: auto[1],
          children: [{ type: 'text', value: auto[1] }],
        })
        i += auto[0].length
        continue
      }
    }

    if (ch === '!' && text[i + 1] === '[') {
      const link = findLink(text, i + 1)
      if (link) {
        flush()
        const href = SAFE_LINK.test(link.url) ? link.url : null
        tokens.push({
          type: 'link',
          href,
          image: true,
          children: [{ type: 'text', value: link.label || '图片' }],
        })
        i = link.end
        continue
      }
    }

    if (ch === '[') {
      const link = findLink(text, i)
      if (link) {
        flush()
        tokens.push({
          type: 'link',
          href: SAFE_LINK.test(link.url) ? link.url : null,
          children: parseInline(link.label, depth + 1),
        })
        i = link.end
        continue
      }
    }

    if (text.startsWith('**', i)) {
      const end = text.indexOf('**', i + 2)
      if (end > i + 2) {
        flush()
        tokens.push({ type: 'strong', children: parseInline(text.slice(i + 2, end), depth + 1) })
        i = end + 2
        continue
      }
    }

    if (text.startsWith('~~', i)) {
      const end = text.indexOf('~~', i + 2)
      if (end > i + 2) {
        flush()
        tokens.push({ type: 'strike', children: parseInline(text.slice(i + 2, end), depth + 1) })
        i = end + 2
        continue
      }
    }

    if (ch === '*' && text[i + 1] !== '*') {
      const end = text.indexOf('*', i + 1)
      if (end > i + 1 && text[end + 1] !== '*') {
        flush()
        tokens.push({ type: 'em', children: parseInline(text.slice(i + 1, end), depth + 1) })
        i = end + 1
        continue
      }
    }

    if (ch === '\n') {
      flush()
      tokens.push({ type: 'break' })
      i++
      continue
    }

    buffer += ch
    i++
  }
  flush()
  return tokens
}

export function parseMarkdown(source) {
  const text = String(source || '').replace(/\r\n?/g, '\n')
  return parseBlocks(text.split('\n'))
}

export function parseInlineMarkdown(source) {
  return parseInline(String(source || '').replace(/\r\n?/g, '\n'))
}
