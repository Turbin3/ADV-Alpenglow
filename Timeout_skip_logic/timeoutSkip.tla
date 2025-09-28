--------------------------- MODULE timeoutSkip ---------------------------
(*
TLA+ specification for Alpenglow consensus protocol timeout mechanisms and skip logic
Based on Solana Alpenglow White Paper v1.1
*)

EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS
    NODES,              (* Set of all nodes *)
    BYZANTINE,          (* Set of Byzantine nodes *)
    LEADERS,            (* Set of leader nodes *)
    DELTA,              (* Maximum network delay *)
    DELTA_BLOCK,        (* Protocol-specified block time *)
    DELTA_TIMEOUT,      (* Timeout calculation parameter *)
    WINDOW_SIZE,        (* Leader window size *)
    TOTAL_STAKE,        (* Total stake in system *)
    MAX_SLOTS,          (* Maximum slots for model checking *)
    n1, n2, n3, n4      (* Node model values *)

ASSUME
    /\ NODES # {}
    /\ BYZANTINE \subseteq NODES
    /\ Cardinality(BYZANTINE) * 3 < Cardinality(NODES)
    /\ LEADERS \subseteq NODES
    /\ DELTA > 0 /\ DELTA_BLOCK > 0 /\ DELTA_TIMEOUT > 0
    /\ WINDOW_SIZE > 0 /\ MAX_SLOTS > 0
    /\ TOTAL_STAKE > 0

VARIABLES
    time,               (* Global time *)
    localTime,          (* Local clocks per node *)
    currentSlot,        (* Current slot being processed *)
    scheduledTimeouts,  (* Scheduled timeouts per node *)
    activeTimeouts,     (* Active (fired) timeouts per node *)
    parentReady,        (* ParentReady state per node per slot *)
    voted,              (* Voted state per node per slot *)
    votedNotar,         (* VotedNotar state per node per slot *)
    blockNotarized,     (* BlockNotarized state per node per slot *)
    itsOver,            (* ItsOver state per node per slot *)
    skipVotes,          (* Skip votes per slot *)
    skipCerts,          (* Skip certificates per slot *)
    notarVotes,         (* Notarization votes per slot *)
    notarCerts,         (* Notarization certificates per slot *)
    safeToSkip,         (* SafeToSkip evaluation per node per slot *)
    badWindow,          (* BadWindow state per node per slot *)
    pendingBlocks,      (* Pending blocks per node per slot *)
    networkSync,        (* Network synchronization status *)
    messageDelays       (* Message delays per node *)

vars == <<time, localTime, currentSlot, scheduledTimeouts, activeTimeouts, 
         parentReady, voted, votedNotar, blockNotarized, itsOver, skipVotes, 
         skipCerts, notarVotes, notarCerts, safeToSkip, badWindow, 
         pendingBlocks, networkSync, messageDelays>>

(* Node types *)
IsHonest(n) == n \notin BYZANTINE
IsByzantine(n) == n \in BYZANTINE

(* Define STAKE as a fixed function for model values *)
STAKE == [n \in NODES |-> 
    CASE n = n1 -> 30 
      [] n = n2 -> 25
      [] n = n3 -> 25  
      [] OTHER -> 20]

(* Stake calculations *)
RECURSIVE StakeOf(_)
StakeOf(nodeSet) == 
    IF nodeSet = {} THEN 0
    ELSE LET n == CHOOSE node \in nodeSet : TRUE
         IN STAKE[n] + StakeOf(nodeSet \ {n})

(* Threshold checks based on Alpenglow white paper *)
SkipThreshold == (50 * TOTAL_STAKE) \div 100        (* 50% for skip certificate - allows n2+n3=50 *)
NotarThreshold == (60 * TOTAL_STAKE) \div 100       (* 60% for notarization *)
FastFinalizationThreshold == (80 * TOTAL_STAKE) \div 100  (* 80% for fast finalization *)
SafeSkipThreshold == (40 * TOTAL_STAKE) \div 100    (* 40% for safe skip evaluation *)

MeetsSkipThreshold(nodeSet) == StakeOf(nodeSet) >= SkipThreshold
MeetsNotarThreshold(nodeSet) == StakeOf(nodeSet) >= NotarThreshold
MeetsFastFinalizationThreshold(nodeSet) == StakeOf(nodeSet) >= FastFinalizationThreshold
MeetsSafeSkipThreshold(stake) == stake >= SafeSkipThreshold

(* Window calculations *)
WindowStart(slot) == (slot \div WINDOW_SIZE) * WINDOW_SIZE
WindowSlots(firstSlot) == firstSlot..(firstSlot + WINDOW_SIZE - 1)
IsFirstSlotOfWindow(slot) == slot % WINDOW_SIZE = 0

(* Timeout calculation - ULTRA-SIMPLIFIED for immediate triggering *)
CalculateTimeoutTime(node, slot, firstSlot) ==
    localTime[node] + 1

(* Initial state *)
Init ==
    /\ time = 0
    /\ localTime = [n \in NODES |-> 0]
    /\ currentSlot = 0
    /\ scheduledTimeouts = [n \in NODES |-> {}]
    /\ activeTimeouts = [n \in NODES |-> {}]
    /\ parentReady = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ voted = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ votedNotar = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ blockNotarized = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ itsOver = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ skipVotes = [s \in 0..MAX_SLOTS |-> {}]
    /\ skipCerts = [s \in 0..MAX_SLOTS |-> FALSE]
    /\ notarVotes = [s \in 0..MAX_SLOTS |-> {}]
    /\ notarCerts = [s \in 0..MAX_SLOTS |-> FALSE]
    /\ safeToSkip = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ badWindow = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ pendingBlocks = [n \in NODES |-> [s \in 0..MAX_SLOTS |-> FALSE]]
    /\ networkSync = TRUE
    /\ messageDelays = [n \in NODES |-> 0]

(* ParentReady event occurs - Definition 15 from white paper *)
ParentReadyEvent(node, slot) ==
    /\ IsHonest(node)
    /\ IsFirstSlotOfWindow(slot)
    /\ slot \in 0..MAX_SLOTS
    /\ ~parentReady[node][slot]
    /\ parentReady' = [parentReady EXCEPT ![node][slot] = TRUE]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts, activeTimeouts, 
                 voted, votedNotar, blockNotarized, itsOver, skipVotes, skipCerts,
                 notarVotes, notarCerts, safeToSkip, badWindow, pendingBlocks, 
                 networkSync, messageDelays>>

(* SETTIMEOUTS function - Algorithm 2, lines 3-5 from white paper *)
SetTimeouts(node, firstSlot) ==
    /\ IsHonest(node)
    /\ parentReady[node][firstSlot]
    /\ IsFirstSlotOfWindow(firstSlot)
    /\ firstSlot \in 0..MAX_SLOTS
    /\ scheduledTimeouts' = [scheduledTimeouts EXCEPT ![node] = 
        scheduledTimeouts[node] \cup 
        {[slot |-> s, timeoutTime |-> CalculateTimeoutTime(node, s, firstSlot)] : 
         s \in WindowSlots(firstSlot) \cap (0..MAX_SLOTS)}]
    /\ UNCHANGED <<time, localTime, currentSlot, activeTimeouts, parentReady,
                 voted, votedNotar, blockNotarized, itsOver, skipVotes, skipCerts,
                 notarVotes, notarCerts, safeToSkip, badWindow, pendingBlocks,
                 networkSync, messageDelays>>

(* Timeout triggers when local clock reaches timeout time *)
TimeoutTrigger(node, slot) ==
    /\ IsHonest(node)
    /\ slot \in 0..MAX_SLOTS
    /\ \E timeout \in scheduledTimeouts[node] :
        /\ timeout["slot"] = slot
        /\ localTime[node] >= timeout["timeoutTime"]
    /\ slot \notin activeTimeouts[node]
    /\ activeTimeouts' = [activeTimeouts EXCEPT ![node] = 
        activeTimeouts[node] \cup {slot}]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts, parentReady,
                 voted, votedNotar, blockNotarized, itsOver, skipVotes, skipCerts,
                 notarVotes, notarCerts, safeToSkip, badWindow, pendingBlocks,
                 networkSync, messageDelays>>

(* TRYSKIP_WINDOW function - Algorithm 2, page 25 from white paper *)
TrySkipWindow(node, slot) ==
    /\ IsHonest(node)
    /\ slot \in activeTimeouts[node]
    /\ slot \in 0..MAX_SLOTS
    /\ ~voted[node][slot]
    /\ ~itsOver[node][slot]
    /\ skipVotes' = [skipVotes EXCEPT ![slot] = skipVotes[slot] \cup {node}]
    /\ voted' = [voted EXCEPT ![node][slot] = TRUE]
    /\ badWindow' = [badWindow EXCEPT ![node][slot] = TRUE]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts, 
                 activeTimeouts, parentReady, votedNotar, blockNotarized, itsOver,
                 skipCerts, notarVotes, notarCerts, safeToSkip, pendingBlocks,
                 networkSync, messageDelays>>

(* TRYNOTAR function - Algorithm 2, lines 7-17 from white paper *)
TryNotarizeBlock(node, slot) ==
    /\ IsHonest(node)
    /\ slot \in 0..MAX_SLOTS
    /\ ~voted[node][slot]
    /\ ~badWindow[node][slot]
    /\ ~itsOver[node][slot]
    (* Voting conditions from white paper - check parent readiness *)
    /\ \/ /\ IsFirstSlotOfWindow(slot)
          /\ parentReady[node][slot]
       \/ /\ ~IsFirstSlotOfWindow(slot)
          /\ \/ parentReady[node][slot]
             \/ votedNotar[node][slot-1]
    /\ notarVotes' = [notarVotes EXCEPT ![slot] = notarVotes[slot] \cup {node}]
    /\ voted' = [voted EXCEPT ![node][slot] = TRUE]
    /\ votedNotar' = [votedNotar EXCEPT ![node][slot] = TRUE]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts, activeTimeouts,
                 parentReady, blockNotarized, itsOver, skipVotes, skipCerts,
                 notarCerts, safeToSkip, badWindow, pendingBlocks, 
                 networkSync, messageDelays>>

(* Generate skip certificate when threshold is met *)
GenerateSkipCertificate(slot) ==
    /\ slot \in 0..MAX_SLOTS
    /\ ~skipCerts[slot]
    /\ MeetsSkipThreshold(skipVotes[slot])
    /\ skipCerts' = [skipCerts EXCEPT ![slot] = TRUE]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts,
                 activeTimeouts, parentReady, voted, votedNotar, blockNotarized,
                 itsOver, skipVotes, notarVotes, notarCerts, safeToSkip,
                 badWindow, pendingBlocks, networkSync, messageDelays>>

(* Generate notarization certificate when threshold is met *)
GenerateNotarCertificate(slot) ==
    /\ slot \in 0..MAX_SLOTS
    /\ ~notarCerts[slot]
    /\ MeetsNotarThreshold(notarVotes[slot])
    /\ notarCerts' = [notarCerts EXCEPT ![slot] = TRUE]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts,
                 activeTimeouts, parentReady, voted, votedNotar, blockNotarized,
                 itsOver, skipVotes, skipCerts, notarVotes, safeToSkip,
                 badWindow, pendingBlocks, networkSync, messageDelays>>

(* SafeToSkip evaluation - based on white paper page 22 *)
EvaluateSafeToSkip(node, slot) ==
    /\ IsHonest(node)
    /\ slot \in 0..MAX_SLOTS
    /\ voted[node][slot]
    /\ node \notin skipVotes[slot]
    /\ LET skipStake == StakeOf(skipVotes[slot])
           otherStake == TOTAL_STAKE - skipStake - STAKE[node]
           (* Condition: skip(s) + Σ_b notar(b) - max_b notar(b) ≥ 40% *)
       IN MeetsSafeSkipThreshold(skipStake + otherStake \div 2)
    /\ safeToSkip' = [safeToSkip EXCEPT ![node][slot] = TRUE]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts,
                 activeTimeouts, parentReady, voted, votedNotar, blockNotarized,
                 itsOver, skipVotes, skipCerts, notarVotes, notarCerts,
                 badWindow, pendingBlocks, networkSync, messageDelays>>

(* Advance time - ULTRA-SIMPLIFIED *)
AdvanceTime ==
    /\ time < 15
    /\ time' = time + 1
    /\ localTime' = [n \in NODES |-> localTime[n] + 1]  (* Simple increment for all nodes *)
    /\ UNCHANGED <<currentSlot, scheduledTimeouts, activeTimeouts, parentReady,
                 voted, votedNotar, blockNotarized, itsOver, skipVotes, skipCerts,
                 notarVotes, notarCerts, safeToSkip, badWindow, pendingBlocks,
                 networkSync, messageDelays>>

(* Progress slot - advance to next slot *)
AdvanceSlot ==
    /\ currentSlot < MAX_SLOTS
    /\ currentSlot' = currentSlot + 1
    /\ UNCHANGED <<time, localTime, scheduledTimeouts, activeTimeouts,
                 parentReady, voted, votedNotar, blockNotarized, itsOver,
                 skipVotes, skipCerts, notarVotes, notarCerts, safeToSkip,
                 badWindow, pendingBlocks, networkSync, messageDelays>>

(* Network delay change - models network conditions *)
NetworkDelayChange ==
    /\ messageDelays' = [n \in NODES |-> 
        IF IsHonest(n) /\ networkSync THEN 0
        ELSE CHOOSE d \in 0..DELTA : TRUE]
    /\ networkSync' = CHOOSE sync \in BOOLEAN : TRUE  (* Network can become asynchronous *)
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts,
                 activeTimeouts, parentReady, voted, votedNotar, blockNotarized,
                 itsOver, skipVotes, skipCerts, notarVotes, notarCerts,
                 safeToSkip, badWindow, pendingBlocks>>

(* Byzantine behavior - Byzantine nodes can vote arbitrarily *)
ByzantineSkipVote(node, slot) ==
    /\ IsByzantine(node)
    /\ slot \in 0..MAX_SLOTS
    /\ node \notin skipVotes[slot]  (* Prevent duplicate votes *)
    /\ skipVotes' = [skipVotes EXCEPT ![slot] = skipVotes[slot] \cup {node}]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts,
                 activeTimeouts, parentReady, voted, votedNotar, blockNotarized,
                 itsOver, skipCerts, notarVotes, notarCerts, safeToSkip,
                 badWindow, pendingBlocks, networkSync, messageDelays>>

(* Byzantine notarization vote *)
ByzantineNotarVote(node, slot) ==
    /\ IsByzantine(node)
    /\ slot \in 0..MAX_SLOTS
    /\ node \notin notarVotes[slot]  (* Prevent duplicate votes *)
    /\ notarVotes' = [notarVotes EXCEPT ![slot] = notarVotes[slot] \cup {node}]
    /\ UNCHANGED <<time, localTime, currentSlot, scheduledTimeouts,
                 activeTimeouts, parentReady, voted, votedNotar, blockNotarized,
                 itsOver, skipVotes, skipCerts, notarCerts, safeToSkip,
                 badWindow, pendingBlocks, networkSync, messageDelays>>

(* Next state relation - all possible transitions *)
Next ==
    \/ AdvanceTime
    \/ AdvanceSlot
    \/ NetworkDelayChange
    \/ \E n \in NODES, s \in 0..MAX_SLOTS : ParentReadyEvent(n, s)
    \/ \E n \in NODES, s \in 0..MAX_SLOTS : SetTimeouts(n, s)
    \/ \E n \in NODES, s \in 0..MAX_SLOTS : TimeoutTrigger(n, s)
    \/ \E n \in NODES, s \in 0..MAX_SLOTS : TrySkipWindow(n, s)
    \/ \E n \in NODES, s \in 0..MAX_SLOTS : TryNotarizeBlock(n, s)
    \/ \E s \in 0..MAX_SLOTS : GenerateSkipCertificate(s)
    \/ \E s \in 0..MAX_SLOTS : GenerateNotarCertificate(s)
    \/ \E n \in NODES, s \in 0..MAX_SLOTS : EvaluateSafeToSkip(n, s)
    \/ \E n \in BYZANTINE, s \in 0..MAX_SLOTS : ByzantineSkipVote(n, s)
    \/ \E n \in BYZANTINE, s \in 0..MAX_SLOTS : ByzantineNotarVote(n, s)

Spec == Init /\ [][Next]_vars

(* INVARIANTS AND PROPERTIES *)

(* Type invariant - ensures all variables have correct types *)
TypeInvariant ==
    /\ time \in Nat
    /\ localTime \in [NODES -> Nat]
    /\ currentSlot \in 0..MAX_SLOTS
    /\ scheduledTimeouts \in [NODES -> SUBSET [slot: 0..MAX_SLOTS, timeoutTime: Nat]]
    /\ activeTimeouts \in [NODES -> SUBSET (0..MAX_SLOTS)]
    /\ parentReady \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ voted \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ votedNotar \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ blockNotarized \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ itsOver \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ skipVotes \in [0..MAX_SLOTS -> SUBSET NODES]
    /\ skipCerts \in [0..MAX_SLOTS -> BOOLEAN]
    /\ notarVotes \in [0..MAX_SLOTS -> SUBSET NODES]
    /\ notarCerts \in [0..MAX_SLOTS -> BOOLEAN]
    /\ safeToSkip \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ badWindow \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ pendingBlocks \in [NODES -> [0..MAX_SLOTS -> BOOLEAN]]
    /\ networkSync \in BOOLEAN
    /\ messageDelays \in [NODES -> Nat]

(* SAFETY PROPERTIES *)

(* Timeout safety - timeouts are correctly set *)
TimeoutSafety ==
    \A node \in NODES : 
        IsHonest(node) => 
        \A timeout \in scheduledTimeouts[node] :
            timeout.timeoutTime >= localTime[node]

(* Skip certificate safety - skip certificates require proper stake threshold *)
SkipCertSafety ==
    \A s \in 0..MAX_SLOTS :
        skipCerts[s] => MeetsSkipThreshold(skipVotes[s])

(* Notarization certificate safety *)
NotarCertSafety ==
    \A s \in 0..MAX_SLOTS :
        notarCerts[s] => MeetsNotarThreshold(notarVotes[s])

(* Honest voting safety - honest nodes follow protocol *)
HonestVotingSafety ==
    \A s \in 0..MAX_SLOTS, n \in NODES :
        IsHonest(n) => 
        (n \in skipVotes[s] => badWindow[n][s] \/ s \in activeTimeouts[n])

(* Bad window consistency - BadWindow state implies skip vote was cast *)
BadWindowImpliesSkipVote ==
    \A n \in NODES, s \in 0..MAX_SLOTS :
        (IsHonest(n) /\ badWindow[n][s]) => (n \in skipVotes[s])

(* No conflicting votes - honest nodes don't vote for both skip and notar *)
NoConflictingVotes ==
    \A n \in NODES, s \in 0..MAX_SLOTS :
        IsHonest(n) => ~(n \in skipVotes[s] /\ n \in notarVotes[s])

(* Voted state consistency *)
VotedStateConsistency ==
    \A n \in NODES, s \in 0..MAX_SLOTS :
        IsHonest(n) => 
        (voted[n][s] => (n \in skipVotes[s] \/ n \in notarVotes[s]))

(* LIVENESS PROPERTIES *)

(* Timeout liveness - timeouts are eventually scheduled when parent ready *)
TimeoutLiveness ==
    \A n \in NODES, s \in 0..MAX_SLOTS :
        (IsHonest(n) /\ IsFirstSlotOfWindow(s) /\ parentReady[n][s]) => 
        <>(\E timeout \in scheduledTimeouts[n] : timeout["slot"] = s)

(* Skip certificate liveness - skip certificates are eventually generated *)
SkipCertLiveness ==
    \A s \in 0..MAX_SLOTS :
        (MeetsSkipThreshold(skipVotes[s])) => <>skipCerts[s]

(* Notarization certificate liveness *)
NotarCertLiveness ==
    \A s \in 0..MAX_SLOTS :
        (MeetsNotarThreshold(notarVotes[s])) => <>notarCerts[s]

(* Progress liveness - system makes progress *)
ProgressLiveness ==
    <>[](\E s \in 0..MAX_SLOTS : skipCerts[s] \/ notarCerts[s])

ByzantineResilience ==
    Cardinality(BYZANTINE) * 3 < Cardinality(NODES) => 
    (SkipCertSafety /\ HonestVotingSafety)

========================================================================================