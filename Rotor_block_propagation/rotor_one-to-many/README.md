# Rotor's erasure-coded block propagation (One To Many)

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Rotor's erasure-coded block propagation (One to Many)** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)
To Test Byzantine Behavior:
Change your config to:
```
CONSTANTS
    MaxFailures = 1    (* Allow 1 Byzantine node *)
```


## Flow Diagram

### One To Many Rotor Protocol Diagram Overview

Setup: 1 Leader + 2 Relays + Multiple Network Nodes

Strategy:

- Critical shreds (1,4) → sent to BOTH relays (redundancy)
- Normal shreds (2,3) → sent to ONE relay each (efficiency)

Result:

- Only 6 messages instead of 8 (25% savings)
- Maintains fault tolerance with critical edge protection
- Uses Reed-Solomon coding with minimum 2 shreds for reconstruction

Key benefit: Smart selective redundancy - protect what's critical, optimize what's not.

![alt text](diagrams/one_to_many_rotor_protocol.svg)

---

