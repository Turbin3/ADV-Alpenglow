# Solana Alpenglow Votor - Formal Verification

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **dual voting paths** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)

## Flow

![alt text](alpenglow_states.png)

## Overview

This repository contains a TLA+ formal specification that models and verifies:

1. **Fast finalization path** (80% stake participation - single round)
2. **Conservative slow path** (60% stake participation - two rounds) 
3. **Concurrent execution** of both paths with min(δ₈₀%, 2×δ₆₀%) finalization time
4. **Safety and liveness properties** under partial synchrony and Byzantine faults

## Key Features

### Dual Voting Paths
- **Fast Path**: 80% stake threshold → immediate finalization in 1 round
- **Slow Path**: 60% stake threshold → finalization in 2 rounds (backup mechanism)
- **Concurrent**: Both paths run simultaneously, first to complete wins

### Safety Properties Verified
- ✅ **Chain Consistency**: No conflicting finalizations in same slot
- ✅ **Byzantine Fault Tolerance**: Safety maintained with ≤20% Byzantine stake  
- ✅ **Finalization Monotonicity**: Once finalized, always finalized

### Liveness Properties Verified  
- ✅ **Fast Path Liveness**: 80% participation → eventual finalization
- ✅ **Slow Path Liveness**: 60% participation (2 rounds) → eventual finalization
- ✅ **Bounded Finalization**: Finalization within GST+δ under network synchrony

## Files

### Core Specification
- [`alpenglowVotorFinal.tla`](alpenglowVotorFinal.tla) - Main TLA+ specification
- [`alpenglowVotorFinal.cfg`](alpenglowVotorFinal.cfg) - TLC model checker configuration

### Documentation & Diagrams
- [`DIAGRAM_GUIDE.md`](DIAGRAM_GUIDE.md) - Complete guide to generating diagrams
- [`alpenglow_sequence_diagram.puml`](alpenglow_sequence_diagram.puml) - Message flow diagram
- [`alpenglow_state_diagram.puml`](alpenglow_state_diagram.puml) - State machine diagram
- [`alpenglow_architecture.puml`](alpenglow_architecture.puml) - System architecture
- [`alpenglow_states.dot`](alpenglow_states.dot) - State transition graph (Graphviz)

## Quick Start

### Prerequisites
- [TLA+ Tools](https://lamport.azurewebsites.net/tla/tools.html) or VS Code with TLA+ extension
- Java Runtime Environment (for TLC model checker)

### Running Verification

1. **Parse the specification**:
```bash
java -cp tla2tools.jar tla2sany.SANY alpenglowVotorFinal.tla
```

2. **Run model checker**:
```bash
java -cp tla2tools.jar tlc2.TLC -config alpenglowVotorFinal.cfg alpenglowVotorFinal.tla
```

3. **Generate diagrams** (see [DIAGRAM_GUIDE.md](DIAGRAM_GUIDE.md)):
```bash
# Install graphviz first: sudo dnf install graphviz
dot -Tpng alpenglow_states.dot -o alpenglow_states.png
```

## Model Parameters

The specification uses these concrete parameters for verification:

- **Nodes**: 5 validators with stakes [25, 25, 25, 15, 10]
- **Byzantine Nodes**: 1 node (20% stake - at safety threshold)
- **Slots**: 3 time slots for block proposals
- **Blocks**: 3 different blocks for finalization
- **GST**: Global Stabilization Time = 3 units
- **MaxClock**: Bounded verification up to 10 time units

## Key Theorems

### Theorem 1 (Safety)
```tla
Theorem1_Safety == 
    (TotalStake(ByzantineNodes) * 100 <= 20 * TotalStake(Nodes)) => 
        []ChainConsistency
```

### Theorem 2 (Liveness)  
```tla
Theorem2_Liveness == 
    (/\ clock >= GST 
     /\ networkSync 
     /\ TotalStake(CorrectNodes) * 100 > 60 * TotalStake(Nodes))
    => \A s \in Slots : <>((finalizedBlocks[s] # NULL) \/ (proposedBlocks[s] = NULL))
```

## Protocol Specification

### Fast Finalization (80% Path)
```tla
CanFastFinalize(slot, block) == 
    /\ proposedBlocks[slot] = block
    /\ HasThreshold("notar", block, slot, 80)
```

### Slow Finalization (60% Path)  
```tla
CanSlowFinalize(slot, block) == 
    /\ proposedBlocks[slot] = block
    /\ notarCertificates[slot] = block  \* Round 1 complete
    /\ HasThresholdNull("final", slot, 60)  \* Round 2 complete
```

## Verification Results

The TLA+ model checker verifies:
- ✅ All safety invariants hold
- ✅ Liveness properties satisfied under fairness assumptions
- ✅ No deadlocks or safety violations found
- ✅ Concurrent dual paths work correctly
- ✅ Byzantine fault tolerance up to 20% stake

## Related Work

This specification is based on:
- **Solana Alpenglow White Paper v1.1** - Original protocol description
- **TLA+ Specification Language** - Leslie Lamport's formal specification language
- **Consensus Literature** - Partial synchrony and Byzantine fault tolerance research

## Contributing

1. Fork the repository
2. Make changes to the TLA+ specification
3. Run model checker to verify correctness
4. Update documentation and diagrams
5. Submit pull request

## License

This formal specification is provided for research and educational purposes. See the original Solana Alpenglow whitepaper for protocol licensing terms.

## Citation

If you use this specification in research, please cite:

```bibtex
@misc{alpenglow_tlaplus_2025,
  title={Formal Verification of Solana Alpenglow Votor Dual Voting Paths},
  author={Your Name},
  year={2025},
  howpublished={\\url{https://github.com/yourusername/alpenglow-tlaplus}},
  note={TLA+ specification and verification}
}
```