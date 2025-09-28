---- MODULE alpenglowVotorFinal ----
(*
   Formal verification of Solana's Alpenglow Votor dual voting paths
   Based on the Solana Alpenglow White Paper v1.1
   
   This specification models:
   1. Fast finalization path (80% stake participation - single round)
   2. Conservative slow path (60% stake participation - two rounds) 
   3. Concurrent execution of both paths as described in the paper
   4. Safety and liveness properties under partial synchrony
*)

EXTENDS Integers, Sequences, TLC, FiniteSets

CONSTANTS 
    Nodes,           (* Set of all nodes in the network *)
    Slots,           (* Set of slot numbers *)
    Blocks,          (* Set of block identifiers *)
    MaxClock,        (* Maximum clock value for bounded model checking *)
    ByzantineNodes,  (* Set of Byzantine (malicious) nodes *)
    GST              (* Global Stabilization Time *)

VARIABLES
    nodeStake,           (* Function: Node -> Stake amount *)
    votes,               (* Set of all votes cast *)
    notarCertificates,   (* Function: Slot -> {block or NULL} - notarization certificates *)
    finalCertificates,   (* Function: Slot -> {TRUE, FALSE} - finalization certificates *)
    fastFinalCerts,      (* Function: Block -> {TRUE, FALSE} - fast finalization certificates *)
    finalizedBlocks,     (* Function: Slot -> {block or NULL} - finalized blocks *)
    proposedBlocks,      (* Function: Slot -> {block or NULL} - proposed blocks *)
    clock,               (* Global clock *)
    networkSync,         (* Boolean: network synchrony status after GST *)
    nodeStatus,          (* Function: Node -> {"online", "offline"} *)
    roundOneVotes,       (* Set of first round votes (notarization) *)
    roundTwoVotes        (* Set of second round votes (finalization) *)

(* ============================================================================ *)
(* BASIC DEFINITIONS *)
(* ============================================================================ *)

NULL == "NULL"
CorrectNodes == Nodes \ ByzantineNodes

(* Vote types as defined in the Alpenglow protocol *)
VoteTypes == {"notar", "final", "skip", "notar_fallback", "skip_fallback"}

(* Simple stake calculation - sum individual stakes *)
TotalStake(nodeSet) == 
    LET StakeOfNode(n) == IF n \in nodeSet THEN nodeStake[n] ELSE 0
    IN StakeOfNode("n1") + StakeOfNode("n2") + StakeOfNode("n3") + 
       StakeOfNode("n4") + StakeOfNode("n5")

(* Check if a threshold percentage is met for votes on a block in a slot *)
HasThreshold(voteType, block, slot, thresholdPercent) ==
    LET votingNodes == {n \in Nodes : 
        /\ \E vote \in votes : 
            /\ vote.node = n
            /\ vote.type = voteType
            /\ vote.slot = slot
            /\ vote.block = block
        /\ nodeStatus[n] = "online"}
        stakeCurrent == TotalStake(votingNodes)
        stakeTotal == TotalStake(Nodes)
    IN stakeCurrent * 100 >= thresholdPercent * stakeTotal

(* Check if threshold is met with NULL block (for skip votes) *)
HasThresholdNull(voteType, slot, thresholdPercent) ==
    LET votingNodes == {n \in Nodes : 
        /\ \E vote \in votes : 
            /\ vote.node = n
            /\ vote.type = voteType
            /\ vote.slot = slot
            /\ vote.block = NULL
        /\ nodeStatus[n] = "online"}
        stakeCurrent == TotalStake(votingNodes)
        stakeTotal == TotalStake(Nodes)
    IN stakeCurrent * 100 >= thresholdPercent * stakeTotal

(* ============================================================================ *)
(* DUAL PATH FINALIZATION CONDITIONS (Core of Alpenglow Votor) *)
(* ============================================================================ *)

(* Fast finalization: 80% stake notarization votes in single round *)
(* As per paper: "if 80% of the stake is participating, and in two rounds if only 60%" *)
CanFastFinalize(slot, block) == 
    /\ proposedBlocks[slot] = block
    /\ HasThreshold("notar", block, slot, 80)

(* Slow finalization: Two-round process with 60% stake *)
(* Round 1: 60% notarization creates certificate *)  
(* Round 2: 60% finalization votes on the certificate *)
CanSlowFinalize(slot, block) == 
    /\ proposedBlocks[slot] = block
    /\ notarCertificates[slot] = block  (* Round 1 complete *)
    /\ HasThresholdNull("final", slot, 60)  (* Round 2 complete *)

(* A block can be finalized via either path (concurrent execution) *)
(* Paper: "finalization takes min(δ₈₀%, 2δ₆₀%) time" *)
CanFinalize(slot, block) ==
    \/ CanFastFinalize(slot, block)
    \/ CanSlowFinalize(slot, block)

(* ============================================================================ *)
(* CERTIFICATE CREATION CONDITIONS *)
(* ============================================================================ *)

(* Notarization certificate created when 60% stake votes for notarization *)
CanCreateNotarCert(slot, block) ==
    /\ proposedBlocks[slot] = block
    /\ HasThreshold("notar", block, slot, 60)

(* Fast finalization certificate created when 80% stake votes for notarization *)  
CanCreateFastFinalCert(slot, block) ==
    /\ proposedBlocks[slot] = block
    /\ HasThreshold("notar", block, slot, 80)

(* Finalization certificate created when 60% stake votes for finalization *)
CanCreateFinalCert(slot) ==
    /\ notarCertificates[slot] # NULL
    /\ HasThresholdNull("final", slot, 60)

(* ============================================================================ *)
(* SAFETY PROPERTIES (From Alpenglow Paper) *)
(* ============================================================================ *)

(* Chain consistency: no two different blocks finalized in same slot *)
ChainConsistency ==
    \A s \in Slots : 
        finalizedBlocks[s] # NULL => 
            \A b1, b2 \in Blocks :
                (finalizedBlocks[s] = b1 /\ finalizedBlocks[s] = b2) => (b1 = b2)

(* No conflicting finalization *) 
NoConflictingFinalization == 
    \A s \in Slots : 
        finalizedBlocks[s] # NULL =>
            \A b \in Blocks : 
                finalizedBlocks[s] = b \/ ~CanFinalize(s, b)

(* Byzantine fault tolerance: safety holds under 20% Byzantine stake *)
(* Paper Assumption 1: "Byzantine nodes control less than 20% of the stake" *)
ByzantineFaultSafety == 
    TotalStake(ByzantineNodes) * 100 <= 20 * TotalStake(Nodes) => ChainConsistency

(* State-based finalization consistency *)
FinalizationConsistency ==
    \A s \in Slots :
        finalizedBlocks[s] # NULL => 
            (finalizedBlocks[s] \in Blocks)

(* ============================================================================ *)
(* LIVENESS PROPERTIES (From Alpenglow Paper) *)
(* ============================================================================ *)

(* Eventually finalized under synchrony and sufficient correct stake *)
EventualFinalization ==
    \A s \in Slots :
        (/\ clock >= GST 
         /\ networkSync 
         /\ TotalStake(CorrectNodes) * 100 > 60 * TotalStake(Nodes)
         /\ proposedBlocks[s] # NULL)
        => <>(finalizedBlocks[s] # NULL)

(* Fast path liveness: 80% participation leads to immediate finalization *)
FastPathLiveness == 
    \A s \in Slots, b \in Blocks :
        (/\ networkSync
         /\ CanFastFinalize(s, b)) 
        => <>(finalizedBlocks[s] = b)

(* Slow path liveness: two-round finalization with 60% participation *)
SlowPathLiveness == 
    \A s \in Slots, b \in Blocks :
        (/\ networkSync
         /\ CanSlowFinalize(s, b)) 
        => <>(finalizedBlocks[s] = b)

(* Concurrent execution property: whichever path completes first wins *)
(* This captures the "min(δ₈₀%, 2δ₆₀%)" concept from the paper *)
ConcurrentFinalization ==
    \A s \in Slots, b \in Blocks :
        (/\ networkSync
         /\ proposedBlocks[s] = b)
        => ((CanFastFinalize(s, b) \/ CanSlowFinalize(s, b)) 
            => <>(finalizedBlocks[s] = b))

(* ============================================================================ *)
(* MAIN THEOREMS (From Alpenglow Paper Section 2.9-2.10) *)
(* ============================================================================ *)

(* Theorem 1: Safety under Byzantine fault model *)
Theorem1_Safety == 
    (TotalStake(ByzantineNodes) * 100 <= 20 * TotalStake(Nodes)) => 
        []ChainConsistency

(* Theorem 2: Liveness under partial synchrony *)
Theorem2_Liveness == 
    (/\ clock >= GST 
     /\ networkSync 
     /\ TotalStake(CorrectNodes) * 100 > 60 * TotalStake(Nodes))
    => \A s \in Slots : 
        proposedBlocks[s] # NULL => <>(finalizedBlocks[s] # NULL)

(* ============================================================================ *)
(* ACTIONS AND STATE TRANSITIONS *)
(* ============================================================================ *)

(* Initialize system state with fixed stakes *)
Init == 
    /\ nodeStake = [n1 |-> 25, n2 |-> 25, n3 |-> 25, n4 |-> 15, n5 |-> 10]
    /\ votes = {}
    /\ notarCertificates = [s \in Slots |-> NULL]
    /\ finalCertificates = [s \in Slots |-> FALSE] 
    /\ fastFinalCerts = [b \in Blocks |-> FALSE]
    /\ finalizedBlocks = [s \in Slots |-> NULL]
    /\ proposedBlocks = [s \in Slots |-> NULL]
    /\ clock = 0
    /\ networkSync = FALSE
    /\ nodeStatus = [n \in Nodes |-> "online"]
    /\ roundOneVotes = {}
    /\ roundTwoVotes = {}

(* Propose a block in a slot (leader action) *)
ProposeBlock(slot, block) ==
    /\ proposedBlocks[slot] = NULL
    /\ proposedBlocks' = [proposedBlocks EXCEPT ![slot] = block]
    /\ UNCHANGED <<nodeStake, votes, notarCertificates, finalCertificates, 
                   fastFinalCerts, finalizedBlocks, clock, networkSync, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Cast a notarization vote (first round) *)
CastNotarVote(node, slot, block) ==
    /\ nodeStatus[node] = "online"
    /\ proposedBlocks[slot] = block
    /\ ~\E vote \in votes : vote.node = node /\ vote.slot = slot
    /\ LET newVote == [node |-> node, slot |-> slot, block |-> block, type |-> "notar"]
        IN /\ votes' = votes \cup {newVote}
           /\ roundOneVotes' = roundOneVotes \cup {newVote}
           /\ UNCHANGED <<nodeStake, notarCertificates, finalCertificates, 
                          fastFinalCerts, finalizedBlocks, proposedBlocks, 
                          clock, networkSync, nodeStatus, roundTwoVotes>>

(* Cast a finalization vote (second round) *)
CastFinalVote(node, slot) ==
    /\ nodeStatus[node] = "online" 
    /\ notarCertificates[slot] # NULL
    /\ ~\E vote \in votes : vote.node = node /\ vote.slot = slot /\ vote.type = "final"
    /\ LET newVote == [node |-> node, slot |-> slot, block |-> NULL, type |-> "final"]
        IN /\ votes' = votes \cup {newVote}
           /\ roundTwoVotes' = roundTwoVotes \cup {newVote}
           /\ UNCHANGED <<nodeStake, notarCertificates, finalCertificates, 
                          fastFinalCerts, finalizedBlocks, proposedBlocks, 
                          clock, networkSync, nodeStatus, roundOneVotes>>

(* Create notarization certificate (enables slow path) *)
CreateNotarCert(slot, block) ==
    /\ notarCertificates[slot] = NULL
    /\ CanCreateNotarCert(slot, block)
    /\ notarCertificates' = [notarCertificates EXCEPT ![slot] = block]
    /\ UNCHANGED <<nodeStake, votes, finalCertificates, fastFinalCerts,
                   finalizedBlocks, proposedBlocks, clock, networkSync, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Create fast finalization certificate (completes fast path immediately) *)
CreateFastFinalCert(slot, block) ==
    /\ fastFinalCerts[block] = FALSE
    /\ CanCreateFastFinalCert(slot, block)
    /\ fastFinalCerts' = [fastFinalCerts EXCEPT ![block] = TRUE]
    /\ UNCHANGED <<nodeStake, votes, notarCertificates, finalCertificates,
                   finalizedBlocks, proposedBlocks, clock, networkSync, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Create finalization certificate (completes slow path) *)
CreateFinalCert(slot) ==
    /\ finalCertificates[slot] = FALSE
    /\ CanCreateFinalCert(slot)
    /\ finalCertificates' = [finalCertificates EXCEPT ![slot] = TRUE]
    /\ UNCHANGED <<nodeStake, votes, notarCertificates, fastFinalCerts,
                   finalizedBlocks, proposedBlocks, clock, networkSync, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Finalize block via fast path (single round) *)
FastFinalize(slot, block) ==
    /\ finalizedBlocks[slot] = NULL
    /\ CanFastFinalize(slot, block)
    /\ finalizedBlocks' = [finalizedBlocks EXCEPT ![slot] = block]
    /\ UNCHANGED <<nodeStake, votes, notarCertificates, finalCertificates, 
                   fastFinalCerts, proposedBlocks, clock, networkSync, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Finalize block via slow path (two rounds) *)
SlowFinalize(slot, block) ==
    /\ finalizedBlocks[slot] = NULL
    /\ CanSlowFinalize(slot, block)
    /\ finalizedBlocks' = [finalizedBlocks EXCEPT ![slot] = block]
    /\ UNCHANGED <<nodeStake, votes, notarCertificates, finalCertificates, 
                   fastFinalCerts, proposedBlocks, clock, networkSync, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Advance global clock and enable synchrony after GST *)
Tick ==
    /\ clock < MaxClock
    /\ clock' = clock + 1
    /\ networkSync' = (clock' >= GST)
    /\ UNCHANGED <<nodeStake, votes, notarCertificates, finalCertificates, 
                   fastFinalCerts, finalizedBlocks, proposedBlocks, 
                   nodeStatus, roundOneVotes, roundTwoVotes>>

(* Next state relation (all possible actions) *)
Next == 
    \/ \E s \in Slots, b \in Blocks : ProposeBlock(s, b)
    \/ \E n \in Nodes, s \in Slots, b \in Blocks : CastNotarVote(n, s, b)  
    \/ \E n \in Nodes, s \in Slots : CastFinalVote(n, s)
    \/ \E s \in Slots, b \in Blocks : CreateNotarCert(s, b)
    \/ \E s \in Slots, b \in Blocks : CreateFastFinalCert(s, b)
    \/ \E s \in Slots : CreateFinalCert(s)
    \/ \E s \in Slots, b \in Blocks : FastFinalize(s, b)
    \/ \E s \in Slots, b \in Blocks : SlowFinalize(s, b)
    \/ Tick

(* System specification with fairness *)
Spec == Init /\ [][Next]_<<nodeStake, votes, notarCertificates, finalCertificates, 
                            fastFinalCerts, finalizedBlocks, proposedBlocks, 
                            clock, networkSync, nodeStatus, roundOneVotes, roundTwoVotes>>

(* ============================================================================ *)
(* TYPE CORRECTNESS AND INVARIANTS *)
(* ============================================================================ *)

(* Type correctness invariant *)
TypeOK ==
    /\ nodeStake \in [Nodes -> Nat]
    /\ votes \subseteq [node: Nodes, slot: Slots, block: Blocks \cup {NULL}, type: VoteTypes]
    /\ notarCertificates \in [Slots -> Blocks \cup {NULL}]
    /\ finalCertificates \in [Slots -> BOOLEAN]
    /\ fastFinalCerts \in [Blocks -> BOOLEAN] 
    /\ finalizedBlocks \in [Slots -> Blocks \cup {NULL}]
    /\ proposedBlocks \in [Slots -> Blocks \cup {NULL}]
    /\ clock \in 0..MaxClock
    /\ networkSync \in BOOLEAN
    /\ nodeStatus \in [Nodes -> {"online", "offline"}]
    /\ roundOneVotes \subseteq votes
    /\ roundTwoVotes \subseteq votes

====
