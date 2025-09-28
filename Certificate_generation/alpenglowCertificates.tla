---------------------------- MODULE alpenglowCertificates ----------------------------
(***************************************************************************)
(* TLA+ specification for Solana Alpenglow consensus protocol focusing on  *)
(* certificate generation and aggregation as described in the whitepaper   *)
(* sections 2.4 and 2.5                                                   *)
(***************************************************************************)

EXTENDS Naturals, FiniteSets, Sequences, TLC

CONSTANTS 
    Nodes,           \* Set of all nodes in the network
    Slots,           \* Set of slot numbers  
    Blocks,          \* Set of possible block hashes
    MaxSlots         \* Maximum number of slots to explore

VARIABLES
    nodeStake,       \* Function: Node -> Stake percentage (as natural number 1-100)
    pools,           \* Function: Node -> Pool state for that node
    certificates,    \* Function: Slot -> Set of certificates for that slot
    finalized,       \* Set of finalized blocks
    time,            \* Current logical time
    messages         \* Set of all messages sent in the network

vars == <<nodeStake, pools, certificates, finalized, time, messages>>

----------------------------------------------------------------------------

(***************************************************************************)
(* Type definitions and helper functions                                   *)
(***************************************************************************)

\* Vote types as defined in Table 5 of the whitepaper
VoteTypes == {"NotarVote", "NotarFallbackVote", "SkipVote", "SkipFallbackVote", "FinalVote"}

\* Certificate types as defined in Table 6 of the whitepaper  
CertTypes == {"FastFinalizationCert", "NotarizationCert", "NotarFallbackCert", "SkipCert", "FinalizationCert"}

\* NULL value for empty references
NULL == "NULL"

\* A vote message structure
VoteMessage == [type: VoteTypes, slot: Nat, block: STRING, sender: Nodes, signature: Nat]

\* A certificate structure  
CertificateMessage == [type: CertTypes, slot: Nat, block: STRING, totalStake: Nat]

----------------------------------------------------------------------------

(***************************************************************************)
(* Helper functions for stake calculations                                *)
(***************************************************************************)

\* Recursive function to sum node stakes  
RECURSIVE SumStakes(_)
SumStakes(S) == 
    IF S = {} THEN 0 
    ELSE LET n == CHOOSE x \in S : TRUE 
         IN nodeStake[n] + SumStakes(S \ {n})

\* Recursive function to sum numeric values         
RECURSIVE SumValues(_)         
SumValues(S) == 
    IF S = {} THEN 0 
    ELSE LET v == CHOOSE x \in S : TRUE 
         IN v + SumValues(S \ {v})

----------------------------------------------------------------------------

(***************************************************************************)
(* Initial state and type invariants                                      *)
(***************************************************************************)

TypeInvariant ==
    /\ nodeStake \in [Nodes -> Nat]
    /\ certificates \in [Slots -> SUBSET CertificateMessage]
    /\ finalized \subseteq Blocks
    /\ time \in Nat
    /\ messages \subseteq VoteMessage \cup CertificateMessage

\* Sum of all node stakes should be reasonable (relaxed for testing)  
StakeDistributionConstraint ==
    SumStakes(Nodes) > 90  \* At least 90% total stake

\* Initialize empty pool structure for a node
EmptyPool == [
    notarVotes |-> [s \in Slots |-> [b \in Blocks |-> NULL]],
    skipVotes |-> [s \in Slots |-> NULL],
    notarFallbackVotes |-> [s \in Slots |-> [b \in Blocks |-> <<>>]],
    skipFallbackVotes |-> [s \in Slots |-> NULL], 
    finalVotes |-> [s \in Slots |-> NULL],
    certificates |-> [s \in Slots |-> {}]
]

Init ==
    \* Fixed equal stake distribution to avoid state explosion
    /\ nodeStake = [n \in Nodes |-> 34]  \* Simple: each node has 34% (total > 100 but acceptable for testing)
    /\ pools = [n \in Nodes |-> EmptyPool]
    /\ certificates = [s \in Slots |-> {}]
    /\ finalized = {}
    /\ time = 0
    /\ messages = {}

----------------------------------------------------------------------------

(***************************************************************************)
(* Helper functions for stake calculations                                 *)
(***************************************************************************)

\* Calculate total stake of nodes that voted for a specific block in a slot
NotarStakeForBlock(s, b) ==
    LET votesForBlock == {msg \in messages : 
            msg.type = "NotarVote" /\ msg.slot = s /\ msg.block = b}
        voters == {msg.sender : msg \in votesForBlock}
    IN SumStakes(voters)

\* Calculate total skip votes stake for a slot
SkipStakeForSlot(s) ==
    LET skipVotes == {msg \in messages : msg.type = "SkipVote" /\ msg.slot = s}
        voters == {msg.sender : msg \in skipVotes}
    IN SumStakes(voters)

\* Calculate notar-fallback votes stake for a block
NotarFallbackStakeForBlock(s, b) ==
    LET fallbackVotes == {msg \in messages : 
            msg.type = "NotarFallbackVote" /\ msg.slot = s /\ msg.block = b}
        voters == {msg.sender : msg \in fallbackVotes}
    IN SumStakes(voters)

\* Calculate skip-fallback votes stake for a slot
SkipFallbackStakeForSlot(s) ==
    LET skipFallbackVotes == {msg \in messages : 
            msg.type = "SkipFallbackVote" /\ msg.slot = s}
        voters == {msg.sender : msg \in skipFallbackVotes}
    IN SumStakes(voters)

\* Calculate final votes stake for a slot
FinalStakeForSlot(s) ==
    LET finalVotes == {msg \in messages : msg.type = "FinalVote" /\ msg.slot = s}
        voters == {msg.sender : msg \in finalVotes}
    IN SumStakes(voters)

\* Combined stake for notarization (notarVote + notarFallbackVote)
CombinedNotarStake(s, b) ==
    NotarStakeForBlock(s, b) + NotarFallbackStakeForBlock(s, b)

\* Combined stake for skip (skipVote + skipFallbackVote)  
CombinedSkipStake(s) ==
    SkipStakeForSlot(s) + SkipFallbackStakeForSlot(s)

----------------------------------------------------------------------------

(***************************************************************************)
(* Certificate generation conditions from Table 6                         *)
(***************************************************************************)

\* Fast-Finalization Certificate: NotarVote Σ ≥ 80%
CanGenerateFastFinalizationCert(s, b) ==
    NotarStakeForBlock(s, b) >= 80

\* Notarization Certificate: NotarVote Σ ≥ 60%  
CanGenerateNotarizationCert(s, b) ==
    NotarStakeForBlock(s, b) >= 60

\* Notar-Fallback Certificate: (NotarVote or NotarFallbackVote) Σ ≥ 60%
CanGenerateNotarFallbackCert(s, b) ==
    CombinedNotarStake(s, b) >= 60

\* Skip Certificate: (SkipVote or SkipFallbackVote) Σ ≥ 60%
CanGenerateSkipCert(s) ==
    CombinedSkipStake(s) >= 60

\* Finalization Certificate: FinalVote Σ ≥ 60%
CanGenerateFinalizationCert(s) ==
    FinalStakeForSlot(s) >= 60

----------------------------------------------------------------------------

(***************************************************************************)
(* Pool events from Definition 15 and 16                                  *)
(***************************************************************************)

\* SafeToNotar condition from Definition 16
SafeToNotarCondition(s, b, node) ==
    /\ \* Node must have already voted in slot s, but not to notarize b
       \E msg \in messages : msg.sender = node /\ msg.slot = s 
    /\ ~ \E msg \in messages : 
           msg.sender = node /\ msg.slot = s /\ msg.type = "NotarVote" /\ msg.block = b
    /\ \* One of the two conditions must hold:
       \/ NotarStakeForBlock(s, b) >= 40
       \/ /\ SkipStakeForSlot(s) + NotarStakeForBlock(s, b) >= 60
          /\ NotarStakeForBlock(s, b) >= 20

\* SafeToSkip condition from Definition 16  
SafeToSkipCondition(s, node) ==
    /\ \* Node must have already voted in slot s, but not to skip s
       \E msg \in messages : msg.sender = node /\ msg.slot = s
    /\ ~ \E msg \in messages : 
           msg.sender = node /\ msg.slot = s /\ msg.type = "SkipVote"
    /\ \* Condition: skip(s) + Σ(b)notar(b) - max(b)notar(b) >= 40%
       LET totalSkip == SkipStakeForSlot(s)
           allNotarStakes == {NotarStakeForBlock(s, b) : b \in Blocks}
           sumNotarStakes == SumValues(allNotarStakes)
           maxNotarStake == IF allNotarStakes = {} THEN 0 
                           ELSE CHOOSE max \in allNotarStakes : 
                               \A other \in allNotarStakes : other <= max
       IN totalSkip + sumNotarStakes - maxNotarStake >= 40

----------------------------------------------------------------------------

(***************************************************************************)
(* Actions for voting                                                      *)
(***************************************************************************)

\* A node casts a notarization vote for a block
CastNotarVote(node, slot, block) ==
    /\ slot \in Slots
    /\ block \in Blocks  
    /\ node \in Nodes
    /\ \* Node hasn't voted in this slot yet
       ~ \E msg \in messages : msg.sender = node /\ msg.slot = slot
    /\ \* Add the vote message
       messages' = messages \cup {[
           type |-> "NotarVote",
           slot |-> slot,
           block |-> block, 
           sender |-> node,
           signature |-> time  \* Simple signature using current time
       ]}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, certificates, finalized>>

\* A node casts a skip vote for a slot
CastSkipVote(node, slot) ==
    /\ slot \in Slots
    /\ node \in Nodes
    /\ \* Node hasn't voted in this slot yet
       ~ \E msg \in messages : msg.sender = node /\ msg.slot = slot
    /\ \* Add the skip vote message
       messages' = messages \cup {[
           type |-> "SkipVote",
           slot |-> slot,
           block |-> NULL,
           sender |-> node,
           signature |-> time
       ]}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, certificates, finalized>>

\* A node casts a notar-fallback vote
CastNotarFallbackVote(node, slot, block) ==
    /\ slot \in Slots
    /\ block \in Blocks
    /\ node \in Nodes
    /\ SafeToNotarCondition(slot, block, node)
    /\ \* Limit notar-fallback votes per node per slot per block (max 3)
       Cardinality({msg \in messages : 
           msg.sender = node /\ msg.slot = slot /\ msg.block = block /\ msg.type = "NotarFallbackVote"}) < 3
    /\ \* Add the notar-fallback vote message
       messages' = messages \cup {[
           type |-> "NotarFallbackVote",
           slot |-> slot,
           block |-> block,
           sender |-> node,
           signature |-> time
       ]}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, certificates, finalized>>

\* A node casts a skip-fallback vote  
CastSkipFallbackVote(node, slot) ==
    /\ slot \in Slots
    /\ node \in Nodes
    /\ SafeToSkipCondition(slot, node)
    /\ \* Node hasn't cast a skip-fallback vote for this slot yet
       ~ \E msg \in messages : 
           msg.sender = node /\ msg.slot = slot /\ msg.type = "SkipFallbackVote"
    /\ \* Add the skip-fallback vote message
       messages' = messages \cup {[
           type |-> "SkipFallbackVote",
           slot |-> slot,
           block |-> NULL,
           sender |-> node,
           signature |-> time
       ]}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, certificates, finalized>>

\* A node casts a final vote for a slot
CastFinalVote(node, slot) ==
    /\ slot \in Slots
    /\ node \in Nodes
    /\ \* Node must have seen a notarization certificate for this slot
       \E b \in Blocks : 
           [type |-> "NotarizationCert", slot |-> slot, block |-> b, totalStake |-> NotarStakeForBlock(slot, b)] \in certificates[slot]
    /\ \* Node hasn't cast a final vote for this slot yet
       ~ \E msg \in messages : 
           msg.sender = node /\ msg.slot = slot /\ msg.type = "FinalVote"
    /\ \* Add the final vote message
       messages' = messages \cup {[
           type |-> "FinalVote",
           slot |-> slot,
           block |-> NULL,
           sender |-> node,
           signature |-> time
       ]}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, certificates, finalized>>

----------------------------------------------------------------------------

(***************************************************************************)
(* Actions for certificate generation                                      *)
(***************************************************************************)

\* Generate a Fast-Finalization certificate when conditions are met
GenerateFastFinalizationCert(slot, block) ==
    /\ slot \in Slots
    /\ block \in Blocks
    /\ CanGenerateFastFinalizationCert(slot, block)
    /\ \* Must have NotarizationCert first (certificate hierarchy)
       [type |-> "NotarizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)] \in certificates[slot]
    /\ \* Certificate doesn't already exist
       ~ [type |-> "FastFinalizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)] \in certificates[slot]
    /\ \* Add the certificate
       certificates' = [certificates EXCEPT ![slot] = certificates[slot] \cup {
           [type |-> "FastFinalizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)]
       }]
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, finalized>>

\* Generate a Notarization certificate
GenerateNotarizationCert(slot, block) ==
    /\ slot \in Slots
    /\ block \in Blocks
    /\ CanGenerateNotarizationCert(slot, block)
    /\ \* Certificate doesn't already exist
       ~ [type |-> "NotarizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)] \in certificates[slot]
    /\ certificates' = [certificates EXCEPT ![slot] = certificates[slot] \cup {
           [type |-> "NotarizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)]
       }]
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, finalized>>

\* Generate a Notar-Fallback certificate
GenerateNotarFallbackCert(slot, block) ==
    /\ slot \in Slots
    /\ block \in Blocks
    /\ CanGenerateNotarFallbackCert(slot, block)
    /\ \* Certificate doesn't already exist
       ~ [type |-> "NotarFallbackCert", slot |-> slot, block |-> block, totalStake |-> CombinedNotarStake(slot, block)] \in certificates[slot]
    /\ certificates' = [certificates EXCEPT ![slot] = certificates[slot] \cup {
           [type |-> "NotarFallbackCert", slot |-> slot, block |-> block, totalStake |-> CombinedNotarStake(slot, block)]
       }]
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, finalized>>

\* Generate a Skip certificate
GenerateSkipCert(slot) ==
    /\ slot \in Slots
    /\ CanGenerateSkipCert(slot)
    /\ \* Certificate doesn't already exist
       ~ [type |-> "SkipCert", slot |-> slot, block |-> NULL, totalStake |-> CombinedSkipStake(slot)] \in certificates[slot]
    /\ certificates' = [certificates EXCEPT ![slot] = certificates[slot] \cup {
           [type |-> "SkipCert", slot |-> slot, block |-> NULL, totalStake |-> CombinedSkipStake(slot)]
       }]
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, finalized>>

\* Generate a Finalization certificate
GenerateFinalizationCert(slot) ==
    /\ slot \in Slots
    /\ CanGenerateFinalizationCert(slot)
    /\ \* Certificate doesn't already exist
       ~ [type |-> "FinalizationCert", slot |-> slot, block |-> NULL, totalStake |-> FinalStakeForSlot(slot)] \in certificates[slot]
    /\ certificates' = [certificates EXCEPT ![slot] = certificates[slot] \cup {
           [type |-> "FinalizationCert", slot |-> slot, block |-> NULL, totalStake |-> FinalStakeForSlot(slot)]
       }]
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, finalized>>

----------------------------------------------------------------------------

(***************************************************************************)
(* Block finalization actions from Definition 14                          *)
(***************************************************************************)

\* Fast-finalize a block when fast-finalization certificate exists
FastFinalizeBlock(block) ==
    /\ block \in Blocks
    /\ block \notin finalized
    /\ \* Fast-finalization certificate exists for this block
       \E slot \in Slots :
           [type |-> "FastFinalizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)] \in certificates[slot]
    /\ finalized' = finalized \cup {block}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, certificates>>

\* Slow-finalize a block when finalization certificate exists for its slot
SlowFinalizeBlock(slot, block) ==
    /\ slot \in Slots
    /\ block \in Blocks
    /\ block \notin finalized
    /\ \* Finalization certificate exists for this slot
       [type |-> "FinalizationCert", slot |-> slot, block |-> NULL, totalStake |-> FinalStakeForSlot(slot)] \in certificates[slot]
    /\ \* Block must be notarized in this slot
       [type |-> "NotarizationCert", slot |-> slot, block |-> block, totalStake |-> NotarStakeForBlock(slot, block)] \in certificates[slot]
    /\ finalized' = finalized \cup {block}
    /\ time' = time + 1
    /\ UNCHANGED <<nodeStake, pools, messages, certificates>>

----------------------------------------------------------------------------

(***************************************************************************)
(* Next state relation                                                     *)
(***************************************************************************)

Next ==
    \* Voting actions
    \/ \E node \in Nodes, slot \in Slots, block \in Blocks :
        CastNotarVote(node, slot, block)
    \/ \E node \in Nodes, slot \in Slots :
        CastSkipVote(node, slot)  
    \/ \E node \in Nodes, slot \in Slots, block \in Blocks :
        CastNotarFallbackVote(node, slot, block)
    \/ \E node \in Nodes, slot \in Slots :
        CastSkipFallbackVote(node, slot)
    \/ \E node \in Nodes, slot \in Slots :
        CastFinalVote(node, slot)
    \* Certificate generation actions
    \/ \E slot \in Slots, block \in Blocks :
        GenerateFastFinalizationCert(slot, block)
    \/ \E slot \in Slots, block \in Blocks :
        GenerateNotarizationCert(slot, block)
    \/ \E slot \in Slots, block \in Blocks :
        GenerateNotarFallbackCert(slot, block)
    \/ \E slot \in Slots :
        GenerateSkipCert(slot)
    \/ \E slot \in Slots :
        GenerateFinalizationCert(slot)
    \* Block finalization actions
    \/ \E block \in Blocks :
        FastFinalizeBlock(block)
    \/ \E slot \in Slots, block \in Blocks :
        SlowFinalizeBlock(slot, block)

----------------------------------------------------------------------------

(***************************************************************************)
(* Specification and model constraints                                     *)
(***************************************************************************)

\* The complete specification
Spec == Init /\ [][Next]_vars

\* Model constraint to limit state space exploration
ModelConstraint ==
    /\ time <= 8  \* Severely limit time steps
    /\ Cardinality(messages) <= 12  \* Severely limit messages
    /\ Cardinality(finalized) <= 2   \* At most 2 finalized blocks

----------------------------------------------------------------------------

(***************************************************************************)
(* Safety properties                                                       *)
(***************************************************************************)

\* Safety: No two different blocks can be fast-finalized in the same slot
SafetyNoConflictingFinalization ==
    \A s \in Slots, b1, b2 \in Blocks :
        /\ b1 # b2
        /\ [type |-> "FastFinalizationCert", slot |-> s, block |-> b1, totalStake |-> NotarStakeForBlock(s, b1)] \in certificates[s]
        => ~ [type |-> "FastFinalizationCert", slot |-> s, block |-> b2, totalStake |-> NotarStakeForBlock(s, b2)] \in certificates[s]

\* Certificate hierarchy: Fast-finalization implies notarization
CertificateHierarchy ==
    \A s \in Slots, b \in Blocks :
        [type |-> "FastFinalizationCert", slot |-> s, block |-> b, totalStake |-> NotarStakeForBlock(s, b)] \in certificates[s]
        => [type |-> "NotarizationCert", slot |-> s, block |-> b, totalStake |-> NotarStakeForBlock(s, b)] \in certificates[s]

\* Threshold properties based on Table 6
FastFinalizationThreshold ==
    \A s \in Slots, b \in Blocks :
        [type |-> "FastFinalizationCert", slot |-> s, block |-> b, totalStake |-> NotarStakeForBlock(s, b)] \in certificates[s]
        => NotarStakeForBlock(s, b) >= 80

NotarizationThreshold ==
    \A s \in Slots, b \in Blocks :
        [type |-> "NotarizationCert", slot |-> s, block |-> b, totalStake |-> NotarStakeForBlock(s, b)] \in certificates[s]
        => NotarStakeForBlock(s, b) >= 60

SkipThreshold ==
    \A s \in Slots :
        [type |-> "SkipCert", slot |-> s, block |-> NULL, totalStake |-> CombinedSkipStake(s)] \in certificates[s]
        => CombinedSkipStake(s) >= 60

FinalizationThreshold ==
    \A s \in Slots :
        [type |-> "FinalizationCert", slot |-> s, block |-> NULL, totalStake |-> FinalStakeForSlot(s)] \in certificates[s]
        => FinalStakeForSlot(s) >= 60

\* Pool storage limits from Definition 12  
PoolStorageLimits ==
    \A s \in Slots :
        /\ \* At most one notarization vote per node per slot per block
           \A n \in Nodes, b \in Blocks :
               Cardinality({msg \in messages : 
                   msg.sender = n /\ msg.slot = s /\ msg.block = b /\ msg.type = "NotarVote"}) <= 1
        /\ \* At most one skip vote per node per slot
           \A n \in Nodes :
               Cardinality({msg \in messages : 
                   msg.sender = n /\ msg.slot = s /\ msg.type = "SkipVote"}) <= 1
        /\ \* At most 3 notar-fallback votes per node per slot per block
           \A n \in Nodes, b \in Blocks :
               Cardinality({msg \in messages : 
                   msg.sender = n /\ msg.slot = s /\ msg.block = b /\ msg.type = "NotarFallbackVote"}) <= 3
        /\ \* At most one skip-fallback vote per node per slot
           \A n \in Nodes :
               Cardinality({msg \in messages : 
                   msg.sender = n /\ msg.slot = s /\ msg.type = "SkipFallbackVote"}) <= 1
        /\ \* At most one final vote per node per slot
           \A n \in Nodes :
               Cardinality({msg \in messages : 
                   msg.sender = n /\ msg.slot = s /\ msg.type = "FinalVote"}) <= 1

----------------------------------------------------------------------------

(***************************************************************************)
(* Liveness properties                                                     *)
(***************************************************************************)

\* Eventually, finalized blocks have certificates  
FinalizedBlocksHaveCertificates ==
    \A b \in finalized :
        \/ \E s \in Slots : 
            [type |-> "FastFinalizationCert", slot |-> s, block |-> b, totalStake |-> NotarStakeForBlock(s, b)] \in certificates[s]
        \/ \E s \in Slots :
            /\ [type |-> "FinalizationCert", slot |-> s, block |-> NULL, totalStake |-> FinalStakeForSlot(s)] \in certificates[s]
            /\ [type |-> "NotarizationCert", slot |-> s, block |-> b, totalStake |-> NotarStakeForBlock(s, b)] \in certificates[s]

\* Liveness: Eventually blocks get finalized (under fairness assumptions)
LivenessEventualFinalization ==
    \A s \in Slots, b \in Blocks :
        (NotarStakeForBlock(s, b) >= 80) ~> (b \in finalized)

====
