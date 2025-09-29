# Solana Alpenglow Votor - Formal Verification
Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **dual voting paths** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)

## Flow Diagrams

### System Overview 

What it shows: The complete dual voting architecture

- 5 nodes with different stake percentages (25%, 25%, 25%, 15%, 10%)
- Fast Path (green): 80% stake → single round finalization
- Slow Path (orange): 60% stake → two-round finalization
- Concurrent execution where whichever path completes first wins
- Byzantine fault tolerance and safety/liveness properties

![alt text](diagrams/alpenglow_votor_overview.svg)

---

### State Transitions 

What it shows: The formal state machine flow

- States: Init → Propose → Vote → Threshold → Finalize
- Two parallel paths converging to final block finalization
- Error conditions (Byzantine attacks, timeouts)
- Integration with Global Stabilization Time (GST)

![alt text](diagrams/alpenglow_votor_states.svg)

---

### Mathematical Foundations

What it shows: The theoretical basis and formal verification

- Paper assumptions (Byzantine <20%, partial synchrony)
- Main theorems: Safety (Theorem 1) and Liveness (Theorem 2)
- Mathematical formulas for stake calculations and thresholds
- Safety properties (chain consistency) and liveness properties (eventual finalization)

![alt text](diagrams/alpenglow_votor_theorems.svg)

---

