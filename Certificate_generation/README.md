# Alpenglow Consensus Protocol - Certificate Generation

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Certificate Generation** mechanism described in the Alpenglow whitepaper.


## Coverage

![alt text](coverage.png)

## Flow Diagrams

### System Overview Diagram

- Purpose: Complete visual map of the Alpenglow consensus protocol

- Key Elements:
    - System Components: Nodes, Slots, Blocks, and Stakes
    - 5 Vote Types: NotarVote, SkipVote, NotarFallbackVote, SkipFallbackVote, FinalVote
    - 5 Certificate Types: FastFinalizationCert (≥80%), NotarizationCert (≥60%), NotarFallbackCert, SkipCert, FinalizationCert
    - 2 Finalization Paths: Fast (direct) and Slow (conditional)

![alt text](diagrams/alpenglowCertificates_overview.svg)

### State Transition Diagram 

- Purpose: Shows protocol flow from voting to finalization
- Key Flow: Initial State → Voting → Certificate Generation → Finalization → Final State
- Highlights: Vote thresholds, feedback loops, and safety constraints

![alt text](diagrams/alpenglowCertificates_states.svg)

---

