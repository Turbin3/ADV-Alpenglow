# Rotor's erasure-coded block propagation (One To One)

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Rotor's erasure-coded block propagation (One to One)** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)
To Test Byzantine Behavior:
Change your config to:
```
CONSTANTS
    MaxFailures = 1    (* Allow 1 Byzantine node *)
```

## Flow Diagrams

### Rotor overview (One To One)

- Shows: 3-phase process (Leader→Relays→Nodes→Reconstruction)
- Visualizes shred generation (4 shreds), relay assignments, and reconstruction
- Includes network timing (Delta=1, TimeAdvance<210) and thresholds (≥2 shreds needed)

![alt text](diagrams/rotor_protocol_flow.png)

### Technical implementation

- Shows: State machine transitions, action sequences, timing constraints
- Detailed flowchart of all TLA+ actions and transitions
- Shows LeaderGenerateSlice, RelayForwardShred, NodeReceiveShred, TimeAdvance, and CompleteBlock actions
- Includes decision points and state checks

![alt text](diagrams/tla_actions_flow.png)

---

