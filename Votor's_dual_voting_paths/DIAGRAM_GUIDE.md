# Alpenglow Votor Dual Voting Paths - Diagram Generation Guide

This guide shows you how to generate various types of diagrams from your TLA+ specification of Solana's Alpenglow Votor dual voting paths.

## Generated Diagrams

### 1. State Transition Diagram (`alpenglow_states.png/.svg`)
**Location**: Generated from `alpenglow_states.dot`
**Shows**: 
- Complete state machine with both fast and slow paths
- 80% and 60% thresholds
- Concurrent execution 
- Byzantine node interactions
- Safety properties

**To regenerate**:
```bash
dot -Tpng alpenglow_states.dot -o alpenglow_states.png
dot -Tsvg alpenglow_states.dot -o alpenglow_states.svg  # Better quality
```

### 2. PlantUML Diagrams
**Files**: 
- `alpenglow_sequence_diagram.puml` - Sequence diagram showing message flow
- `alpenglow_state_diagram.puml` - State machine diagram  
- `alpenglow_architecture.puml` - System architecture

**To generate**:
- Use PlantUML online: http://www.plantuml.com/plantuml/
- Or install PlantUML locally: `sudo dnf install plantuml`
- Generate: `plantuml *.puml`

## TLA+ Model Checking Diagrams

### Method 1: Using TLC State Graph Export
```bash
# For small models, generate DOT output directly from TLC
java -cp ~/.vscode/extensions/tlaplus.vscode-ide-*/tools/tla2tools.jar \
     tlc2.TLC -dump dot -config alpenglowVotorDiagram.cfg alpenglowVotorFinal.tla
```

### Method 2: Using TLA+ Toolbox
1. Open TLA+ Toolbox
2. Create model with small constants
3. Run model checker  
4. Export state graph as DOT file
5. Convert with graphviz

### Method 3: Manual Trace Generation
```bash
# Generate behavior traces
java -cp ~/.vscode/extensions/tlaplus.vscode-ide-*/tools/tla2tools.jar \
     tlc2.TLC -simulate -depth 10 alpenglowVotorFinal.tla
```

## Diagram Types Explained

### 1. Sequence Diagram (`alpenglow_sequence_diagram.puml`)
**Purpose**: Shows the message flow between validators in both voting paths
**Key Features**:
- Block proposal phase
- Fast path (80% threshold, single round)
- Slow path (60% threshold, two rounds)  
- Concurrent execution
- Byzantine node behavior
- Safety and liveness properties

### 2. State Machine Diagram (`alpenglow_state_diagram.puml`)
**Purpose**: Shows the state transitions in the protocol
**Key Features**:
- Initial state setup
- Block proposal states
- Fast path states (80% → immediate finalization)
- Slow path states (60% notarization → 60% finalization)
- Final states and properties

### 3. Architecture Diagram (`alpenglow_architecture.puml`)
**Purpose**: Shows the overall system architecture
**Key Features**:
- Consensus protocol components
- Dual voting paths structure
- Network model (partial synchrony)
- Node types (correct vs Byzantine)
- Finalization mechanisms

### 4. DOT State Graph (`alpenglow_states.dot`)
**Purpose**: Formal state transition graph from TLA+ specification
**Key Features**:
- Precise state transitions based on TLA+ actions
- Stake calculations and thresholds
- Concurrent path execution
- Safety property verification states

## Key Properties Visualized

### Fast Path (80% Stake)
- **Threshold**: 80% of total stake must vote for notarization
- **Rounds**: Single round finalization
- **Time**: δ₈₀% (network delay for 80% of nodes)
- **Certificate**: Fast finalization certificate

### Slow Path (60% Stake)  
- **Threshold**: 60% of total stake in each round
- **Rounds**: Two rounds (notarization + finalization)
- **Time**: 2×δ₆₀% (twice the network delay for 60% of nodes)
- **Certificates**: Notarization certificate + Finalization certificate

### Concurrent Execution
- **Property**: min(δ₈₀%, 2×δ₆₀%) finalization time
- **Mechanism**: Both paths run simultaneously
- **Winner**: Whichever path completes first determines finalization

### Safety Properties
1. **Chain Consistency**: No conflicting finalizations in same slot
2. **Byzantine Fault Tolerance**: Safe with ≤20% Byzantine stake
3. **Finalization Monotonic**: Once finalized, always finalized

### Liveness Properties
1. **Fast Path Liveness**: 80% notarization → eventual finalization
2. **Slow Path Liveness**: 60% notarization + 60% finalization → eventual finalization  
3. **Bounded Finalization**: Finalization within GST+δ under synchrony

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
- TLA+ Toolbox or VS Code TLA+ extension
- Java runtime for TLC model checker

## Customization

### To modify diagrams:
1. **DOT files**: Edit `.dot` files directly, regenerate with `dot -Tpng`
2. **PlantUML**: Edit `.puml` files, regenerate with `plantuml` 
3. **TLA+ graphs**: Modify constants in `.cfg` files for smaller/larger state spaces

### For different stake distributions:
- Edit `nodeStake` values in TLA+ `Init` action
- Update threshold calculations in PlantUML diagrams
- Regenerate all diagrams to reflect changes

## Verification Integration

These diagrams complement the formal verification by:
1. **Visualizing** the dual paths described in the Alpenglow paper
2. **Illustrating** the concurrent execution property min(δ₈₀%, 2×δ₆₀%)
3. **Showing** Byzantine fault tolerance mechanisms
4. **Demonstrating** safety and liveness properties

Use the diagrams alongside TLA+ model checking results to:
- Validate that the implementation matches the paper's description
- Communicate the protocol design to stakeholders  
- Debug any issues found during verification
- Document the formal specification for future reference