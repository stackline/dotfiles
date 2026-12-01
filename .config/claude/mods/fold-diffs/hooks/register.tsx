import type { Register } from 'claude-code'

type Hunk = { lines: string[] }
type DiffOutput = {
  filePath?: string
  type?: 'create' | 'update'
  content?: string
  originalFile?: string | null
  structuredPatch: Hunk[]
  staged?: boolean
}

const HINT = '(ctrl+o to expand)'

const plural = (count: number, noun: string) => `${count} ${noun}${count === 1 ? '' : 's'}`

const isDiffOutput = (output: unknown): output is DiffOutput =>
  typeof output === 'object' &&
  output !== null &&
  Array.isArray((output as { structuredPatch?: unknown }).structuredPatch)

// Same count as the built-in "Wrote N lines": a trailing newline ends the last line.
const countLines = (text: string) =>
  text === '' ? 0 : text.split('\n').length - (text.endsWith('\n') ? 1 : 0)

const countChanges = (hunks: Hunk[]) => {
  let added = 0
  let removed = 0

  for (const hunk of hunks) {
    for (const line of hunk.lines) {
      if (line.startsWith('+')) added += 1
      else if (line.startsWith('-')) removed += 1
    }
  }

  return { added, removed }
}

// Returns undefined when the built-in block should be drawn as is.
// Wording follows the built-in summaries ("Added N lines, removed M lines", "Wrote N lines").
const summarize = (output: DiffOutput) => {
  // The built-in shows "/plan to preview" for plan files instead of a diff.
  if (output.filePath?.includes('/.claude/plans/')) {
    return undefined
  }

  const content = output.content ?? ''

  if (output.type === 'create') {
    return `Wrote ${plural(countLines(content), 'line')} ${HINT}`
  }

  if (output.structuredPatch.length === 0) {
    // The previous content was too large to diff: the whole file was replaced.
    if (output.type === 'update' && output.originalFile === null && content !== '') {
      return `Wrote ${plural(countLines(content), 'line')}, previous content replaced, no diff shown ${HINT}`
    }

    return undefined
  }

  const { added, removed } = countChanges(output.structuredPatch)
  const parts: string[] = []

  if (added > 0) {
    parts.push(`Added ${plural(added, 'line')}`)
  }

  if (removed > 0) {
    parts.push(`${added > 0 ? 'removed' : 'Removed'} ${plural(removed, 'line')}`)
  }

  return parts.length === 0 ? undefined : `${parts.join(', ')} ${HINT}`
}

export const register: Register = on => {
  on(
    'ui.render',
    { component: 'ToolResult', surface: 'terminal', props: { tool: ['Edit', 'Write'] } },
    async ($, e, next) => {
      const output = e.props.output
      const summary =
        e.props.isExpanded === false &&
        !e.props.isErrored &&
        isDiffOutput(output) &&
        output.staged !== true
          ? summarize(output)
          : undefined

      if (summary === undefined) {
        return next(e)
      }

      const { Box, Text } = $.ui.resolve(e)

      // Glyph and text in separate cells, as the built-in rows do, so a wrapped line stays indented.
      return (
        <Box flexDirection="row">
          <Text dimColor>{'  ⎿  '}</Text>
          <Text dimColor>{summary}</Text>
        </Box>
      )
    },
  )
}
