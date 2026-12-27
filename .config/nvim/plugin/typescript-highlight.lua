-- Lightweight treesitter highlights for TypeScript / TSX
--
-- With the standard queries of nvim-treesitter, a file appears 334 ms (ts) / 353 ms (tsx) after
-- starting nvim. With the queries below, it takes 217 ms for both.
-- (With the regex highlight, it takes 198 ms / 197 ms.)
--
-- Most of the difference is the time to compile the queries, which nvim does each time it starts.
-- It takes longer for TypeScript because the grammar is large, and because the standard queries
-- also include the ones for embedded languages.
--
-- So this file replaces the standard queries with a small set of patterns.
-- Embedded languages are not highlighted, except for GraphQL, which can be turned on below.
--
-- Measured on 2026-12-27 with Neovim 0.13.0 on a Mac (median of 10 runs).

local use = {
  symbols = true, -- operators, brackets, delimiters and plain variables
  calls = true, -- function calls
  graphql = false, -- the contents of gql`...` (adds about 10 ms)
}

local variables = [[
(identifier) @variable
(shorthand_property_identifier) @variable.member
(shorthand_property_identifier_pattern) @variable
]]

local base = [[
(comment) @comment
[(string) (template_string)] @string
(regex) @string.regexp
(number) @number
[(true) (false)] @boolean
[(null) (undefined)] @constant.builtin
[(this) (super)] @variable.builtin
(type_identifier) @type
(predefined_type) @type.builtin
(property_identifier) @variable.member
(function_declaration name: (identifier) @function)
(method_definition name: (property_identifier) @function.method)

[
  "import" "from" "export" "as" "default"
  "const" "let" "var" "function" "class" "extends" "implements"
  "interface" "type" "enum" "namespace" "declare" "abstract"
  "public" "private" "protected" "readonly" "static" "override"
  "if" "else" "switch" "case" "for" "of" "in" "do" "while"
  "break" "continue" "return" "yield" "async" "await"
  "try" "catch" "finally" "throw"
  "new" "delete" "typeof" "instanceof"
  "keyof" "satisfies" "is" "infer"
] @keyword
]]

local symbols = [==[
[
  "=" "+" "-" "*" "/" "%" "**" "++" "--"
  "+=" "-=" "*=" "/=" "&&=" "||=" "??="
  "==" "===" "!=" "!==" "<" "<=" ">" ">="
  "&&" "||" "??" "!" "&" "|" "^" "~" "<<" ">>" ">>>"
  "..." "?" "=>"
] @operator
["(" ")" "[" "]" "{" "}"] @punctuation.bracket
[";" "," "." ":"] @punctuation.delimiter
]==]

local calls = [[
(call_expression function: (identifier) @function.call)
(call_expression function: (member_expression property: (property_identifier) @function.method.call))
]]

local jsx = [[
(jsx_opening_element name: (_) @tag)
(jsx_closing_element name: (_) @tag)
(jsx_self_closing_element name: (_) @tag)
(jsx_attribute (property_identifier) @tag.attribute)
]]

local graphql = [[
((call_expression
  function: (identifier) @_name
  arguments: (template_string (string_fragment) @injection.content))
  (#any-of? @_name "gql" "graphql")
  (#set! injection.language "graphql"))
]]

-- Later patterns take precedence, so put `variables` first.
local highlights = (use.symbols and variables or '')
  .. base
  .. (use.symbols and symbols or '')
  .. (use.calls and calls or '')
local injections = use.graphql and graphql or ''

local query = vim.treesitter.query
query.set('typescript', 'highlights', highlights)
query.set('typescript', 'injections', injections)
query.set('tsx', 'highlights', highlights .. jsx)
query.set('tsx', 'injections', injections)
