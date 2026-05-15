# PLAN-0.1.0: MVP - C/C++ Missing Definition Code Action

## Objective
Implement a Neovim plugin that provides a Code Action to generate missing function/method definitions in C/C++ projects, integrated with `clangd` and Tree-sitter.

## Key Files
- `lua/cmantic/init.lua`: Entry point and setup.
- `lua/cmantic/lsp.lua`: LSP helpers (switch source, check definitions).
- `lua/cmantic/ts.lua`: Tree-sitter helpers (signature extraction, context analysis).
- `lua/cmantic/actions.lua`: Core logic for generating and inserting definitions.
- `lua/cmantic/utils.lua`: Shared utility functions.

## Implementation Steps

### Phase 1: Scaffolding & Setup
- [x] Create basic directory structure: `lua/cmantic/`.
- [x] Implement `setup` function in `init.lua`.
- [x] Add basic logging/notification utility.

### Phase 2: LSP & Context Detection
- [x] Implement `lsp.check_definition()`: Detect if the symbol under cursor is a declaration and lacks a definition.
- [x] Implement `lsp.get_source_file()`: Use `textDocument/switchSourceHeader` to find the corresponding `.c`/`.cpp` file.
- [x] Handle fallback: If no source file is found, target the current file.

### Phase 3: Tree-sitter Analysis
- [x] Implement `ts.get_function_info()`:
    - Extract return type, function name, and parameters.
    - Identify parent context (class name, namespace) for C++.
    - Strip qualifiers like `virtual`, `static`, `explicit` which don't belong in the definition.
- [x] Implement `ts.find_previous_impl_anchor()`:
    - Look for the function declared immediately before the current one in the header.
    - Use LSP to find where *that* function is implemented in the source file to determine insertion point.

### Phase 4: Code Generation & Insertion
- [x] Implement `actions.generate_definition()`:
    - Construct the implementation string: `ReturnType [ClassName::]FunctionName(Args) { return {}; }`.
- [x] Implement `actions.insert_definition()`:
    - Open the target file (if not current).
    - Insert the generated string at the calculated anchor or end of file.
    - Format the inserted code (using LSP formatting if available).

### Phase 5: Code Action Integration
- [x] Register the logic as a custom Code Action that only appears for C/C++ declarations without definitions.
- [x] Add user command as an alternative entry point.

## Verification & Testing
- [ ] **Test Case 1 (C)**: Add definition for a global function in a `.h` file to a `.c` file.
- [ ] **Test Case 2 (C++ Class)**: Add definition for a class method, ensuring `ClassName::` prefix and namespace handling.
- [ ] **Test Case 3 (Fallback)**: Add definition to the current file when no source file is detected.
- [ ] **Order Consistency**: Verify that the new definition is placed correctly relative to existing implementations.
