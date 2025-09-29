# Timeout mechanisms and skip certificate logic

Formal verification of Solana's Alpenglow consensus protocol using TLA+ specification language, focusing on the **Timeout mechanisms and skip certificate logic** mechanism described in the Alpenglow whitepaper.

## Coverage

![alt text](coverage.png)

## Flow Diagrams

### Alpenglow Timeout Flow

- Purpose: Complete end-to-end process visualization
- Shows: Timeout detection → skip voting → certificate generation
- Includes: Verification results (12,246 TimeoutTrigger actions), stake tables, timeline

![alt text](diagrams/alpenglow_timeout_flow.png)

### State Machine

- Purpose: Clean state transition logic
- Shows: Consensus states from init → timeout → skip → certificate
- Includes: Normal voting path vs timeout path, Byzantine behavior integration

![alt text](diagrams/alpenglow_state_machine.png)

### Byzantine Network Model

- Purpose: Network topology and fault tolerance
- Shows: Node roles (80% honest, 20% Byzantine), message flows, attack scenarios
- Includes: Threshold analysis (50% skip, 60% notarization), safety invariants

![alt text](diagrams/alpenglow_byzantine_model.png)

---

