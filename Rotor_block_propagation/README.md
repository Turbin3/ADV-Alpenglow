# Rotor's erasure-coded block propagation

## Coverage

![alt text](coverage.png)
To Test Byzantine Behavior:
Change your config to:
```
CONSTANTS
    MaxFailures = 1    (* Allow 1 Byzantine node *)
```

## Flow

### Protocol overview
Shows: 3-phase process (Leader→Relays→Nodes→Reconstruction)

![alt text](rotor_protocol_flow.png)

### Technical implementation
Shows: State machine transitions, action sequences, timing constraints

![alt text](tla_actions_flow.png)
