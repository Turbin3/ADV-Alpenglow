# Leader rotation and window management

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Leader rotation and window management** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)

## Flow Diagram

### LeaderRotation System Overview

What it shows: Visual map of Solana's leader rotation consensus protocol

Key parts:

- Windows: Groups of 4 slots per leader
- Flow: Activate window → Produce blocks → Finalize → Handoff
- Safety: One leader per slot, no overlaps
- Timeouts: Dynamic extensions when network stalls
- Main insight: Shows how validators take turns producing blocks in organized windows while handling failures gracefully.

![alt text](diagrams/LeaderRotation_Overview.svg)

---

