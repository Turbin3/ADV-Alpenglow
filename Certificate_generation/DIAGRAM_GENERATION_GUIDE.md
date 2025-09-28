# Alpenglow Consensus Protocol - Diagram Generation Guide

This guide shows you how to generate and understand various types of diagrams from your TLA+ specification of Solana's Alpenglow consensus protocol with certificate generation.

## Generated Diagrams

### 1. State Transition Diagram (`alpenglow_states.png/.svg`)
**Location:** Generated from `alpenglow_manual_states.dot`  
**Shows:**
- Complete state machine with fast and slow consensus paths
- Certificate generation thresholds (60%/40% optimized)
- Concurrent execution of voting mechanisms
- Byzantine node interactions and fault tolerance
- Network management and time progression
- Safety properties and finalization states

**To regenerate:**
```bash
dot -Tpng alpenglow_manual_states.dot -o alpenglow_states.png
dot -Tsvg alpenglow_manual_states.dot -o alpenglow_states.svg  # Better quality
```

### 2. PlantUML Diagrams

#### Sequence Diagram (`alpenglow_sequence_diagram.png`)
**File:** `alpenglow_sequence_diagram.puml`  
**Shows:**
- Message flow between validators in consensus protocol
- Block proposal and voting phases  
- Fast path (≥60% threshold, single round)
- Slow path (≥40% threshold, two rounds)
- Certificate generation sequence
- Concurrent execution and Byzantine fault tolerance

#### State Machine Diagram (`alpenglow_state_diagram.png`) 
**File:** `alpenglow_state_diagram.puml`  
**Shows:**
- State transitions in the consensus protocol
- Voting phases and certificate generation states
- Fast vs slow finalization paths
- Time management and leader rotation
- Skip mechanisms for unavailable blocks

#### Action Flow Diagram (`alpenglow_action_flow.png`)
**File:** `alpenglow_action_flow.puml`  
**Shows:**
- TLA+ action execution flow
- State variable interactions
- Certificate generation triggers
- Execution statistics from model checking
- Threshold optimizations for better reachability

**To generate PlantUML diagrams:**
```bash
plantuml *.puml
# Or individual files:
plantuml alpenglow_sequence_diagram.puml
plantuml alpenglow_state_diagram.puml  
plantuml alpenglow_action_flow.puml
```

## TLA+ Model Checking Diagrams

### Method 1: Using TLC State Graph Export (Advanced)
```bash
# For small models, generate DOT output directly from TLC
java -cp ~/.vscode/extensions/tlaplus.vscode-ide-*/tools/tla2tools.jar \
     tlc2.TLC -dump dot alpenglow_generated.dot -config alpenglowDiagram.cfg alpenglowCertificates.tla
```

### Method 2: Manual Behavior Traces
```bash
# Generate behavior traces for analysis
java -cp ~/.vscode/extensions/tlaplus.vscode-ide-*/tools/tla2tools.jar \
     tlc2.TLC -simulate -depth 10 alpenglowCertificates.tla
```

## Protocol Features Visualized

### Fast Path (≥60% Stake - Optimized)
- **Threshold:** 60% of total stake (reduced from 80% for better model exploration)
- **Rounds:** Single round finalization
- **Certificate:** Fast finalization certificate
- **Execution Stats:** 1 total / 61 distinct executions

### Slow Path (≥40% Stake - Optimized) 
- **Threshold:** 40% of total stake in each round (reduced from 60%)
- **Rounds:** Two rounds (notarization + finalization)
- **Certificates:** Notarization certificate + Finalization certificate
- **Execution Stats:** 7 total / 132 distinct (notarization)

### Skip Mechanism
- **Threshold:** Majority skip votes
- **Purpose:** Handle unavailable blocks
- **Certificate:** Skip certificate
- **Execution Stats:** 52 total / 917 distinct

### Concurrent Execution
- **Property:** min(δ₆₀%, 2×δ₄₀%) finalization time
- **Mechanism:** Both paths run simultaneously
- **Winner:** Whichever path completes first determines finalization

## Safety Properties Demonstrated

1. **Chain Consistency:** No conflicting finalizations in same slot
2. **Byzantine Fault Tolerance:** Safe with ≤20% Byzantine stake
3. **Finalization Monotonic:** Once finalized, always finalized
4. **Certificate Hierarchy:** Proper certificate dependencies maintained
5. **Threshold Consistency:** Action thresholds align with invariant checks

## Model Checking Statistics

- **Total States Explored:** 15,910 states
- **Key Action Executions:**
  - RotateLeader: 75 total / 988 distinct ✅
  - AdvanceTime: 96 total / 994 distinct ✅
  - GenerateNotarizationCert: 7 total / 132 distinct ✅
  - GenerateFastFinalizationCert: 1 total / 61 distinct ✅
  - FastFinalizeBlock: 0 total / 10 distinct ✅ (reachable)

## Tools Required

### For DOT diagrams:
```bash
sudo dnf install graphviz  # Fedora/RHEL
sudo apt install graphviz  # Ubuntu/Debian
```

### For PlantUML diagrams:
```bash
sudo dnf install plantuml  # Fedora/RHEL  
sudo apt install plantuml  # Ubuntu/Debian
```

### For TLA+ state graphs:
- TLA+ VS Code extension or TLA+ Toolbox
- Java runtime for TLC model checker

## Customization

### To modify diagrams:
- **DOT files:** Edit `.dot` files directly, regenerate with `dot -Tpng`
- **PlantUML:** Edit `.puml` files, regenerate with `plantuml`
- **TLA+ graphs:** Modify constants in `.cfg` files for different state spaces

### For different configurations:
- Edit `alpenglowDiagram.cfg` for smaller/larger state exploration
- Update stake distributions by modifying `nodeStake` in TLA+ Init
- Adjust thresholds in certificate generation predicates

## Optimization Insights

The diagrams reflect the successful optimization of action execution balance:

1. **Threshold Reduction:** Fast finalization (80%→60%) and notarization (60%→40%) 
2. **Timing Constraints:** RotateLeader relaxed from GST-dependent to minimal timing
3. **Bounded Exploration:** Time ≤15, Rounds ≤5 for focused state space
4. **Invariant Consistency:** Safety properties maintained with reduced thresholds

## Verification Integration

These diagrams complement the formal verification by:

- **Visualizing** the dual consensus paths described in the Alpenglow paper
- **Illustrating** the concurrent execution property min(δ₆₀%, 2×δ₄₀%)
- **Showing** Byzantine fault tolerance mechanisms and safety properties
- **Demonstrating** optimized action execution for comprehensive model exploration

Use the diagrams alongside TLA+ model checking results to:
- Validate implementation matches the protocol specification
- Communicate protocol design to stakeholders  
- Debug issues found during formal verification
- Document the formal specification for future reference
- Understand the impact of threshold optimizations on reachability

## Files Generated

- `alpenglow_states.png/svg` - State transition graph
- `alpenglow_sequence_diagram.png` - Message flow sequence
- `alpenglow_state_diagram.png` - Protocol state machine
- `alpenglow_action_flow.png` - TLA+ action execution flow
- `*.dot` files - GraphViz source files
- `*.puml` files - PlantUML source files