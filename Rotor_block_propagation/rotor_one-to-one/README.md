# Rotor's erasure-coded block propagation
## One To One

## Coverage

![alt text](coverage.png)
To Test Byzantine Behavior:
Change your config to:
```
CONSTANTS
    MaxFailures = 1    (* Allow 1 Byzantine node *)
```

## Flow

### Rotor overview (One To One)
Shows: 3-phase process (Leader→Relays→Nodes→Reconstruction)

![alt text](diagrams/rotor_protocol_flow.png)

### Technical implementation
Shows: State machine transitions, action sequences, timing constraints

![alt text](diagrams/tla_actions_flow.png)