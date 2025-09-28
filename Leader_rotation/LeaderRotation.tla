--------------------------- MODULE LeaderRotation ---------------------------
\* Formal specification of Solana Alpenglow Leader Rotation and Window Management
\* Based on "Solana Alpenglow Consensus Increased Bandwidth, Reduced Latency White Paper v1.1"

EXTENDS Integers, Sequences, FiniteSets, TLC

\* Constants from the protocol
CONSTANTS 
    Nodes,          \* Set of validator nodes
    MaxEpoch,       \* Maximum epoch to model
    MaxSlot,        \* Maximum slot per epoch  
    WindowSize,     \* Blocks per leader window (w=4)
    BlockTime,      \* Protocol block time (Δ_block)
    TimeoutBase,    \* Base timeout value (Δ_timeout)
    StandstillTime, \* Time before timeout extension (Δ_standstill)  
    TimeoutInc      \* Timeout increase factor (ε=5%)

\* Model assumptions
ASSUME WindowSize \in Nat /\ WindowSize > 0
ASSUME MaxEpoch \in Nat /\ MaxEpoch > 0  
ASSUME MaxSlot \in Nat /\ MaxSlot > 0
ASSUME BlockTime \in Nat /\ BlockTime > 0
ASSUME TimeoutBase \in Nat /\ TimeoutBase > 0
ASSUME StandstillTime \in Nat /\ StandstillTime > 0
ASSUME TimeoutInc \in Nat /\ TimeoutInc > 0
ASSUME Cardinality(Nodes) > 0

\* Variables representing the protocol state
VARIABLES
    epoch,              \* Current epoch
    currentSlot,        \* Current slot in epoch
    leaderSchedule,     \* Mapping from slots to leaders
    windowStarts,       \* Set of slots that start leader windows
    blocks,             \* Blocks produced by leaders
    parentReady,        \* ParentReady events emitted
    timeouts,           \* Timeout events for each slot
    timeoutExtension,   \* Dynamic timeout extensions
    finalized,          \* Finalized blocks
    handoffComplete,    \* Successful handoffs between windows
    slotState           \* State of each slot (WAITING, PRODUCING, COMPLETED, TIMEOUT)

vars == <<epoch, currentSlot, leaderSchedule, windowStarts, blocks, parentReady, 
          timeouts, timeoutExtension, finalized, handoffComplete, slotState>>

\* Helper functions and operators

\* Deterministic leader selection function (simplified for model)
\* In reality, this would be based on a verifiable random function
Leader(s) == CHOOSE n \in Nodes : TRUE

\* WINDOWSLOTS function - returns array of slot numbers for leader window containing slot s
WINDOWSLOTS(s) ==
    LET windowStart == s - ((s - 1) % WindowSize)
    IN {windowStart + i : i \in 0..(WindowSize-1)}

\* Check if slot s is the first slot of a leader window
IsFirstSlotOfWindow(s) == (s - 1) % WindowSize = 0

\* Get the leader window start slot for any slot s
WindowStartSlot(s) == s - ((s - 1) % WindowSize)

\* Get all slots in the same window as slot s
SlotsInWindow(s) == WINDOWSLOTS(s)

\* Type invariants
TypeInvariant ==
    /\ epoch \in Nat
    /\ currentSlot \in Nat
    /\ leaderSchedule \in [1..MaxSlot -> Nodes]
    /\ windowStarts \subseteq (1..MaxSlot)
    /\ blocks \in [1..MaxSlot -> [leader: Nodes, parent: Nat \cup {0}, produced: BOOLEAN]]
    /\ parentReady \in [1..MaxSlot -> BOOLEAN]
    /\ timeouts \in [1..MaxSlot -> Nat]
    /\ timeoutExtension \in [1..MaxSlot -> Nat] 
    /\ finalized \subseteq (1..MaxSlot)
    /\ handoffComplete \in [1..MaxSlot -> BOOLEAN]
    /\ slotState \in [1..MaxSlot -> {"WAITING", "PRODUCING", "COMPLETED", "TIMEOUT"}]

\* Initial state
Init ==
    /\ epoch = 1
    /\ currentSlot = 1
    /\ leaderSchedule = [s \in 1..MaxSlot |-> Leader(s)]
    /\ windowStarts = {s \in 1..MaxSlot : IsFirstSlotOfWindow(s)}
    /\ blocks = [s \in 1..MaxSlot |-> [leader |-> leaderSchedule[s], parent |-> 0, produced |-> FALSE]]
    /\ parentReady = [s \in 1..MaxSlot |-> FALSE]
    /\ timeouts = [s \in 1..MaxSlot |-> TimeoutBase + (s % WindowSize) * BlockTime]
    /\ timeoutExtension = [s \in 1..MaxSlot |-> 0]
    /\ finalized = {}
    /\ handoffComplete = [s \in 1..MaxSlot |-> FALSE]
    /\ slotState = [s \in 1..MaxSlot |-> "WAITING"]

\* Actions

\* Emit ParentReady event for slot s when conditions are met
EmitParentReady(s) ==
    /\ s \in windowStarts  \* Only for first slot of windows
    /\ ~parentReady[s]      \* Haven't emitted yet
    /\ \/ s = 1             \* Genesis case
       \/ \E ps \in finalized : ps < s  \* Some previous block finalized
    /\ parentReady' = [parentReady EXCEPT ![s] = TRUE]
    \* FIXED: Set ALL slots in the window to PRODUCING state
    /\ slotState' = [slot \in 1..MaxSlot |->
                        IF slot \in SlotsInWindow(s) THEN "PRODUCING"
                        ELSE slotState[slot]]
    /\ UNCHANGED <<epoch, currentSlot, leaderSchedule, windowStarts, blocks, 
                    timeouts, timeoutExtension, finalized, handoffComplete>>

\* Leader produces block for slot s in its window  
\* FIXED: Now works for any slot in a window with ParentReady
ProduceBlock(s) ==
    LET windowStart == WindowStartSlot(s)
    IN
    /\ parentReady[windowStart]  \* ParentReady emitted for window start
    /\ slotState[s] = "PRODUCING"  \* Slot is in producing state
    /\ ~blocks[s].produced
    /\ blocks' = [blocks EXCEPT ![s].produced = TRUE]
    /\ slotState' = [slotState EXCEPT ![s] = "COMPLETED"]
    /\ UNCHANGED <<epoch, currentSlot, leaderSchedule, windowStarts, parentReady,
                    timeouts, timeoutExtension, finalized, handoffComplete>>

\* Timeout occurs for slot s
TimeoutSlot(s) ==
    /\ slotState[s] = "WAITING"
    /\ ~blocks[s].produced
    /\ slotState' = [slotState EXCEPT ![s] = "TIMEOUT"]
    /\ UNCHANGED <<epoch, currentSlot, leaderSchedule, windowStarts, blocks, parentReady,
                    timeouts, timeoutExtension, finalized, handoffComplete>>

\* Extend timeouts dynamically when standstill detected  
ExtendTimeouts ==
    LET needsExtension == \A s \in (currentSlot - StandstillTime)..(currentSlot-1) : 
                            s \notin finalized
    IN
    /\ needsExtension
    /\ timeoutExtension' = [s \in 1..MaxSlot |-> 
                               timeoutExtension[s] + TimeoutInc]
    /\ UNCHANGED <<epoch, currentSlot, leaderSchedule, windowStarts, blocks, parentReady,
                    timeouts, finalized, handoffComplete, slotState>>

\* Finalize block in slot s
FinalizeBlock(s) ==
    /\ blocks[s].produced
    /\ s \notin finalized
    /\ finalized' = finalized \cup {s}
    /\ UNCHANGED <<epoch, currentSlot, leaderSchedule, windowStarts, blocks, parentReady,
                    timeouts, timeoutExtension, handoffComplete, slotState>>

\* Complete handoff between leader windows
CompleteHandoff(s) ==
    LET nextWindow == s + WindowSize
        currentWindow == SlotsInWindow(s)
        allProduced == \A slot \in currentWindow : blocks[slot].produced
    IN
    /\ s \in windowStarts
    /\ allProduced
    /\ nextWindow <= MaxSlot
    /\ ~handoffComplete[s]
    /\ handoffComplete' = [handoffComplete EXCEPT ![s] = TRUE]
    /\ UNCHANGED <<epoch, currentSlot, leaderSchedule, windowStarts, blocks, parentReady,
                    timeouts, timeoutExtension, finalized, slotState>>

\* Advance current slot
AdvanceSlot ==
    /\ currentSlot < MaxSlot
    /\ currentSlot' = currentSlot + 1
    /\ UNCHANGED <<epoch, leaderSchedule, windowStarts, blocks, parentReady,
                    timeouts, timeoutExtension, finalized, handoffComplete, slotState>>

\* Next state relation
Next ==
    \/ \E s \in 1..MaxSlot : EmitParentReady(s)
    \/ \E s \in 1..MaxSlot : ProduceBlock(s)
    \/ \E s \in 1..MaxSlot : TimeoutSlot(s)
    \/ \E s \in 1..MaxSlot : FinalizeBlock(s)
    \/ \E s \in windowStarts : CompleteHandoff(s)
    \/ ExtendTimeouts
    \/ AdvanceSlot

\* Specification with fairness constraints to ensure liveness
Spec == Init /\ [][Next]_vars 
           /\ WF_vars(AdvanceSlot)
           /\ WF_vars(\E s \in windowStarts : EmitParentReady(s))
           /\ WF_vars(\E s \in 1..MaxSlot : ProduceBlock(s))
           /\ WF_vars(\E s \in 1..MaxSlot : FinalizeBlock(s))

\* Safety Properties

\* Safety: Each slot has exactly one designated leader
LeaderUniqueness ==
    \A s \in 1..MaxSlot : 
        \E n \in Nodes : 
            /\ leaderSchedule[s] = n
            /\ \A m \in Nodes : leaderSchedule[s] = m => m = n

\* Safety: Leader windows have correct size and don't overlap
WindowIntegrity ==
    /\ \A s \in windowStarts : Cardinality(SlotsInWindow(s)) = WindowSize
    /\ \A s1, s2 \in windowStarts : 
          s1 # s2 => SlotsInWindow(s1) \cap SlotsInWindow(s2) = {}

\* Safety: ParentReady only emitted for window start slots
ParentReadyCorrectness ==
    \A s \in 1..MaxSlot : parentReady[s] => s \in windowStarts

\* Safety: Blocks only produced after ParentReady for their window
BlockProductionSafety ==
    \A s \in 1..MaxSlot : 
        blocks[s].produced => parentReady[WindowStartSlot(s)]

\* Safety: Leader produces blocks for all slots in its window
WindowCompleteness ==
    \A s \in windowStarts :
        parentReady[s] =>
            \A slot \in SlotsInWindow(s) : 
                leaderSchedule[slot] = leaderSchedule[s]

\* Safety: No block produced in timeout state
NoBlockAfterTimeout ==
    \A s \in 1..MaxSlot : 
        slotState[s] = "TIMEOUT" => ~blocks[s].produced

\* FIXED: Window Production Safety - All slots in window can be produced
WindowProductionSafety ==
    \A s \in windowStarts :
        parentReady[s] =>
            \A slot \in SlotsInWindow(s) :
                slotState[slot] = "PRODUCING" \/ slotState[slot] = "COMPLETED"

\* Liveness Properties

\* Liveness: Eventually all windows get ParentReady
EventualParentReady ==
    <>\A s \in windowStarts : parentReady[s]

\* Liveness: Eventually all blocks are produced (if no timeout)
EventualBlockProduction ==
    <>\A s \in 1..MaxSlot : 
        slotState[s] # "TIMEOUT" => blocks[s].produced

\* Liveness: Eventually handoffs complete between windows
EventualHandoff ==
    <>\A s \in windowStarts : 
        s + WindowSize <= MaxSlot => handoffComplete[s]

\* Performance Properties

\* Performance: Blocks produced without delay within windows
WindowEfficiency ==
    \A s \in 1..MaxSlot :
        LET windowStart == WindowStartSlot(s)
            windowSlots == SlotsInWindow(s)
        IN parentReady[windowStart] =>
            <>\A slot \in windowSlots : blocks[slot].produced

\* Temporal Properties

\* Once ParentReady is emitted, it stays true
ParentReadyStable ==
    []\A s \in 1..MaxSlot : parentReady[s] => []parentReady[s]

\* Once a block is produced, it stays produced  
BlockProductionStable ==
    []\A s \in 1..MaxSlot : blocks[s].produced => []blocks[s].produced

\* Once finalized, always finalized
FinalizationStable ==
    []\A s \in 1..MaxSlot : s \in finalized => [](s \in finalized)

\* Invariants to check
LeaderRotationInvariant ==
    /\ TypeInvariant
    /\ LeaderUniqueness  
    /\ WindowIntegrity
    /\ ParentReadyCorrectness
    /\ BlockProductionSafety
    /\ WindowCompleteness
    /\ NoBlockAfterTimeout
    /\ WindowProductionSafety

=============================================================================
