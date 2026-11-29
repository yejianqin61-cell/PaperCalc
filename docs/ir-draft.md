# Formula tree and IR draft

Date: 2026-11-29 · Version: 0.1

## Formula tree

`FormulaNode` represents visible editor structure. A fraction owns numerator and denominator lists. A function owns an argument list and tracks whether its closing parenthesis is a ghost or real. An empty cell is an empty list.

Consecutive digits and one decimal point form one number token. Variables and operators remain distinct tokens.

## Cursor

`Cursor.path` stores each containing atom index and slot, and `position` is the insertion offset within the final cell. For `frac(3, x+1)`, the denominator cursor is `path: [{ atom: 0, slot: denominator }]`, `position: 3`.

Nested paths can extend as structures are added. The first implementation edits only the active root structure; deeper recursive editing is outside this draft.

## Intermediate representation

`MathIR` keeps literals, symbols, ordered sequences, fractions, calls, and holes. It does not define precedence, evaluation, or serialization stability. Those decisions belong to the calculation phase.

The draft deliberately limits the first package to digits, variables, fractions, function calls, and paired parentheses. Exponents, roots, selection wrapping, deletion, undo, and calculation remain out of scope.
