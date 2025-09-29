# Alpenglow Certificates - GraphViz Diagrams

This directory contains GraphViz diagrams for the Alpenglow Consensus Protocol certificate generation system, based on the TLA+ specification in `alpenglowCertificates.tla`.

## Diagrams

### 1. System Overview (`alpenglowCertificates_overview`)
- **Files**: `.dot`, `.png`, `.svg`
- **Description**: Comprehensive overview showing all components and their relationships
- **Features**:
  - System components (Nodes, Slots, Blocks, Stakes)
  - Vote types from Table 5 of the whitepaper
  - Certificate types from Table 6 of the whitepaper
  - Finalization mechanisms
  - Safety and liveness properties

### 2. State Transitions (`alpenglowCertificates_states`)
- **Files**: `.dot`, `.png`, `.svg`
- **Description**: State transition diagram showing the protocol flow
- **Features**:
  - Initial state to finalized state progression
  - Vote thresholds and certificate generation
  - Feedback loops and safety constraints

## Key Components Visualized

### Vote Types (Table 5)
- **NotarVote**: Primary notarization votes
- **SkipVote**: Primary skip votes
- **NotarFallbackVote**: Backup notarization votes (SafeToNotar condition)
- **SkipFallbackVote**: Backup skip votes (SafeToSkip condition)
- **FinalVote**: Final confirmation votes

### Certificate Types (Table 6)
- **FastFinalizationCert**: ≥80% NotarVote stake
- **NotarizationCert**: ≥60% NotarVote stake
- **NotarFallbackCert**: ≥60% combined notar stake
- **SkipCert**: ≥60% combined skip stake
- **FinalizationCert**: ≥60% FinalVote stake

### Finalization Paths
1. **Fast Path**: FastFinalizationCert → Direct finalization
2. **Slow Path**: NotarizationCert + FinalizationCert → Conditional finalization

## Viewing the Diagrams

- **PNG files**: Standard image format, good for inclusion in documents
- **SVG files**: Vector format, scalable and good for web display
- **DOT files**: Source GraphViz files, editable

To regenerate diagrams:
```bash
dot -Tpng alpenglowCertificates_overview.dot -o alpenglowCertificates_overview.png
dot -Tsvg alpenglowCertificates_overview.dot -o alpenglowCertificates_overview.svg
dot -Tpng alpenglowCertificates_states.dot -o alpenglowCertificates_states.png
dot -Tsvg alpenglowCertificates_states.dot -o alpenglowCertificates_states.svg
```

## References
- Solana Alpenglow whitepaper sections 2.4 and 2.5
- TLA+ specification: `alpenglowCertificates.tla`
- Certificate generation conditions from Table 6
- Pool events from Definition 15 and 16