# Rotor's Erasure Coded Block Propagation

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Rotor's erasure-coded block propagation** mechanism described in the Alpenglow whitepaper.

## Flow Diagrams

Shows: 3-phase process (Leader→Relays→Nodes→Reconstruction)

### Rotor overview (One To One)

- Shows: 3-phase process (Leader→Relays→Nodes→Reconstruction)
- Visualizes shred generation (4 shreds), relay assignments, and reconstruction
- Includes network timing (Delta=1, TimeAdvance<210) and thresholds (≥2 shreds needed)

![alt text](rotor_one-to-one/diagrams/rotor_protocol_flow.png)

### Rotor overview (One To Many)

Setup: 1 Leader + 2 Relays + Multiple Network Nodes

Strategy:

- Critical shreds (1,4) → sent to BOTH relays (redundancy)
- Normal shreds (2,3) → sent to ONE relay each (efficiency)

Result:

- Only 6 messages instead of 8 (25% savings)
- Maintains fault tolerance with critical edge protection
- Uses Reed-Solomon coding with minimum 2 shreds for reconstruction

Key benefit: Smart selective redundancy - protect what's critical, optimize what's not.

![alt text](rotor_one-to-many/diagrams/one_to_many_rotor_protocol.svg)

### Rotor overview (Many To Many)

- Leader generates 4 shreds (erasure-coded block pieces)
- Each shred goes to ALL relays (many-to-many distribution)
- 2 relays forward everything to network nodes
- Any 2 shreds can reconstruct the complete block

Key insight: Higher fault tolerance but 2× bandwidth cost compared to one-to-one relay.

Numbers: 8 SHRED messages + 24 RELAY_SHRED messages for a 3-node network with 4 shreds.

![alt text](rotor_many-to-many/diagrams/many_to_many_rotor_protocol.svg)

