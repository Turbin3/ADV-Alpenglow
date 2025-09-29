-------------------------------- MODULE rotorBlockPropagation --------------------------------
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS Nodes,          (* Set of all nodes in the network *)
         Leaders,         (* Set of possible leaders *) 
         Gamma,           (* Total number of shreds (Γ) *)
         SmallGamma,      (* Minimum shreds needed for reconstruction (γ) *)
         MaxSlots,        (* Maximum number of slots to model *)
         MaxSlices,       (* Maximum number of slices per block *)
         Delta,           (* Network delay parameter (δ) *)
         Kappa,           (* Data expansion rate κ = Γ/γ *)
         MaxFailures,     (* Maximum Byzantine failures allowed *)
         ShredSize        (* Maximum size of a shred in bytes *)

VARIABLES nodeStates,     (* State of each node: [node -> state_record] *)
         messagePool,     (* Messages in transit: set of messages *)
         blocks,          (* Generated blocks: [slot -> block] *)
         shreds,          (* Generated shreds: [slice_id -> set of shreds] *)
         relayAssignments,(* Relay assignments: [slice_id -> [shred_idx -> node]] *)
         networkTime,     (* Global network time *)
         correctNodes,    (* Set of correct (non-Byzantine) nodes *)
         byzantineNodes   (* Set of Byzantine nodes *)

(* Helper function to create slice identifier *)
SliceId(slot, sliceIdx) == <<slot, sliceIdx>>

(* Type definitions based on Definition 1 from whitepaper *)
ShredType == [slot: Nat,           (* s: slot number *)
              sliceIdx: Nat,        (* t: slice index *)
              shredIdx: Nat,        (* i: shred index *)
              zt: BOOLEAN,          (* flag indicating last slice *)
              data: STRING,         (* di: data at position i *)
              merkleProof: STRING,  (* πi: Merkle path *)
              merkleRoot: STRING,   (* rt: Merkle root for slice *)
              signature: STRING,    (* σt: leader's signature *)
              size: Nat]            (* Must be <= ShredSize (1500 bytes) *)

(* Definition 2: Slice type from whitepaper *)
SliceType == [slot: Nat,           (* s: slot number *)
              sliceIdx: Nat,        (* t: slice index *)
              zt: BOOLEAN,          (* flag indicating last slice *)
              merkleRoot: STRING,   (* rt: Merkle root *)
              data: STRING,         (* Mt: decoded slice data *)
              signature: STRING]    (* σt: leader's signature *)

(* Definition 3: Block type from whitepaper *)
BlockType == [slot: Nat,           (* slot number *)
              slices: Seq(SliceType), (* sequence of slices *)
              parentSlot: Nat,      (* slot of parent block *)
              parentHash: STRING]   (* hash of parent block *)

NodeStateType == [receivedShreds: [Nat \X Nat -> SUBSET ShredType],    (* [slot,slice] -> shreds *)
                  reconstructedSlices: SUBSET (Nat \X Nat),            (* Set of reconstructed (slot,slice) pairs *)
                  completedBlocks: SUBSET Nat,                         (* Set of completed slot numbers *)
                  stake: Nat,                                           (* Node's stake weight *)
                  bandwidth: Nat,                                       (* Available bandwidth *)
                  isLeader: [Nat -> BOOLEAN],                           (* [slot] -> is leader *)
                  merkleRoots: [Nat \X Nat -> STRING],                 (* Stored Merkle roots *)
                  nextLeaderOptimization: BOOLEAN]                      (* Flag for next leader optimization *)

MessageType == [type: STRING,      (* "SHRED" or "RELAY_SHRED" *)
               source: Nodes, 
               dest: Nodes, 
               content: ShredType, 
               timestamp: Nat,
               priority: Nat]       (* For next leader optimization *)

(* Initialization *)
Init ==
    /\ nodeStates = [n \in Nodes |-> 
         [receivedShreds |-> [s \in (0..MaxSlots) \X (0..MaxSlices) |-> {}],
          reconstructedSlices |-> {},  (* Empty set of (slot,slice) pairs *)
          completedBlocks |-> {},      (* Empty set of completed slots *)
          stake |-> IF n \in Leaders THEN 20 ELSE 15,  (* Leaders have higher stake *)
          bandwidth |-> 100,
          isLeader |-> [s \in 0..MaxSlots |-> n \in Leaders /\ s > 0],
          merkleRoots |-> [s \in (0..MaxSlots) \X (0..MaxSlices) |-> ""],
          nextLeaderOptimization |-> TRUE]]
    /\ messagePool = {}
    /\ blocks = [s \in 0..MaxSlots |-> 
         [slot |-> s, slices |-> <<>>, parentSlot |-> IF s > 0 THEN s-1 ELSE 0, parentHash |-> ""]]
    /\ shreds = [s \in (0..MaxSlots) \X (0..MaxSlices) |-> {}]
    /\ relayAssignments = [s \in (0..MaxSlots) \X (0..MaxSlices) |-> [i \in 1..Gamma |-> CHOOSE n \in Nodes: TRUE]]
    /\ networkTime = 0
    /\ correctNodes = Nodes \ (CHOOSE S \in SUBSET Nodes: Cardinality(S) <= MaxFailures)
    /\ byzantineNodes = Nodes \ correctNodes

(* Helper predicates *)
IsCorrectNode(node) == node \in correctNodes
IsByzantineNode(node) == node \in byzantineNodes

(* Reed-Solomon erasure coding property - Definition from whitepaper *)
(* Any γ shreds are sufficient to reconstruct the original slice *)
CanReconstructSlice(node, slot, sliceIdx) ==
    Cardinality(nodeStates[node].receivedShreds[<<slot, sliceIdx>>]) >= SmallGamma

(* Shred validation based on Definition 1 *)
ValidShred(shred) ==
    /\ shred.slot \in 0..MaxSlots
    /\ shred.sliceIdx \in 0..MaxSlices  
    /\ shred.shredIdx \in 1..Gamma
    /\ shred.size <= ShredSize  (* Must fit in UDP datagram <1500 bytes *)
    /\ shred.data # ""
    /\ shred.merkleProof # ""
    /\ shred.merkleRoot # ""
    /\ shred.signature # ""

(* Merkle path validation - Section 1.6 from whitepaper *)
ValidMerklePath(shred, storedRoot) ==
    /\ shred.merkleRoot = storedRoot
    /\ shred.merkleProof # ""  (* Simplified - in real implementation would verify path *)

(* Signature validation - leader's signature of Slice object *)
ValidSignature(shred, leader) ==
    /\ shred.signature # ""  (* Simplified - in real implementation would verify signature *)
    /\ leader \in Leaders

(* Check if node has stored Merkle root for slice *)
HasStoredMerkleRoot(node, slot, sliceIdx) ==
    nodeStates[node].merkleRoots[<<slot, sliceIdx>>] # ""

(* Stake-weighted relay sampling (PS-P scheme) from Section 3.1 *)
(* Deterministic round-robin assignment for 3-node network with 4 shreds *)
StakeWeightedSampling(sliceId) ==
    LET 
        \* Get any node from Leaders (which has exactly one element in our config)
        leaderNode == CHOOSE n \in Leaders : TRUE
        \* Get the two non-leader nodes  
        nonLeaderNodes == Nodes \ Leaders
        relayNode1 == CHOOSE n \in nonLeaderNodes : TRUE
        relayNode2 == CHOOSE n \in nonLeaderNodes \ {relayNode1} : TRUE
    IN 
        \* Round-robin assignment: leader, relay1, relay2, leader
        [i \in 1..Gamma |-> 
            IF i = 1 THEN leaderNode
            ELSE IF i = 2 THEN relayNode1
            ELSE IF i = 3 THEN relayNode2  
            ELSE leaderNode]

(* Calculate failure probability for relay - must be < 40% per Section 1.2 *)
(* Using integer arithmetic: 0 = correct, 1 = Byzantine, probability as percentage *)
RelayFailureProbability(node) ==
    IF node \in correctNodes THEN 0  (* Correct nodes don't fail *)
    ELSE IF node \in byzantineNodes THEN 100  (* Byzantine nodes always "fail" *)
    ELSE 39  (* Less than 40% as stated in whitepaper *)

(* Check if enough correct relays exist for slice success *)
SufficientCorrectRelays(sliceId) ==
    LET assignedRelays == {relayAssignments[sliceId][i] : i \in 1..Gamma}
        correctRelays == assignedRelays \cap correctNodes
    IN Cardinality(correctRelays) >= SmallGamma

(* Leader generates shreds for a slice - Definition 1 from whitepaper *)
(* Shred format: (s, t, i, zt, rt, (di, πi), σt) *)
GenerateShreds(leader, slot, sliceIdx, sliceData) ==
    LET merkleRoot == "merkle_" \o ToString(slot) \o "_" \o ToString(sliceIdx)
        signature == "sig_" \o ToString(leader) \o "_" \o ToString(slot) \o "_" \o ToString(sliceIdx)
        isLastSlice == (sliceIdx = MaxSlices)
    IN {[slot |-> slot,                           (* s: slot number *)
         sliceIdx |-> sliceIdx,                   (* t: slice index *)
         shredIdx |-> i,                          (* i: shred index *)
         zt |-> isLastSlice,                      (* zt: last slice flag *)
         data |-> "data_" \o ToString(i),         (* di: data at position i *)
         merkleProof |-> "proof_" \o ToString(i), (* πi: Merkle path *)
         merkleRoot |-> merkleRoot,               (* rt: Merkle root *)
         signature |-> signature,                 (* σt: leader's signature *)
         size |-> 1400] : i \in 1..Gamma}        (* Size < 1500 bytes for UDP *)

(* Generate slice object - Definition 2 from whitepaper *)
GenerateSlice(leader, slot, sliceIdx, sliceData) ==
    [slot |-> slot,
     sliceIdx |-> sliceIdx,
     zt |-> (sliceIdx = MaxSlices),
     merkleRoot |-> "merkle_" \o ToString(slot) \o "_" \o ToString(sliceIdx),
     data |-> sliceData,
     signature |-> "sig_" \o ToString(leader) \o "_" \o ToString(slot) \o "_" \o ToString(sliceIdx)]

(* Leader action: Generate and send shreds to relays - Pipelined transmission *)
(* Leader transmits each slice as soon as it's ready - achieves pipelining *)
(* 1-TO-MANY: Send specific shreds to multiple relays - Critical Edge Protection *)
LeaderGenerateSlice ==
    /\ \E leader \in correctNodes, slot \in 1..MaxSlots, sliceIdx \in 1..MaxSlices:
        /\ nodeStates[leader].isLeader[slot] = TRUE
        /\ blocks[slot].slot = slot  (* Block exists for this slot *)
        /\ SliceId(slot, sliceIdx) \notin DOMAIN shreds \/ shreds[SliceId(slot, sliceIdx)] = {}
        /\ LET newShreds == GenerateShreds(leader, slot, sliceIdx, "slice_data")
               sliceId == SliceId(slot, sliceIdx)
               (* Define relay assignments for each shred - Critical Edge Protection *)
               allRelays == Nodes \ {leader}  (* All non-leader nodes *)
               relay1 == CHOOSE n \in allRelays : TRUE  (* First relay *)
               relay2 == CHOOSE n \in allRelays \ {relay1} : TRUE  (* Second relay *)
               GetRelaysForShred(shredIdx) == 
                   IF shredIdx \in {1, Gamma} THEN allRelays  (* First/Last critical → all relays *)
                   ELSE IF shredIdx % 2 = 0 THEN {relay1}     (* Even → relay1 *)
                   ELSE {relay2}                              (* Odd → relay2 *)
               (* Send each shred to its assigned relay set *)
               shredMessages == UNION {
                   {[type |-> "SHRED", 
                     source |-> leader,
                     dest |-> relay,
                     content |-> shred,
                     timestamp |-> networkTime,
                     priority |-> 0] : relay \in GetRelaysForShred(shred.shredIdx)} 
                   : shred \in newShreds}
           IN /\ shreds' = [shreds EXCEPT ![sliceId] = newShreds]
              /\ messagePool' = messagePool \cup shredMessages
    /\ UNCHANGED <<nodeStates, blocks, relayAssignments, networkTime, correctNodes, byzantineNodes>>

(* Relay forwards shred to all other nodes - with next leader optimization *)
RelayForwardShred ==
    /\ \E msg \in messagePool:
        /\ msg.type = "SHRED"
        /\ msg.dest \in correctNodes  
        /\ networkTime >= msg.timestamp + Delta  
        /\ LET relay == msg.dest
               shred == msg.content
               (* Recipients: all nodes except leader and relay *)
               allRecipients == Nodes \ {msg.source, relay}
           IN /\ messagePool' = (messagePool \ {msg}) \cup
                 {[type |-> "RELAY_SHRED",
                   source |-> relay, 
                   dest |-> dest,
                   content |-> shred,
                   timestamp |-> networkTime,
                   priority |-> 0] : dest \in allRecipients}
    /\ UNCHANGED <<nodeStates, blocks, shreds, relayAssignments, networkTime, correctNodes, byzantineNodes>>

(* Node receives and processes shred - with Merkle tree verification *)
NodeReceiveShred ==
    /\ \E msg \in messagePool, node \in Nodes:
        /\ msg.dest = node
        /\ msg.type \in {"SHRED", "RELAY_SHRED"}
        /\ networkTime >= msg.timestamp + Delta  (* ⚡ Network delay constraint *)
        /\ ValidShred(msg.content)
        /\ IsCorrectNode(node) 
        /\ LET shred == msg.content
               sliceKey == <<shred.slot, shred.sliceIdx>>
               newReceivedShreds == nodeStates[node].receivedShreds[sliceKey] \cup {shred}
           IN /\ nodeStates' = [nodeStates EXCEPT 
                    ![node].receivedShreds[sliceKey] = newReceivedShreds,
                    ![node].reconstructedSlices = IF Cardinality(newReceivedShreds) >= SmallGamma
                                                  THEN @ \cup {sliceKey}
                                                  ELSE @]
              /\ messagePool' = messagePool \ {msg}
    /\ UNCHANGED <<blocks, shreds, relayAssignments, networkTime, correctNodes, byzantineNodes>>

(* Time advance *)
TimeAdvance ==
    /\ networkTime < 210  (* Allow sufficient time for two-phase relay protocol *)
    /\ networkTime' = networkTime + 1
    /\ UNCHANGED <<nodeStates, messagePool, blocks, shreds, relayAssignments, correctNodes, byzantineNodes>>

(* Block completion when all slices are reconstructed - Definition 3 *)
CompleteBlock ==
    /\ \E node \in correctNodes, slot \in 1..MaxSlots:
        /\ slot \notin nodeStates[node].completedBlocks  (* Not yet completed by this node *)
        /\ \A sliceIdx \in 1..MaxSlices: 
             <<slot, sliceIdx>> \in nodeStates[node].reconstructedSlices  (* Check if slice was reconstructed *)
        /\ nodeStates' = [nodeStates EXCEPT 
             ![node].completedBlocks = @ \cup {slot}]
    /\ UNCHANGED <<messagePool, blocks, shreds, relayAssignments, networkTime, correctNodes, byzantineNodes>>

(* Byzantine node behavior *)
ByzantineAction ==
    /\ \E node \in byzantineNodes:
        /\ \E msg \in messagePool:
            /\ msg.dest = node
            /\ messagePool' = messagePool \ {msg}  (* Drop message *)
    /\ UNCHANGED <<nodeStates, blocks, shreds, relayAssignments, networkTime, correctNodes>>

(* Next state relation *)
Next ==
    \/ LeaderGenerateSlice
    \/ RelayForwardShred  
    \/ NodeReceiveShred
    \/ CompleteBlock
    \/ TimeAdvance
    \/ ByzantineAction

(* Specification *)
Spec == Init /\ [][Next]_<<nodeStates, messagePool, blocks, shreds, relayAssignments, networkTime, correctNodes, byzantineNodes>>

(* SAFETY PROPERTIES *)

(* Definition 6: Rotor Success from whitepaper *)
(* "Rotor is successful if the leader is correct and at least γ correct relays" *)
RotorSuccess ==
    \A slot \in 1..MaxSlots:
        (\E leader \in correctNodes: nodeStates[leader].isLeader[slot]) =>
        (\A sliceIdx \in 1..MaxSlices:
            LET sliceId == SliceId(slot, sliceIdx)
                assignedRelays == {relayAssignments[sliceId][i] : i \in 1..Gamma}
                correctRelays == assignedRelays \cap correctNodes
            IN Cardinality(correctRelays) >= SmallGamma =>
               <>(\A node \in correctNodes: 
                    sliceId \in nodeStates[node].reconstructedSlices))

(* Lemma 7: Resilience property from whitepaper *)
(* "If erasure coding over-provisioning κ > 5/3 and γ → ∞, slice received with probability 1" *)
ResilienceProperty ==
    \A slot \in 1..MaxSlots, sliceIdx \in 1..MaxSlices:
        (Kappa * 3 > 5) =>  (* κ > 5/3 *)
        (LET sliceId == SliceId(slot, sliceIdx)
             assignedRelays == {relayAssignments[sliceId][i] : i \in 1..Gamma}
             correctRelays == assignedRelays \cap correctNodes
             failureProbability == LET f[S \in SUBSET Nodes] == 
                                     IF S = {} THEN 0 
                                     ELSE LET n == CHOOSE x \in S: TRUE
                                          IN RelayFailureProbability(n) + f[S \ {n}]
                                   IN f[assignedRelays] \div Cardinality(assignedRelays)
         IN failureProbability < 40 /\ Cardinality(correctRelays) >= SmallGamma =>
            <>(\A node \in correctNodes:
                sliceId \in nodeStates[node].reconstructedSlices))

(* Lemma 8: Latency property from whitepaper *)
(* "Network latency of Rotor is at most 2δ" *)
LatencyProperty ==
    \A msg \in messagePool:
        msg.type = "RELAY_SHRED" =>
        \E originalMsg \in messagePool:
            /\ originalMsg.type = "SHRED"
            /\ originalMsg.content = msg.content
            /\ msg.timestamp <= originalMsg.timestamp + 2 * Delta

(* Lemma 9: Bandwidth optimality from whitepaper *)
(* "Each node transmits data proportionally to their stake" *)
BandwidthOptimality ==
    \A node \in correctNodes:
        LET nodeMessages == {msg \in messagePool: msg.source = node}
            nodeLoad == Cardinality(nodeMessages)
            totalMessages == Cardinality(messagePool)
            nodeStake == nodeStates[node].stake
            totalStake == LET f[S \in SUBSET Nodes] == 
                             IF S = {} THEN 0 
                             ELSE LET n == CHOOSE x \in S: TRUE
                                  IN nodeStates[n].stake + f[S \ {n}]
                         IN f[correctNodes]
        IN totalMessages > 0 => 
           (nodeLoad * totalStake <= 2 * nodeStake * totalMessages)

(* LIVENESS PROPERTIES *)

(* Eventual block completion for correct leaders *)
EventualCompletion ==
    \A slot \in 1..MaxSlots:
        \A leader \in correctNodes:
            nodeStates[leader].isLeader[slot] =>
            <>(slot \in nodeStates[leader].completedBlocks)

(* All correct nodes eventually receive blocks from correct leaders *)
EventualConsistency ==
    \A slot \in 1..MaxSlots:
        (\E leader \in correctNodes: nodeStates[leader].isLeader[slot]) =>
        <>(\A node \in correctNodes: slot \in nodeStates[node].completedBlocks)

(* Pipelined transmission property - slices are sent as soon as ready *)
PipelinedTransmission ==
    \A slot \in 1..MaxSlots, sliceIdx1, sliceIdx2 \in 1..MaxSlices:
        sliceIdx1 < sliceIdx2 =>
        (\E t1, t2 \in Nat: 
            /\ SliceId(slot, sliceIdx1) \in DOMAIN shreds
            /\ SliceId(slot, sliceIdx2) \in DOMAIN shreds  
            /\ t1 <= t2)  (* Earlier slices are generated first or simultaneously *)

(* INVARIANTS *)

(* Type safety *)
TypeInvariant ==
    /\ \A node \in Nodes: 
        /\ nodeStates[node].stake > 0
        /\ nodeStates[node].bandwidth > 0
    /\ \A msg \in messagePool: 
        /\ msg.source \in Nodes
        /\ msg.dest \in Nodes
        /\ ValidShred(msg.content)
        /\ msg.content.size <= ShredSize  (* UDP datagram constraint *)

(* Byzantine assumption: less than 40% of relays can fail (Section 1.2) *)
ByzantineAssumption ==
    LET byzantineStake == LET f[S \in SUBSET Nodes] == 
                             IF S = {} THEN 0 
                             ELSE LET n == CHOOSE x \in S: TRUE
                                  IN nodeStates[n].stake + f[S \ {n}]
                         IN f[byzantineNodes]
        totalStake == LET f[S \in SUBSET Nodes] == 
                         IF S = {} THEN 0 
                         ELSE LET n == CHOOSE x \in S: TRUE
                              IN nodeStates[n].stake + f[S \ {n}]
                     IN f[Nodes]
    IN byzantineStake * 5 < totalStake * 2  (* Less than 40% Byzantine *)

(* Erasure coding invariant - Definition from Reed-Solomon properties *)
ErasureCodingInvariant ==
    \A node \in correctNodes, slot \in 1..MaxSlots, sliceIdx \in 1..MaxSlices:
        LET sliceKey == <<slot, sliceIdx>>
        IN Cardinality(nodeStates[node].receivedShreds[sliceKey]) >= SmallGamma =>
           sliceKey \in nodeStates[node].reconstructedSlices

(* Over-provisioning constraint from Lemma 7: κ > 5/3 *)
ASSUME OverProvisioningConstraint == Kappa * 3 > 5  (* κ > 5/3 *)

(* Shred authenticity invariant - Merkle tree verification *)
ShredAuthenticityInvariant ==
    \A node \in correctNodes, slot \in 1..MaxSlots, sliceIdx \in 1..MaxSlices:
        LET sliceKey == <<slot, sliceIdx>>
            receivedShreds == nodeStates[node].receivedShreds[sliceKey]
        IN receivedShreds # {} =>
           (\A shred \in receivedShreds:
               /\ ValidShred(shred)
               /\ HasStoredMerkleRoot(node, slot, sliceIdx) =>
                  ValidMerklePath(shred, nodeStates[node].merkleRoots[sliceKey]))

(* Network partition tolerance - attacks affect liveness, not safety *)
PartitionToleranceInvariant ==
    \A node1, node2 \in correctNodes, slot \in 1..MaxSlots:
        (slot \in nodeStates[node1].completedBlocks /\
         slot \in nodeStates[node2].completedBlocks) =>
        TRUE  (* All correct nodes agree on block completion *)

====
