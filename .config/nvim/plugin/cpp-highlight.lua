-- Lightweight treesitter highlights for C++
--
-- With the standard queries of nvim-treesitter, a C++ file appears 393 ms after starting nvim.
-- With the queries below, it takes 240 ms. (With the regex highlight, it takes 202 ms.)
--
-- Most of the difference is the time to compile the queries, which nvim does each time it starts.
-- It takes longer for C++ because the grammar is large (about 6 times as many parser states as C)
-- and the standard queries have many deeply nested patterns, such as the ones for a::b::c::f().
--
-- So this file replaces the standard queries with a small set of patterns.
-- Calls to functions in nested namespaces, calls to template functions, and parameters are
-- colored as plain variables, and embedded languages are not highlighted.
--
-- Measured on 2026-12-27 with Neovim 0.13.0 on a Mac (median of 10 runs).

local highlights = [==[
((identifier) @variable (#set! priority 95))
[(field_identifier) (field_designator)] @variable.member
[(type_identifier) (auto)] @type
[(primitive_type) (sized_type_specifier)] @type.builtin
(namespace_identifier) @module
(statement_identifier) @label
((identifier) @constant (#lua-match? @constant "^_*[A-Z][A-Z%d_]+$"))

(comment) @comment
[(string_literal) (raw_string_literal) (system_lib_string)] @string
(escape_sequence) @string.escape
(char_literal) @character
(number_literal) @number
[(true) (false)] @boolean
(null) @constant.builtin
(this) @variable.builtin

[
  "#if" "#ifdef" "#ifndef" "#else" "#elif" "#endif" "#define" "#include"
  (preproc_directive)
] @keyword.directive

[
  "if" "else" "switch" "case" "default" "for" "while" "do" "break" "continue" "return" "goto"
  "class" "struct" "union" "enum" "typedef" "namespace" "template" "typename" "concept" "requires"
  "using" "friend" "explicit" "constexpr" "decltype" "operator" "static_assert" "sizeof"
  "public" "private" "protected" "virtual" "override" "final"
  "new" "delete" "try" "catch" "throw" "noexcept"
  "co_await" "co_yield" "co_return"
  (storage_class_specifier) (type_qualifier)
] @keyword

[
  "=" "+" "-" "*" "/" "%" "++" "--" "+=" "-=" "*=" "/=" "%="
  "==" "!=" "<" "<=" ">" ">=" "<=>" "&&" "||" "!"
  "&" "|" "^" "~" "<<" ">>" "&=" "|=" "^=" "<<=" ">>="
] @operator
["(" ")" "[" "]" "{" "}"] @punctuation.bracket
[";" ":" "," "." "::" "->"] @punctuation.delimiter
]==]

local functions = [[
(call_expression function: (identifier) @function.call)
(call_expression function: (field_expression field: (field_identifier) @function.method.call))
(call_expression function: (qualified_identifier name: (identifier) @function.call))
(function_declarator declarator: (identifier) @function)
(function_declarator declarator: (field_identifier) @function.method)
(function_declarator declarator: (qualified_identifier name: (identifier) @function))
]]

vim.treesitter.query.set('cpp', 'highlights', highlights .. functions)
vim.treesitter.query.set('cpp', 'injections', '')
