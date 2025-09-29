# Alpenglow Votor Dual Voting Paths - GraphViz Diagrams

This directory contains comprehensive GraphViz diagrams visualizing the Solana Alpenglow Votor dual voting paths system as specified in `alpenglowVotorFinal.tla`.

## Diagrams Generated

### 1. System Overview (`alpenglow_votor_overview.*`)
**Files:** `alpenglow_votor_overview.dot`, `.png`, `.svg`

This diagram provides a high-level architectural overview of the Alpenglow Votor system, showing:
- **Network Layer**: 5 nodes with different stake percentages (25%, 25%, 25%, 15%, 10%)
- **Dual Voting Paths**:
  - **Fast Path** (Green): Single round with 80% stake threshold → immediate finalization
  - **Slow Path** (Orange): Two rounds with 60% stake threshold → delayed finalization
- **Concurrent Execution**: Both paths run simultaneously, whichever completes first wins
- **Safety & Liveness Properties**: Formal guarantees provided by the system
- **Byzantine Fault Tolerance**: Protection against <20% malicious stake

### 2. State Transition Diagram (`alpenglow_votor_states.*`)
**Files:** `alpenglow_votor_states.dot`, `.png`, `.svg`

This diagram shows the formal state machine of the system, illustrating:
- **State Flow**: From initialization → block proposal → voting rounds → finalization
- **Branching Paths**: How the system chooses between fast (80%) and slow (60%) paths
- **Error Handling**: Byzantine attacks and timeout conditions
- **Temporal Logic**: Integration with Global Stabilization Time (GST) and network synchrony
- **Formal Verification**: Safety invariants and liveness properties

### 3. Mathematical Foundations (`alpenglow_votor_theorems.*`)
**Files:** `alpenglow_votor_theorems.dot`, `.png`, `.svg`

This diagram captures the theoretical foundations and formal verification aspects:
- **Alpenglow Paper Assumptions**: Byzantine fault model, partial synchrony, stake distribution
- **Main Theorems**: Safety (Theorem 1) and Liveness (Theorem 2) from sections 2.9-2.10
- **Mathematical Formulas**: Stake calculations, threshold checks, finalization conditions
- **Safety Properties**: Chain consistency, no conflicting finalization, Byzantine fault safety
- **Liveness Properties**: Eventual finalization, fast/slow path liveness, concurrent execution
- **Verification Conditions**: TypeOK, Init, Next relation, complete specification

## Key Insights from the Diagrams

### Dual Path Architecture
The system implements two concurrent finalization paths:
- **Fast Path**: `min(δ₈₀%)` - requires 80% stake participation, single round
- **Slow Path**: `2δ₆₀%` - requires 60% stake participation, two rounds
- **Optimal Performance**: `min(δ₈₀%, 2δ₆₀%)` - whichever completes first

### Safety Guarantees
Under the assumption that Byzantine nodes control <20% of stake:
- **Chain Consistency**: No conflicting blocks finalized in the same slot
- **Finalization Safety**: Exactly one valid block per slot
- **Byzantine Resilience**: System remains safe under partial adversarial control

### Liveness Guarantees  
After Global Stabilization Time (GST) with network synchrony:
- **Fast Liveness**: 80% participation guarantees fast finalization
- **Slow Liveness**: 60% participation guarantees eventual finalization
- **Progress**: All proposed blocks eventually get finalized

### Formal Verification
The TLA+ specification provides mathematical proofs for:
- **Type Safety**: All variables maintain correct types throughout execution
- **State Invariants**: Safety properties hold in all reachable states  
- **Temporal Properties**: Liveness properties eventually hold under fairness assumptions
- **Concurrent Correctness**: Both paths can execute simultaneously without conflicts

## Usage

### Viewing Diagrams
- **PNG files**: Standard image format for presentations and documentation
- **SVG files**: Scalable vector format for high-quality viewing and web embedding
- **DOT files**: Source GraphViz files for modification and customization

### Regenerating Diagrams
```bash
# Install GraphViz if not already installed
sudo dnf install graphviz  # Fedora/RHEL
# sudo apt install graphviz  # Ubuntu/Debian

# Generate all formats
dot -Tpng alpenglow_votor_overview.dot -o alpenglow_votor_overview.png
dot -Tsvg alpenglow_votor_overview.dot -o alpenglow_votor_overview.svg

dot -Tpng alpenglow_votor_states.dot -o alpenglow_votor_states.png  
dot -Tsvg alpenglow_votor_states.dot -o alpenglow_votor_states.svg

dot -Tpng alpenglow_votor_theorems.dot -o alpenglow_votor_theorems.png
dot -Tsvg alpenglow_votor_theorems.dot -o alpenglow_votor_theorems.svg
```

### Customization
The DOT files can be modified to:
- Change color schemes and styling
- Add or remove system components
- Adjust layout and grouping
- Include additional annotations

## Integration with TLA+ Specification

These diagrams directly correspond to the formal specification in `alpenglowVotorFinal.tla`:

- **Constants**: `Nodes`, `Slots`, `Blocks`, `ByzantineNodes`, `GST`
- **Variables**: `votes`, `notarCertificates`, `finalCertificates`, `finalizedBlocks`
- **Actions**: `ProposeBlock`, `CastNotarVote`, `CastFinalVote`, `FastFinalize`, `SlowFinalize`
- **Properties**: `ChainConsistency`, `EventualFinalization`, `FastPathLiveness`, `SlowPathLiveness`
- **Theorems**: `Theorem1_Safety`, `Theorem2_Liveness`

## References
- Solana Alpenglow White Paper v1.1
- TLA+ specification: `alpenglowVotorFinal.tla`
- Model checking results: `alpenglowVotorFinal.out`
- Configuration: `alpenglowVotorFinal.cfg`