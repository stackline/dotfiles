// To enable this mod, add this to ~/.claude/settings.json:
//
// ```
//   "env": {
//     "CLAUDE_CODE_PLUGIN_DIRS": "~/.config/claude/mods/fold-diffs"
//   }
// ```
//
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
type BashOutput = {
  stdout: string
  // On success this holds Claude Code's own notes (cwd reset, sandbox), not the command's stderr.
  stderr: string
  interrupted?: boolean
  isImage?: boolean
  backgroundTaskId?: string
  timedOutAfterMs?: number
  returnCodeInterpretation?: string
  persistedOutputPath?: string
  persistedOutputSize?: number
  gitOperation?: {
    commit?: { sha: string; kind: string }
    pr?: { number: number; url?: string; action: string }
  }
  bashEditDiff?: { files: unknown[]; moreFiles: number; unavailable?: true; skipped?: true }
  viewedImagePaths?: string[]
}

const HINT = '(ctrl+o to expand)'
const CWD_RESET = /Shell cwd was reset to [^\n]+/
// The built-in hides these blocks; any other note it draws in red, so it must stay visible.
const SANDBOX_VIOLATIONS = /<sandbox_violations>[\s\S]*?<\/sandbox_violations>/g

const plural = (count: number, noun: string) => `${count} ${noun}${count === 1 ? '' : 's'}`

const formatBytes = (bytes: number) =>
  bytes >= 1024 * 1024
    ? `${(bytes / (1024 * 1024)).toFixed(1)} MB`
    : `${Math.max(1, Math.round(bytes / 1024))} KB`

const isObject = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null

const isDiffOutput = (output: unknown): output is DiffOutput =>
  isObject(output) && Array.isArray(output.structuredPatch)

const isBashOutput = (output: unknown): output is BashOutput =>
  isObject(output) && typeof output.stdout === 'string' && typeof output.stderr === 'string'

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

// Each summarizer returns undefined when the built-in block should be drawn as is.
// Wording follows the built-in summaries ("Added N lines, removed M lines", "Wrote N lines").
const summarizeDiff = (output: DiffOutput) => {
  // The built-in shows "/plan to preview" for plan files instead of a diff.
  if (output.staged === true || output.filePath?.includes('/.claude/plans/')) {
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

const describeFileChanges = (diff: BashOutput['bashEditDiff']) => {
  if (diff === undefined) {
    return undefined
  }

  const changed = diff.files.length + diff.moreFiles

  if (changed > 0) {
    return `${plural(changed, 'file')} changed while it ran`
  }

  return diff.skipped || diff.unavailable ? 'file changes unknown' : undefined
}

const summarizeBash = (output: BashOutput) => {
  const notes = output.stderr.replace(SANDBOX_VIOLATIONS, '').replace(CWD_RESET, '').trim()

  // Keep the built-in block where it says something a count would hide.
  if (
    output.interrupted === true ||
    output.isImage === true ||
    output.backgroundTaskId !== undefined ||
    output.timedOutAfterMs !== undefined ||
    (output.viewedImagePaths?.length ?? 0) > 0 ||
    notes !== ''
  ) {
    return undefined
  }

  const fileChanges = describeFileChanges(output.bashEditDiff)
  const cwdReset = CWD_RESET.exec(output.stderr)?.[0]
  const git = output.gitOperation
  const hasChangedFiles =
    output.bashEditDiff !== undefined &&
    output.bashEditDiff.files.length + output.bashEditDiff.moreFiles > 0

  // The built-in already draws no output or a single line ("No matches found", a sha) in one row.
  if (
    countLines(output.stdout) <= 1 &&
    !output.persistedOutputPath &&
    !hasChangedFiles &&
    git?.pr === undefined &&
    git?.commit === undefined
  ) {
    return undefined
  }

  const parts: string[] = []

  if (output.returnCodeInterpretation) {
    parts.push(output.returnCodeInterpretation)
  }

  if (git?.pr) {
    parts.push(`PR #${git.pr.number} ${git.pr.action}${git.pr.url ? ` ${git.pr.url}` : ''}`)
  }

  if (git?.commit) {
    parts.push(`${git.commit.kind} ${git.commit.sha.slice(0, 7)}`)
  }

  if (output.persistedOutputPath && output.persistedOutputSize) {
    parts.push(`${formatBytes(output.persistedOutputSize)} of output, saved in full`)
  } else if (output.stdout !== '') {
    parts.push(`${plural(countLines(output.stdout), 'line')} of output`)
  }

  if (fileChanges) {
    parts.push(fileChanges)
  }

  if (cwdReset) {
    parts.push(cwdReset)
  }

  return parts.length === 0 ? undefined : `${parts.join(' · ')} ${HINT}`
}

const summarize = (tool: string, output: unknown) => {
  if (tool === 'Bash') {
    return isBashOutput(output) ? summarizeBash(output) : undefined
  }

  return isDiffOutput(output) ? summarizeDiff(output) : undefined
}

// "⏺ Bash(" before the command and ")" after it, plus room for what the row may add.
const ROW_FRAME = 12

// CJK, fullwidth characters and emoji take two cells; halfwidth katakana takes one.
const cellWidth = (char: string) => {
  const code = char.codePointAt(0) ?? 0
  return (code >= 0x2e80 && !(code >= 0xff61 && code <= 0xff9f)) || /\p{Emoji_Presentation}/u.test(char) ? 2 : 1
}

// The command on one line, cut to the cells it has; undefined when it already fits.
const oneLine = (command: string, columns: number) => {
  const room = columns - ROW_FRAME
  let width = 0
  let text = ''

  for (const char of command) {
    if (char === '\n' || char === '\r') {
      return `${text}…`
    }

    width += cellWidth(char)

    if (width > room) {
      return `${text}…`
    }

    text += char
  }

  return undefined
}

export const register: Register = on => {
  on(
    'ui.render',
    { component: 'ToolUse', surface: 'terminal', props: { tool: ['Bash'] } },
    async ($, e, next) => {
      const input = e.props.input

      if (e.props.isExpanded !== false || !isObject(input) || typeof input.command !== 'string') {
        return next(e)
      }

      const trimmed = input.command.trim()
      const command = oneLine(trimmed, e.viewport?.columns ?? 80) ?? trimmed

      return command === input.command ? next(e) : next({ ...e, props: { ...e.props, input: { ...input, command } } })
    },
  )

  on(
    'ui.render',
    { component: 'ToolResult', surface: 'terminal', props: { tool: ['Edit', 'Write', 'Bash'] } },
    async ($, e, next) => {
      const summary =
        e.props.isExpanded === false && !e.props.isErrored
          ? summarize(e.props.tool, e.props.output)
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
