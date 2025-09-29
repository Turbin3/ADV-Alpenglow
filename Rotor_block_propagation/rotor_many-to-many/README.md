# Rotor's erasure-coded block propagation (Many to Many)

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Rotor's erasure-coded block propagation (Many to Many)** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)
To Test Byzantine Behavior:
Change your config to:
```
CONSTANTS
    MaxFailures = 1    (* Allow 1 Byzantine node *)
```

## Flow Diagram

### Many-to-Many Rotor Protocol Diagram Overview

This diagram shows Solana's block propagation where:

- Leader generates 4 shreds (erasure-coded block pieces)
- Each shred goes to ALL relays (many-to-many distribution)
- 2 relays forward everything to network nodes
- Any 2 shreds can reconstruct the complete block

Key insight: Higher fault tolerance but 2× bandwidth cost compared to one-to-one relay.

Numbers: 8 SHRED messages + 24 RELAY_SHRED messages for a 3-node network with 4 shreds.

![alt text](diagrams/many_to_many_rotor_protocol.svg)

---

