import test from 'node:test'
import assert from 'node:assert/strict'
import { parseInlineMarkdown, parseMarkdown } from '../src/features/bug/markdown.js'

test('parses inline markdown and filters unsafe link targets', () => {
  const tokens = parseInlineMarkdown('a `b` **c** *d* ~~e~~ [f](https://x.y) [g](javascript:alert(1)) <https://a.b/c> \\*x\\*')
  assert.deepEqual(tokens, [
    { type: 'text', value: 'a ' },
    { type: 'code', value: 'b' },
    { type: 'text', value: ' ' },
    { type: 'strong', children: [{ type: 'text', value: 'c' }] },
    { type: 'text', value: ' ' },
    { type: 'em', children: [{ type: 'text', value: 'd' }] },
    { type: 'text', value: ' ' },
    { type: 'strike', children: [{ type: 'text', value: 'e' }] },
    { type: 'text', value: ' ' },
    { type: 'link', href: 'https://x.y', children: [{ type: 'text', value: 'f' }] },
    { type: 'text', value: ' ' },
    { type: 'link', href: null, children: [{ type: 'text', value: 'g' }] },
    { type: 'text', value: ' ' },
    { type: 'link', href: 'https://a.b/c', children: [{ type: 'text', value: 'https://a.b/c' }] },
    { type: 'text', value: ' *x*' },
  ])
})

test('keeps unmatched markers as text', () => {
  assert.deepEqual(parseInlineMarkdown('a * b ** c `d'), [{ type: 'text', value: 'a * b ** c `d' }])
})

test('parses headings, paragraphs, code, lists, tables, quotes, and rules', () => {
  const source = [
    '# Title',
    '',
    'Paragraph **bold**',
    'line two',
    '',
    '```bash',
    'make run',
    '```',
    '',
    '- [ ] one',
    '  - nested',
    '- [x] two',
    '',
    '| A | B |',
    '| --- | --- |',
    '| 1 | **2** |',
    '',
    '> quote',
    '>',
    '> second',
    '',
    '---',
  ].join('\n')
  const blocks = parseMarkdown(source)
  assert.deepEqual(blocks.map(block => block.type), ['heading', 'paragraph', 'code', 'list', 'table', 'quote', 'hr'])
  assert.equal(blocks[0].level, 1)
  assert.equal(blocks[1].inline[0].value, 'Paragraph ')
  assert.deepEqual(blocks[2], { type: 'code', lang: 'bash', text: 'make run' })
  assert.equal(blocks[3].ordered, false)
  assert.deepEqual(blocks[3].items.map(item => [item.level, item.checkbox]), [[0, false], [1, null], [0, true]])
  assert.deepEqual(blocks[4].head[0], [{ type: 'text', value: 'A' }])
  assert.equal(blocks[4].rows[0][1][0].type, 'strong')
  assert.deepEqual(blocks[5].blocks.map(block => block.type), ['paragraph', 'paragraph'])
})
