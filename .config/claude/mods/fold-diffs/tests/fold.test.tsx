import { expect, test } from 'claude-code/testing'

const hunk = (lines: string[]) => ({ oldStart: 1, oldLines: 1, newStart: 1, newLines: 1, lines })

const base = { tool_use_id: 'toolu_1', isErrored: false }

const cases: Array<[string, Record<string, unknown>, string | null]> = [
  [
    'edit two hunks',
    {
      ...base,
      tool: 'Edit',
      isExpanded: false,
      output: {
        filePath: '/a', oldString: 'x', newString: 'y', originalFile: 'x', userModified: false, replaceAll: true,
        structuredPatch: [hunk([' a', '-x', '+y', '\\ No newline at end of file']), hunk(['-x', '+y', '+z'])],
      },
    },
    'Added 3 lines, removed 2 lines (ctrl+o to expand)',
  ],
  [
    'edit expanded',
    { ...base, tool: 'Edit', isExpanded: true, output: { filePath: '/a', oldString: 'x', newString: 'y', originalFile: 'x', userModified: false, replaceAll: false, structuredPatch: [hunk(['-x', '+y'])] } },
    null,
  ],
  [
    'edit isExpanded absent',
    { ...base, tool: 'Edit', output: { filePath: '/a', oldString: 'x', newString: 'y', originalFile: 'x', userModified: false, replaceAll: false, structuredPatch: [hunk(['-x', '+y'])] } },
    null,
  ],
  ['write create empty', { ...base, tool: 'Write', isExpanded: false, output: { type: 'create', filePath: '/a', content: '', structuredPatch: [], originalFile: null } }, 'Wrote 0 lines (ctrl+o to expand)'],
  ['write create crlf', { ...base, tool: 'Write', isExpanded: false, output: { type: 'create', filePath: '/a', content: 'a\r\nb\r\n', structuredPatch: [], originalFile: null } }, 'Wrote 2 lines (ctrl+o to expand)'],
  ['write replaced', { ...base, tool: 'Write', isExpanded: false, output: { type: 'update', filePath: '/a', content: 'a\nb', structuredPatch: [], originalFile: null } }, 'Wrote 2 lines, previous content replaced, no diff shown (ctrl+o to expand)'],
  ['write no change', { ...base, tool: 'Write', isExpanded: false, output: { type: 'update', filePath: '/a', content: 'a', structuredPatch: [], originalFile: 'a' } }, null],
  ['errored', { ...base, tool: 'Edit', isExpanded: false, isErrored: true, output: 'Error: x' }, null],
  ['staged', { ...base, tool: 'Write', isExpanded: false, output: { type: 'create', filePath: '/a', content: 'a', structuredPatch: [], originalFile: null, staged: true } }, null],
  ['edit add only', { ...base, tool: 'Edit', isExpanded: false, output: { filePath: '/a', structuredPatch: [hunk(['+y'])] } }, 'Added 1 line (ctrl+o to expand)'],
  ['edit remove only', { ...base, tool: 'Edit', isExpanded: false, output: { filePath: '/a', structuredPatch: [hunk(['-x', '-y'])] } }, 'Removed 2 lines (ctrl+o to expand)'],
  ['plan file', { ...base, tool: 'Write', isExpanded: false, output: { type: 'create', filePath: '/Users/u/.claude/plans/p.md', content: 'a', structuredPatch: [], originalFile: null } }, null],
  ['bash', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'x', stderr: '', interrupted: false } }, null],
]

for (const [name, props, expected] of cases) {
  for (const surface of ['terminal', 'desktop'] as const) {
    test(`${name} on ${surface}`, async ($, on) => {
      on('ui.render', ($, e) => {
        const { Text } = $.ui.resolve(e)
        return <Text>engine</Text>
      })
      const ui = await $.ui.mount({ plugin: 'fold-diffs', surface, component: 'ToolResult', props: props as never })
      const text = (await ui.findAll({ type: 'Text' })).map(t => t.text).join('')
      console.log(`[${surface}] ${name}: ${JSON.stringify(text)}`)
      if (surface === 'terminal' && expected !== null) {
        expect(text).toBe(`  ⎿  ${expected}`)
      } else {
        expect(text).toBe('engine')
      }
      await ui.unmount()
    })
  }
}
