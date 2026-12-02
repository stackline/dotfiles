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
  ['bash output', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a\nb\nc', stderr: '', interrupted: false } }, '3 lines of output (ctrl+o to expand)'],
  ['bash expanded', { ...base, tool: 'Bash', isExpanded: true, output: { stdout: 'a', stderr: '', interrupted: false } }, null],
  ['bash errored', { ...base, tool: 'Bash', isExpanded: false, isErrored: true, output: 'Exit code 1' }, null],
  ['bash no output', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: '', stderr: '', interrupted: false } }, null],
  ['bash no match', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: '', stderr: '', interrupted: false, returnCodeInterpretation: 'No matches found' } }, null],
  ['bash interrupted', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a', stderr: '', interrupted: true } }, null],
  ['bash background', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a', stderr: '', interrupted: false, backgroundTaskId: 'b1' } }, null],
  ['bash interpreted', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'x\ny', stderr: '', interrupted: false, returnCodeInterpretation: 'Files differ' } }, 'Files differ · 2 lines of output (ctrl+o to expand)'],
  ['bash pr', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'https://example.com/pr/7', stderr: '', interrupted: false, gitOperation: { pr: { number: 7, url: 'https://example.com/pr/7', action: 'created' } } } }, 'PR #7 created https://example.com/pr/7 · 1 line of output (ctrl+o to expand)'],
  ['bash commit and files', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'x', stderr: '', interrupted: false, gitOperation: { commit: { sha: '0123456789abcdef', kind: 'committed' } }, bashEditDiff: { files: [{}, {}], moreFiles: 1 } } }, 'committed 0123456 · 1 line of output · 3 files changed while it ran (ctrl+o to expand)'],
  ['bash persisted', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'head', stderr: '', interrupted: false, persistedOutputPath: '/x', persistedOutputSize: 2 * 1024 * 1024 } }, '2.0 MB of output, saved in full (ctrl+o to expand)'],
  ['bash one line', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'abc123', stderr: '', interrupted: false } }, null],
  ['bash sandbox note', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a\nb', stderr: 'git stopped at a path that the sandbox keeps read-only', interrupted: false } }, null],
  ['bash violations only', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a\nb', stderr: '<sandbox_violations>\nx\n</sandbox_violations>', interrupted: false } }, '2 lines of output (ctrl+o to expand)'],
  ['bash viewed image', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a\nb', stderr: '', interrupted: false, viewedImagePaths: ['/i.png'] } }, null],
  ['bash push only', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: '', stderr: '', interrupted: false, gitOperation: { push: { branch: 'main' } } } }, null],
  ['bash diff skipped no output', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: '', stderr: '', interrupted: false, bashEditDiff: { files: [], moreFiles: 0, skipped: true } } }, null],
  ['bash one file', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: '', stderr: '', interrupted: false, bashEditDiff: { files: [{}], moreFiles: 0 } } }, '1 file changed while it ran (ctrl+o to expand)'],
  ['bash cwd reset', { ...base, tool: 'Bash', isExpanded: false, output: { stdout: 'a\nb', stderr: 'Shell cwd was reset to /w', interrupted: false } }, '2 lines of output · Shell cwd was reset to /w (ctrl+o to expand)'],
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
      if (surface === 'terminal' && expected !== null) {
        expect(text).toBe(`  ⎿  ${expected}`)
      } else {
        expect(text).toBe('engine')
      }
      await ui.unmount()
    })
  }
}

// At 40 columns the command gets 28 cells before "…".
const rowCases: Array<[string, Record<string, unknown>, string]> = [
  ['row multi-line', { isExpanded: false, input: { command: 'cd /x; ls\ncat a' } }, 'cd /x; ls…'],
  ['row too wide', { isExpanded: false, input: { command: 'x'.repeat(40) } }, `${'x'.repeat(28)}…`],
  ['row wide characters', { isExpanded: false, input: { command: 'cat 日本語のフォルダ/assets/sql/a.sql' } }, 'cat 日本語のフォルダ/assets/…'],
  ['row fits', { isExpanded: false, input: { command: 'git status' } }, 'git status'],
  ['row fits to the cell', { isExpanded: false, input: { command: 'x'.repeat(28) } }, 'x'.repeat(28)],
  ['row one cell over', { isExpanded: false, input: { command: 'x'.repeat(29) } }, `${'x'.repeat(28)}…`],
  ['row emoji', { isExpanded: false, input: { command: `echo ${'✅'.repeat(20)}` } }, `echo ${'✅'.repeat(11)}…`],
  ['row crlf', { isExpanded: false, input: { command: 'ls\r\ncat a' } }, 'ls…'],
  ['row leading blank lines', { isExpanded: false, input: { command: '\n\nls -la\nfoo' } }, 'ls -la…'],
  ['row trimmed fits', { isExpanded: false, input: { command: '\nls\n' } }, 'ls'],
  ['row expanded', { isExpanded: true, input: { command: 'ls\nls' } }, 'ls\nls'],
  ['row isExpanded absent', { input: { command: 'ls\nls' } }, 'ls\nls'],
]

for (const [name, props, expected] of rowCases) {
  for (const surface of ['terminal', 'desktop'] as const) {
    test(`${name} on ${surface}`, async ($, on) => {
      on('ui.render', ($, e) => {
        const { Text } = $.ui.resolve(e)
        return <Text>{(e.props as { input: { command: string } }).input.command}</Text>
      })
      const ui = await $.ui.mount({
        plugin: 'fold-diffs', surface, component: 'ToolUse', viewport: { columns: 40, rows: 20 },
        props: { tool_use_id: 'toolu_1', tool: 'Bash', isRunning: false, isErrored: false, isInterrupted: false, ...props } as never,
      })
      const text = (await ui.findAll({ type: 'Text' })).map(t => t.text).join('')
      expect(text).toBe(surface === 'terminal' ? expected : (props.input as { command: string }).command)
      await ui.unmount()
    })
  }
}

test('row without viewport falls back to 80 columns', async ($, on) => {
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>{(e.props as { input: { command: string } }).input.command}</Text>
  })
  const ui = await $.ui.mount({
    plugin: 'fold-diffs', surface: 'terminal', component: 'ToolUse',
    props: { tool_use_id: 'toolu_1', tool: 'Bash', isRunning: false, isErrored: false, isInterrupted: false, isExpanded: false, input: { command: 'x'.repeat(100) } } as never,
  })
  const text = (await ui.findAll({ type: 'Text' })).map(t => t.text).join('')
  expect(text).toBe(`${'x'.repeat(68)}…`)
  await ui.unmount()
})
