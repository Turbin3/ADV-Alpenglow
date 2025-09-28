# TLA+ Graphviz Diagrams for Solana Alpenglow Leader Rotation

This directory contains comprehensive Graphviz diagrams visualizing the TLA+ formal specification of the Solana Alpenglow consensus protocol's leader rotation and window management mechanism.

## 📊 Generated Diagrams

### 1. **System Overview** (`system_overview.png`)
- **Purpose**: High-level architectural view of the entire TLA+ specification
- **Contents**: Shows the relationship between constants, state variables, actions, properties, and verification results
- **Key Highlights**: 
  - Critical fix to `EmitParentReady` action (highlighted in red)
  - Validation of `WindowProductionSafety` property
  - Complete verification workflow from specification to model checking

### 2. **State Machine** (`state_machine.png`)
- **Purpose**: Visualizes the slot state transitions in the protocol
- **States**: `WAITING` → `PRODUCING` → `COMPLETED` (or `TIMEOUT`)
- **Actions**: Shows how `EmitParentReady`, `ProduceBlock`, and `TimeoutSlot` actions drive state changes
- **Key Insight**: Demonstrates the corrected behavior where `EmitParentReady` sets ALL slots in a window to `PRODUCING` state

### 3. **Window Structure** (`window_structure.png`)  
- **Purpose**: Illustrates the window-based leader rotation mechanism
- **Layout**: Shows Window 1 (slots 1-4) and Window 2 (slots 5-8) with their respective states
- **Protocol Feature**: Visualizes how `ParentReady` events affect entire windows, not just individual slots
- **Colors**: Green for `PRODUCING` state, Yellow for `WAITING` state

### 4. **Action Flow** (`action_flow.png`)
- **Purpose**: Shows the sequence and dependencies of TLA+ actions
- **Flow**: `Init` → `EmitParentReady` → `ProduceBlock` → `FinalizeBlock` → `CompleteHandoff`
- **Properties**: Includes safety invariants and their enforcement points
- **Concurrency**: Shows parallel actions like `AdvanceSlot` and timeout handling

### 5. **Temporal Properties** (`temporal_properties.png`)
- **Purpose**: Comprehensive view of all formal properties in the specification
- **Categories**:
  - **Safety Properties (□P)**: Always true conditions (green ellipses)
  - **Liveness Properties (◇P)**: Eventually true conditions (blue hexagons)  
  - **Stability Properties (□□P)**: Persistent conditions (cyan diamonds)
- **Critical Property**: `WindowProductionSafety` highlighted in yellow as the key fix

### 6. **Execution Trace** (`execution_trace.png`)
- **Purpose**: Shows the actual model exploration results that validated our fixes
- **Key Result**: Step 10 demonstrates `EmitParentReady(1)` correctly setting slots 1-4 to `PRODUCING`
- **Validation**: Proves that the critical protocol fix works as intended
- **Statistics**: 76 states explored, no safety violations found

## 🔧 Technical Details

### Graphviz Generation Commands
```bash
# Generate all diagrams (run after any DOT file edits)
dot -Tpng system_overview.dot -o system_overview.png
dot -Tpng state_machine.dot -o state_machine.png  
dot -Tpng window_structure.dot -o window_structure.png
dot -Tpng action_flow.dot -o action_flow.png
dot -Tpng temporal_properties.dot -o temporal_properties.png
dot -Tpng execution_trace.dot -o execution_trace.png
```

### ✅ Verification & Corrections Made
1. **State Machine**: Corrected transition label to show "sets ALL slots in window to PRODUCING state"
2. **Temporal Properties**: Added missing `WindowCompleteness` safety property
3. **Cross-Validation**: Verified all properties match `LeaderRotation.cfg` configuration
4. **Action Coverage**: Confirmed all 7 TLA+ actions are represented across diagrams

### Key Protocol Parameters Visualized
- **WindowSize**: 4 slots per leader window
- **MaxSlot**: 8 total slots modeled
- **Nodes**: {n1, n2} validator nodes
- **Window Starts**: Slots {1, 5} begin new leader windows

### Critical Fix Highlighted
The diagrams emphasize the **critical fix** to the `EmitParentReady` action:

**BEFORE FIX** (❌ Incorrect):
- Only window start slot could produce blocks
- Violated temporal properties
- Inconsistent with Alpenglow whitepaper

**AFTER FIX** (✅ Correct):  
- ALL slots in window can produce blocks
- `WindowProductionSafety` property holds
- Matches protocol requirement: "leader produces blocks for ALL slots WINDOWSLOTS(s) in that window"

## 🎯 Verification Results

The diagrams collectively demonstrate:

1. **Safety Verification**: All invariants hold, no safety violations
2. **Liveness Properties**: Eventual progress guaranteed under fairness assumptions  
3. **Protocol Correctness**: Fixed specification accurately models Solana Alpenglow requirements
4. **Model Checking**: 76 states explored successfully with TLC

## 📋 Usage Instructions

1. **View Diagrams**: Open any `.png` file to see the visual representation
2. **Edit Diagrams**: Modify the corresponding `.dot` file and regenerate with `dot -Tpng`
3. **Extend Visualization**: Add new diagrams by creating additional `.dot` files following the existing patterns

## 🔗 Related Files

- `LeaderRotation.tla`: Main TLA+ specification  
- `LeaderRotation.cfg`: Model checking configuration
- `LeaderRotation.out`: TLC output and verification results
- `Solana Alpenglow White Paper v1.1.pdf`: Protocol specification document

---

**Note**: These diagrams represent approximately 15-20% of the complete Solana Alpenglow verification scope, focusing specifically on leader rotation and window management mechanisms. Full Byzantine fault tolerance and complete consensus verification would require significant additional modeling.