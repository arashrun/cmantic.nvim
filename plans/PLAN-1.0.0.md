# PLAN-1.0.0: v1.0 - Batch Definition Generation

## Objective
Enable users to select multiple function declarations in Visual Mode and generate all missing definitions in one go.

## Key Files & Context
- `lua/cmantic/init.lua`: Update commands to support ranges.
- `lua/cmantic/ts.lua`: Implement batch scanning of nodes in a range.
- `lua/cmantic/actions.lua`: Implement bulk definition generation and insertion logic.
- `lua/cmantic/utils.lua`: Enhanced reporting for batch operations.

## Implementation Steps

### Phase 1: Range Support in Commands
- [x] Update `CmanticAddDefinition` and `CmanticCodeAction` user commands to accept `<range>`.
- [x] Implement `utils.get_visual_range()` to correctly identify selected lines. (Integrated into command logic)

### Phase 2: Tree-sitter Batch Scanning
- [x] Implement `ts.get_functions_in_range(bufnr, start_line, end_line)`:
    - Iterate through the given line range.
    - Identify all unique `function_declaration` or `field_declaration` nodes.
    - Filter out duplicates (if a node spans multiple lines).
    - Return a list of function info objects.

### Phase 3: Bulk Processing Logic
- [x] Implement `actions.add_definitions_batch(range_info)`:
    - For each declaration in the range:
        - Check if definition is missing via LSP.
        - Extract signature via TS.
    - Determine target source file (should be consistent for most C++ headers).
    - Find the anchor point in the source file (based on the first missing function's predecessor).
    - Concatenate all generated implementation strings with proper spacing.
    - Perform a single buffer update in the target file.

### Phase 4: UI/UX & Integration
- [x] Update `get_code_actions()` to support ranges.
    - If a range is selected, the action title should be "Add Definitions for X functions".
- [x] Add summary notification: "Generated 5 definitions in PulseClient.cpp".
- [x] Ensure proper handling of mixed state (some functions have definitions, some don't).

## Verification & Testing
- [ ] **Test Case 1 (Mixed State)**: Select 5 functions where 2 already have definitions. Only 3 should be generated.
- [ ] **Test Case 2 (Ordering)**: Ensure the 3 generated functions appear in the same relative order as they do in the header.
- [ ] **Test Case 3 (Single Line Visual)**: Verify that selecting one line in visual mode still works as expected.
- [ ] **Test Case 4 (No Definitions Missing)**: Verify that if all selected functions exist, the plugin informs the user.
