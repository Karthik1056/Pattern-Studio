# Pattern Studio catalogue

Inventory of the bundled Android catalogue. It contains 10 domains, 110 patterns, and 649 sub-patterns.

The audit found every ID from the Section 9 seed transcription, including all 232 explicitly written sub-pattern IDs. All parent links match. This checks the scope of the project plan.

## Subset sum and related entries

| What you want to practice | Where to find it |
| --- | --- |
| Decide whether a subset reaches a target or split into equal sums | Dynamic programming → Knapsack family → Subset sum and partition equal (`DP.KN.2`) |
| List combinations that reach a target | Search, ordering and optimization paradigms → Backtracking → Combinations and combination sum (`SRC.BT.3`) |
| Generate every subset or enumerate each subset’s sum | Backtracking → Subsets / power set (`SRC.BT.1`) |
| Enumerate subset sums when there are too many subsets to generate directly | Enumeration, search and construction beyond the basics → Meet in the middle (`SRC.BF.1`) |
| Reach a target using plus or minus signs | Dynamic programming → Knapsack family → Target sum (`DP.KN.3`) |
| Aggregate values over the submasks of each mask | Dynamic programming → Bitmask DP → SOS DP (`DP.BM.4`) |

Search for `sum of subset`, `sum of subsets backtracking`, or `generate all subset sums`. The app groups the last exercise under Subsets / power set.

## Domain counts

| Domain | Patterns | Sub-patterns |
| --- | ---: | ---: |
| Foundations and meta-skills | 6 | 34 |
| Arrays, hashing and linear techniques | 12 | 85 |
| Search, ordering and optimization paradigms | 7 | 66 |
| Dynamic programming | 19 | 97 |
| Data-structure patterns | 10 | 82 |
| Graphs | 14 | 88 |
| Math, number theory, combinatorics, geometry, bits and games | 11 | 76 |
| Strings | 11 | 46 |
| Query, offline and advanced structure techniques | 14 | 48 |
| Optional tracks (off by default) | 6 | 27 |

## FND · Foundations and meta-skills

### FND.CX · Complexity and constraint reading

- `FND.CX.1` constraint to complexity table
- `FND.CX.2` amortized analysis
- `FND.CX.3` recurrences and the master theorem
- `FND.CX.4` space and recursion depth
- `FND.CX.5` fast I/O

### FND.BF · Brute force skeletons

- `FND.BF.1` nested loops
- `FND.BF.2` subset enumeration
- `FND.BF.3` permutation enumeration
- `FND.BF.4` enumerate-the-answer
- `FND.BF.5` brute force as a checker

### FND.PRF · Proof and invariants

- `FND.PRF.1` exchange argument
- `FND.PRF.2` loop invariant
- `FND.PRF.3` induction
- `FND.PRF.4` monotonicity
- `FND.PRF.5` pigeonhole
- `FND.PRF.6` symmetry
- `FND.PRF.7` potential function

### FND.SIM · Simulation and implementation

- `FND.SIM.1` direct simulation
- `FND.SIM.2` state machines
- `FND.SIM.3` clocks, calendars and unit conversion
- `FND.SIM.4` string/number formatting
- `FND.SIM.5` game rules

### FND.TST · Testing and edge cases

- `FND.TST.1` stress testing against brute force
- `FND.TST.2` edge-case checklist (empty, single, all equal, duplicates, negatives, max size, overflow)
- `FND.TST.3` boundary words (< vs <=)

### FND.LNG · Language and runtime pitfalls

- `FND.LNG.1` integer overflow
- `FND.LNG.2` 32 vs 64 bit
- `FND.LNG.3` modulo of negatives
- `FND.LNG.4` floating point
- `FND.LNG.5` recursion limits
- `FND.LNG.6` mutable defaults
- `FND.LNG.7` string immutability cost
- `FND.LNG.8` hash ordering
- `FND.LNG.9` stable sorting


## ARR · Arrays, hashing and linear techniques

### ARR.AH · Arrays and hashing

- `ARR.AH.1` Frequency map / counting
- `ARR.AH.2` Hash set membership
- `ARR.AH.3` Complement lookup
- `ARR.AH.4` Group by canonical key
- `ARR.AH.5` Index as hash
- `ARR.AH.6` Structural hashing
- `ARR.AH.7` Bucket by frequency
- `ARR.AH.8` Hash map of lists / multimap

### ARR.TP · Two pointers

- `ARR.TP.1` Opposite ends on sorted data
- `ARR.TP.2` Same-direction read/write
- `ARR.TP.3` Partition / Dutch flag
- `ARR.TP.4` Merge two sorted sequences
- `ARR.TP.5` Subsequence matching
- `ARR.TP.6` Bounded by both sides
- `ARR.TP.7` Palindrome with one skip
- `ARR.TP.8` Pointers on two arrays
- `ARR.TP.9` K-sum reduction

### ARR.FS · Fast and slow pointers

- `ARR.FS.1` Cycle detection
- `ARR.FS.2` Cycle entry point (Floyd phase 2)
- `ARR.FS.3` Middle of list
- `ARR.FS.4` Kth from end with gap
- `ARR.FS.5` Functional-graph cycles on arrays/numbers

### ARR.SW · Sliding window

- `ARR.SW.1` Fixed size window
- `ARR.SW.2` Variable, longest valid
- `ARR.SW.3` Variable, shortest valid
- `ARR.SW.4` Counting subarrays
- `ARR.SW.5` Window with need/have counters
- `ARR.SW.6` Window with monotonic deque
- `ARR.SW.7` Window with ordered structure
- `ARR.SW.8` Circular window
- `ARR.SW.9` Multi-constraint window
- `ARR.SW.10` Frequency-tracking fixed window
- `ARR.SW.T` Trap: looks like a window, is not

### ARR.PS · Prefix sums, difference arrays, sweeps

- `ARR.PS.1` 1D prefix sums
- `ARR.PS.2` Prefix + hash map
- `ARR.PS.3` 2D prefix sums
- `ARR.PS.4` Difference array
- `ARR.PS.5` Prefix XOR
- `ARR.PS.6` Prefix/suffix aggregates
- `ARR.PS.7` Prefix parity / bitmask state
- `ARR.PS.8` Prefix + binary search
- `ARR.PS.9` Prefix min/max for pair optimization

### ARR.KD · Kadane and subarray optimization

- `ARR.KD.1` Max subarray
- `ARR.KD.2` Circular max subarray
- `ARR.KD.3` Max product (track min and max)
- `ARR.KD.4` With one deletion/skip
- `ARR.KD.5` 2D Kadane over row pairs
- `ARR.KD.6` Best buy/sell (single transaction)

### ARR.CS · Cyclic sort and in-place index tricks

- `ARR.CS.1` Swap each value into its index
- `ARR.CS.2` Sign marking
- `ARR.CS.3` Duplicate + missing pair
- `ARR.CS.4` XOR / sum identities

### ARR.SO · Sorting-based patterns

- `ARR.SO.1` Sort then scan adjacent
- `ARR.SO.2` Custom comparator
- `ARR.SO.3` Counting / bucket / radix
- `ARR.SO.4` Merge sort for counting inversions
- `ARR.SO.5` Quickselect
- `ARR.SO.6` Sort by one key then heap/ordered set
- `ARR.SO.7` Sorting algorithms themselves

### ARR.MS · Monotonic stack and queue

- `ARR.MS.1` Next greater / smaller element
- `ARR.MS.2` Largest rectangle in histogram
- `ARR.MS.3` Contribution of each element
- `ARR.MS.4` Lexicographic greedy with stack
- `ARR.MS.5` Trapping water (stack version)
- `ARR.MS.6` Sliding window extremum (deque)
- `ARR.MS.7` Collision / merging stack
- `ARR.MS.8` 132 pattern and similar

### ARR.ST · Stack applications

- `ARR.ST.1` Bracket matching
- `ARR.ST.2` Expression evaluation (RPN, infix)
- `ARR.ST.3` Nested decode / parse
- `ARR.ST.4` Undo / simulation
- `ARR.ST.5` Iterative DFS with explicit stack
- `ARR.ST.6` Min/max/frequency stack design
- `ARR.ST.7` Queue via stacks and reverse
- `ARR.ST.8` Prefix, infix, postfix conversion

### ARR.QD · Queue and deque

- `ARR.QD.1` circular queue and deque design
- `ARR.QD.2` rolling window of recent events
- `ARR.QD.3` Josephus-style elimination
- `ARR.QD.4` queue simulation

### ARR.MX · Matrix techniques

- `ARR.MX.1` Traversals (spiral, diagonal, zigzag)
- `ARR.MX.2` In-place transforms (rotate, zero rows, state encoding)
- `ARR.MX.3` Search in sorted matrix
- `ARR.MX.4` Layer / boundary peeling
- `ARR.MX.5` Matrix as graph (islands, flood fill)
- `ARR.MX.6` Matrix DP


## SRC · Search, ordering and optimization paradigms

### SRC.BS · Binary search

- `SRC.BS.1` Classic search / insert position
- `SRC.BS.2` First/last occurrence, lower/upper bound
- `SRC.BS.3` Rotated or modified arrays
- `SRC.BS.4` Peak / mountain
- `SRC.BS.5` Sorted 2D matrix
- `SRC.BS.6` Answer space: minimize the maximum
- `SRC.BS.7` Answer space: maximize the minimum
- `SRC.BS.8` Answer space: k-th smallest
- `SRC.BS.9` Real-valued search and precision
- `SRC.BS.10` Binary search over a data structure
- `SRC.BS.11` Partition-based (median of two arrays)
- `SRC.BS.12` Binary search + greedy check
- `SRC.BS.13` Parallel / offline binary search

### SRC.TS · Ternary search and unimodal optimization

- `SRC.TS.1` integer ternary on a unimodal function
- `SRC.TS.2` real-valued ternary
- `SRC.TS.3` binary search on the discrete derivative (compare f(m) and f(m+1))
- `SRC.TS.4` convex cost minimization

### SRC.GR · Greedy

- `SRC.GR.1` Interval scheduling (earliest finish)
- `SRC.GR.2` Interval stabbing / minimum points to hit all ranges
- `SRC.GR.3` Jump / reach / coverage
- `SRC.GR.4` Sort by key with exchange argument
- `SRC.GR.5` Greedy with a heap
- `SRC.GR.6` Two-pass greedy
- `SRC.GR.7` Lexicographic greedy on strings
- `SRC.GR.8` Constructive matching
- `SRC.GR.9` Huffman / merge costs
- `SRC.GR.10` Scheduling with deadlines/penalties
- `SRC.GR.11` Fractional knapsack
- `SRC.GR.12` Greedy on frequencies
- `SRC.GR.T` Trap: greedy fails, need DP

### SRC.IV · Intervals

- `SRC.IV.1` Merge overlapping
- `SRC.IV.2` Insert into sorted intervals
- `SRC.IV.3` Intersection of two interval lists
- `SRC.IV.4` Maximum overlap / minimum rooms (heap or sweep)
- `SRC.IV.5` Sweep line with events
- `SRC.IV.6` Remove minimum intervals / minimum arrows
- `SRC.IV.7` Cover a range with the fewest intervals
- `SRC.IV.8` Offline "smallest interval containing q"
- `SRC.IV.9` Interval + DP (weighted scheduling)
- `SRC.IV.10` Union length / area

### SRC.DC · Divide and conquer

- `SRC.DC.1` merge sort counting
- `SRC.DC.2` partition / quickselect
- `SRC.DC.3` recursion on structure
- `SRC.DC.4` split-and-combine arrays
- `SRC.DC.5` D&C on the answer with a check
- `SRC.DC.6` closest pair, skyline merge
- `SRC.DC.7` FFT / Karatsuba / Strassen
- `SRC.DC.8` D&C optimization for DP and CDQ offline

### SRC.BT · Backtracking

- `SRC.BT.1` Subsets / power set
- `SRC.BT.2` Permutations
- `SRC.BT.3` Combinations and combination sum
- `SRC.BT.4` Constraint satisfaction
- `SRC.BT.5` String partition / segmentation
- `SRC.BT.6` Grid path search
- `SRC.BT.7` Generate valid structures
- `SRC.BT.8` Partition into k groups
- `SRC.BT.9` Pruning toolbox
- `SRC.BT.10` Backtracking with memo (bridge to DP)

### SRC.BF · Enumeration, search and construction beyond the basics

- `SRC.BF.1` Meet in the middle
- `SRC.BF.2` Bitmask enumeration for n <= 20
- `SRC.BF.3` Enumerate one variable, solve the rest
- `SRC.BF.4` Randomization (random pivot, random base hash, random sampling)
- `SRC.BF.5` Heuristic search (hill climbing, simulated annealing)
- `SRC.BF.6` Informed search (A, IDA)
- `SRC.BF.7` Constructive algorithms
- `SRC.BF.8` Brainteasers and ad-hoc


## DP · Dynamic programming

### DP.LN · Linear / 1D

- `DP.LN.1` Fibonacci-style
- `DP.LN.2` house robber family
- `DP.LN.3` decode ways / counting strings
- `DP.LN.4` word break and partition feasibility
- `DP.LN.5` max product / sign-tracking
- `DP.LN.6` integer break, ugly numbers
- `DP.LN.7` min-cost with k-step jumps

### DP.GD · Grid / 2D path

- `DP.GD.1` unique paths and obstacles
- `DP.GD.2` min path sum, triangle
- `DP.GD.3` maximal square/rectangle
- `DP.GD.4` dungeon game (reverse DP, LC 174)
- `DP.GD.5` two-walker DP
- `DP.GD.6` falling path

### DP.KN · Knapsack family

- `DP.KN.1` 0/1 knapsack
- `DP.KN.2` subset sum and partition equal
- `DP.KN.3` target sum
- `DP.KN.4` unbounded / coin change min
- `DP.KN.5` coin change ways
- `DP.KN.6` combination sum IV order matters
- `DP.KN.7` multi-dimension
- `DP.KN.8` bounded knapsack with binary splitting
- `DP.KN.9` group knapsack
- `DP.KN.10` perfect squares

### DP.SQ · Two-sequence DP

- `DP.SQ.1` LCS
- `DP.SQ.2` edit distance
- `DP.SQ.3` distinct subsequences
- `DP.SQ.4` interleaving strings
- `DP.SQ.5` regex / wildcard matching
- `DP.SQ.6` shortest common supersequence
- `DP.SQ.7` delete operations

### DP.LS · Longest increasing subsequence

- `DP.LS.1` O(n^2) LIS
- `DP.LS.2` O(n log n) with patience tails
- `DP.LS.3` count LIS
- `DP.LS.4` Russian doll
- `DP.LS.5` largest divisible subset
- `DP.LS.6` bitonic and LIS with data structure

### DP.IN · Interval DP

- `DP.IN.1` burst balloons
- `DP.IN.2` matrix-chain multiplication
- `DP.IN.3` palindromic substrings/partition
- `DP.IN.4` min cost to cut a stick
- `DP.IN.5` triangulation
- `DP.IN.6` stone merging
- `DP.IN.7` strange printer / remove boxes

### DP.TR · Tree DP

- `DP.TR.1` rob on tree
- `DP.TR.2` diameter and max path sum
- `DP.TR.3` subtree knapsack
- `DP.TR.4` rerooting (sum of distances)
- `DP.TR.5` tree matching / independent set
- `DP.TR.6` camera placement

### DP.BM · Bitmask DP

- `DP.BM.1` travelling salesman
- `DP.BM.2` assignment / team selection
- `DP.BM.3` game on subsets
- `DP.BM.4` SOS DP (subset sums)
- `DP.BM.5` broken-profile / tiling DP (cp-algorithms Parquet)
- `DP.BM.6` partition into k groups

### DP.DG · Digit DP

- `DP.DG.1` count numbers <= N with property
- `DP.DG.2` tight / leading-zero / mask states

### DP.ST · State-machine DP

- `DP.ST.1` stock buy/sell with cooldown/fee/k transactions
- `DP.ST.2` automaton DP (KMP automaton)
- `DP.ST.3` paint house / ticket cost

### DP.PB · Probability / expectation DP

- `DP.PB.1` dice and random walks
- `DP.PB.2` linearity of expectation
- `DP.PB.3` game win probability

### DP.CN · Counting DP (mod 1e9+7)

- `DP.CN.1` paths and tilings
- `DP.CN.2` Catalan structures
- `DP.CN.3` partitions and compositions
- `DP.CN.4` inclusion-exclusion in DP

### DP.PT · Partition / split DP

- `DP.PT.1` split array largest sum
- `DP.PT.2` palindrome partition min cuts
- `DP.PT.3` partition array for max sum

### DP.GM · Game DP / minimax

- `DP.GM.1` predict the winner
- `DP.GM.2` stone game family
- `DP.GM.3` can-I-win
- `DP.GM.4` Sprague-Grundy (see MAT.GT)

### DP.DG2 · DP on DAG / topological order

- `DP.DG2.1` longest path in DAG
- `DP.DG2.2` count paths
- `DP.DG2.3` CSES Longest Flight Route, Game Routes

### DP.OP · DP optimizations

- `DP.OP.1` prefix-sum optimization
- `DP.OP.2` monotonic deque optimization
- `DP.OP.3` convex hull trick and Li Chao tree
- `DP.OP.4` divide-and-conquer optimization
- `DP.OP.5` Knuth optimization
- `DP.OP.6` bitset optimization
- `DP.OP.7` Aliens trick (lambda optimization)
- `DP.OP.8` slope trick
- `DP.OP.9` matrix exponentiation for linear recurrences
- `DP.OP.10` SOS DP

### DP.CT · Circular and cyclic DP

- `DP.CT.1` rob circular
- `DP.CT.2` circular subarray
- `DP.CT.3` break the cycle by fixing a point

### DP.SO · Space and speed optimization

- `DP.SO.1` rolling arrays
- `DP.SO.2` in-place update order
- `DP.SO.3` memo vs tabulation
- `DP.SO.4` state compression

### DP.TD · Memoized recursion technique

- `DP.TD.1` top-down with cache
- `DP.TD.2` recursion limits
- `DP.TD.3` converting to iterative


## DS · Data-structure patterns

### DS.LL · Linked lists

- `DS.LL.1` reversal (whole, range, k-group: LC 206, 92, 25, 24)
- `DS.LL.2` merge sorted lists, merge k lists
- `DS.LL.3` runner techniques
- `DS.LL.4` reorder and partition
- `DS.LL.5` dummy-node technique
- `DS.LL.6` copy with random pointer
- `DS.LL.7` add numbers
- `DS.LL.8` intersection
- `DS.LL.9` sort list
- `DS.LL.10` doubly-linked list design
- `DS.LL.11` flatten multilevel

### DS.TR · Binary trees

- `DS.TR.1` DFS traversals (pre/in/post), recursive and iterative
- `DS.TR.2` BFS level order variants
- `DS.TR.3` Return-value recursion (height, diameter, balanced)
- `DS.TR.4` Path sums (root-to-leaf, any path, prefix sums on paths)
- `DS.TR.5` LCA
- `DS.TR.6` Construct from traversals
- `DS.TR.7` Serialize / deserialize
- `DS.TR.8` Views and boundary (left/right/top/vertical)
- `DS.TR.9` Symmetry, same-tree, subtree
- `DS.TR.10` Modify structure (invert, flatten, connect next pointers)
- `DS.TR.11` Distance-k and parent pointers
- `DS.TR.12` Delete nodes / forest
- `DS.TR.13` Morris traversal (O(1) space)
- `DS.TR.14` Tree to graph conversion

### DS.BST · Binary search trees

- `DS.BST.1` validate
- `DS.BST.2` kth smallest, inorder successor, iterator
- `DS.BST.3` insert/delete
- `DS.BST.4` build from sorted array/list, from preorder
- `DS.BST.5` range queries and two-sum in BST
- `DS.BST.6` recover swapped nodes
- `DS.BST.7` count BSTs
- `DS.BST.8` balancing trees (AVL, red-black, treap: cp-algorithms Treap)

### DS.TRIE · Tries

- `DS.TRIE.1` insert/search/prefix
- `DS.TRIE.2` wildcard search
- `DS.TRIE.3` trie + backtracking on grids
- `DS.TRIE.4` autocomplete and top suggestions
- `DS.TRIE.5` replace words / longest word
- `DS.TRIE.6` XOR trie
- `DS.TRIE.7` prefix and suffix search
- `DS.TRIE.8` stream of characters, Aho-Corasick
- `DS.TRIE.9` count words by prefix

### DS.HP · Heap / priority queue

- `DS.HP.1` Top K elements (size-k heap)
- `DS.HP.2` K-way merge
- `DS.HP.3` Two heaps (running median, sliding median)
- `DS.HP.4` Scheduling and greedy with heap
- `DS.HP.5` Heap + hashmap, lazy deletion
- `DS.HP.6` Dijkstra-style relaxation
- `DS.HP.7` Event simulation
- `DS.HP.8` Heap sort / build-heap complexity
- `DS.HP.9` Custom priority comparators / tuples

### DS.UF · Disjoint set union

- `DS.UF.1` connectivity and components count
- `DS.UF.2` redundant connection / cycle detection
- `DS.UF.3` accounts merge / equivalence classes
- `DS.UF.4` grid DSU
- `DS.UF.5` Kruskal's MST
- `DS.UF.6` weighted DSU
- `DS.UF.7` DSU with rollback and offline queries
- `DS.UF.8` DSU for bipartite check
- `DS.UF.9` stones/regions problems

### DS.HS · Hash-based design and caches

- `DS.HS.1` LRU cache
- `DS.HS.2` LFU cache
- `DS.HS.3` randomized set with O(1) ops
- `DS.HS.4` hash map/set implementation
- `DS.HS.5` time-based key-value and snapshot structures
- `DS.HS.6` all-O(1) structures
- `DS.HS.7` rolling hash
- `DS.HS.8` consistent hashing and hash functions

### DS.OR · Ordered structures

- `DS.OR.1` TreeMap/TreeSet floor/ceiling
- `DS.OR.2` order statistics
- `DS.OR.3` sliding window median
- `DS.OR.4` skip lists and balanced trees
- `DS.OR.5` policy-based structures (C++ ordered_set). LC tag ordered-set

### DS.SD · Design problems (class and API design)

- `DS.SD.1` iterators
- `DS.SD.2` stacks and queues with extra ops
- `DS.SD.3` feeds and counters
- `DS.SD.4` file systems and tries as design
- `DS.SD.5` circular buffers
- `DS.SD.6` data stream problems
- `DS.SD.7` game design (tic-tac-toe, snake) as simulation
- `DS.SD.8` concurrency-flavored design

### DS.SG · Segment tree, Fenwick tree, sparse table, sqrt decomposition

- `DS.SG.1` Segment tree, Fenwick tree, sparse table, sqrt decomposition


## GRA · Graphs

### GRA.RP · Representation and traversal basics

- `GRA.RP.1` adjacency list vs matrix vs edge list
- `GRA.RP.2` BFS and DFS (recursive, iterative)
- `GRA.RP.3` grid as a graph (4/8 directions)
- `GRA.RP.4` implicit state-space graphs
- `GRA.RP.5` visited-set discipline

### GRA.BF · BFS family

- `GRA.BF.1` shortest path in unweighted graph
- `GRA.BF.2` multi-source BFS (rotting oranges, walls and gates, 01 matrix)
- `GRA.BF.3` 0-1 BFS with a deque
- `GRA.BF.4` BFS over states (word ladder, lock, sliding puzzle, bitmask states)
- `GRA.BF.5` bidirectional BFS
- `GRA.BF.6` level-by-level BFS

### GRA.DF · DFS family

- `GRA.DF.1` connected components and flood fill
- `GRA.DF.2` cycle detection (directed with colors, undirected with parent)
- `GRA.DF.3` DFS with timestamps (tin/tout, parent, depth)
- `GRA.DF.4` Euler tour flattening
- `GRA.DF.5` pacific/atlantic style reverse search
- `GRA.DF.6` clone/copy graph
- `GRA.DF.7` backtracking on graphs (all paths)
- `GRA.DF.8` recursion depth limits

### GRA.TS · Topological sort

- `GRA.TS.1` Kahn's algorithm (indegrees)
- `GRA.TS.2` DFS post-order
- `GRA.TS.3` course schedule
- `GRA.TS.4` alien dictionary
- `GRA.TS.5` DP over a DAG
- `GRA.TS.6` parallel courses and longest chain
- `GRA.TS.7` unique ordering detection

### GRA.SP · Shortest paths

- `GRA.SP.1` Dijkstra (heap)
- `GRA.SP.2` Dijkstra with extra state (k stops, fuel)
- `GRA.SP.3` Bellman-Ford and SPFA
- `GRA.SP.4` Floyd-Warshall
- `GRA.SP.5` negative cycle detection
- `GRA.SP.6` shortest path counting
- `GRA.SP.7` minimax / bottleneck paths (minimize the maximum edge)
- `GRA.SP.8` difference constraints
- `GRA.SP.9` A
- `GRA.SP.10` Johnson
- `GRA.SP.11` 0-1 BFS
- `GRA.SP.12` multi-criteria paths

### GRA.MS · Minimum spanning tree

- `GRA.MS.1` Kruskal + DSU
- `GRA.MS.2` Prim with heap
- `GRA.MS.3` Boruvka
- `GRA.MS.4` second-best MST
- `GRA.MS.5` MST on implicit/complete graphs
- `GRA.MS.6` max spanning tree and MST queries

### GRA.CN · Connectivity

- `GRA.CN.1` bridges
- `GRA.CN.2` articulation points
- `GRA.CN.3` biconnected components
- `GRA.CN.4` strongly connected components (Tarjan, Kosaraju)
- `GRA.CN.5` condensation DAG
- `GRA.CN.6` 2-SAT
- `GRA.CN.7` strong orientation
- `GRA.CN.8` dynamic connectivity offline

### GRA.EU · Eulerian and Hamiltonian

- `GRA.EU.1` Hierholzer for Euler path/circuit
- `GRA.EU.2` Euler conditions (degrees)
- `GRA.EU.3` reconstruct itinerary
- `GRA.EU.4` de Bruijn sequences
- `GRA.EU.5` Hamiltonian path via bitmask DP

### GRA.FL · Flows and matching

- `GRA.FL.1` max flow (Edmonds-Karp, Dinic)
- `GRA.FL.2` min cut
- `GRA.FL.3` bipartite matching (Kuhn, Hopcroft-Karp)
- `GRA.FL.4` assignment problem (Hungarian)
- `GRA.FL.5` min-cost max-flow
- `GRA.FL.6` flows with demands
- `GRA.FL.7` project selection and closure
- `GRA.FL.8` Konig's theorem and vertex covers

### GRA.BP · Bipartite and coloring

- `GRA.BP.1` bipartite check (BFS/DFS/DSU)
- `GRA.BP.2` possible bipartition
- `GRA.BP.3` odd cycle logic
- `GRA.BP.4` graph coloring heuristics

### GRA.TA · Tree algorithms on graphs

- `GRA.TA.1` diameter and centers
- `GRA.TA.2` LCA (binary lifting, Euler tour + RMQ, Tarjan offline)
- `GRA.TA.3` heavy-light decomposition
- `GRA.TA.4` centroid decomposition
- `GRA.TA.5` rerooting
- `GRA.TA.6` small-to-large merging
- `GRA.TA.7` tree isomorphism and hashing
- `GRA.TA.8` Prufer codes
- `GRA.TA.9` virtual trees
- `GRA.TA.10` binary lifting for k-th ancestor

### GRA.FG · Functional graphs

- `GRA.FG.1` cycle in functional graph
- `GRA.FG.2` k-th successor by binary lifting
- `GRA.FG.3` rho-shaped structure

### GRA.GM · Games on graphs

- `GRA.GM.1` win/lose/draw by retrograde analysis
- `GRA.GM.2` Sprague-Grundy on DAGs (see MAT.GT)

### GRA.SPC · Special structures

- `GRA.SPC.1` planar graphs (cp-algorithms)
- `GRA.SPC.2` grid shortest path with obstacle elimination
- `GRA.SPC.3` graph on permutations
- `GRA.SPC.4` cycle space and XOR basis on graphs


## MAT · Math, number theory, combinatorics, geometry, bits and games

### MAT.NT · Number theory

- `MAT.NT.1` gcd/lcm and Euclid (extended Euclid, Diophantine)
- `MAT.NT.2` primes and sieves (Eratosthenes, linear, segmented)
- `MAT.NT.3` primality tests and factorization (trial division, Miller-Rabin, Pollard rho)
- `MAT.NT.4` modular arithmetic (inverse, exponentiation, CRT, discrete log, primitive roots)
- `MAT.NT.5` divisors and multiplicative functions (phi, Mobius, divisor sums)
- `MAT.NT.6` base conversion and digit sums
- `MAT.NT.7` Fibonacci and fast doubling

### MAT.CB · Combinatorics

- `MAT.CB.1` binomial coefficients mod p (factorials, Lucas)
- `MAT.CB.2` Catalan numbers and bracket sequences
- `MAT.CB.3` stars and bars
- `MAT.CB.4` inclusion-exclusion
- `MAT.CB.5` Burnside / Polya
- `MAT.CB.6` derangements and Stirling numbers
- `MAT.CB.7` generating combinations/permutations
- `MAT.CB.8` pigeonhole
- `MAT.CB.9` counting with symmetry

### MAT.PR · Probability and sampling

- `MAT.PR.1` expectation and linearity of expectation
- `MAT.PR.2` reservoir sampling
- `MAT.PR.3` rejection sampling
- `MAT.PR.4` shuffle correctness (Fisher-Yates)
- `MAT.PR.5` weighted random pick

### MAT.GE · Geometry

- `MAT.GE.1` vectors, cross/dot products, orientation
- `MAT.GE.2` segment intersection
- `MAT.GE.3` polygon area and point in polygon
- `MAT.GE.4` convex hull (Andrew, Graham)
- `MAT.GE.5` rotating calipers
- `MAT.GE.6` closest pair
- `MAT.GE.7` sweep line geometry
- `MAT.GE.8` Pick's theorem and lattice points
- `MAT.GE.9` circles and tangents
- `MAT.GE.10` half-plane intersection
- `MAT.GE.11` Manhattan distance transforms
- `MAT.GE.12` minimum enclosing circle
- `MAT.GE.13` Delaunay/Voronoi

### MAT.NM · Numerical methods and linear algebra

- `MAT.NM.1` Gaussian elimination and determinants
- `MAT.NM.2` matrix exponentiation
- `MAT.NM.3` linear recurrences
- `MAT.NM.4` FFT / NTT and polynomial operations
- `MAT.NM.5` Newton's method
- `MAT.NM.6` Simpson integration
- `MAT.NM.7` big integer arithmetic

### MAT.BT · Bit manipulation

- `MAT.BT.1` basic ops (set/clear/toggle/check, lowbit)
- `MAT.BT.2` XOR properties (single number, swap, parity)
- `MAT.BT.3` counting bits and popcount DP
- `MAT.BT.4` submask and subset enumeration
- `MAT.BT.5` bitwise AND/OR range tricks
- `MAT.BT.6` Gray code
- `MAT.BT.7` bitset optimization
- `MAT.BT.8` XOR basis (linear basis)
- `MAT.BT.9` bitwise tries
- `MAT.BT.10` bitmask as set state (see DP.BM)

### MAT.GT · Game theory

- `MAT.GT.1` Nim and Nim variants
- `MAT.GT.2` Sprague-Grundy numbers
- `MAT.GT.3` minimax and alpha-beta
- `MAT.GT.4` parity and symmetry strategies
- `MAT.GT.5` misere games
- `MAT.GT.6` games on graphs
- `MAT.GT.7` DP games (see DP.GM)

### MAT.SC · Scheduling theory

- `MAT.SC.1` one machine ordering
- `MAT.SC.2` two machines (Johnson's rule)
- `MAT.SC.3` deadlines and durations

### MAT.EX · Expression parsing

- `MAT.EX.1` shunting-yard
- `MAT.EX.2` recursive descent
- `MAT.EX.3` calculators

### MAT.IN · Math tricks in interviews

- `MAT.IN.1` digit manipulation
- `MAT.IN.2` palindromic numbers
- `MAT.IN.3` happy numbers
- `MAT.IN.4` roman numerals
- `MAT.IN.5` excel columns
- `MAT.IN.6` trailing zeros of factorial
- `MAT.IN.7` reverse integer with overflow

### MAT.CN · Constructive and parity reasoning

- `MAT.CN.1` invariants
- `MAT.CN.2` coloring arguments
- `MAT.CN.3` parity
- `MAT.CN.4` pigeonhole
- `MAT.CN.5` extremal principle


## STR · Strings

### STR.BS · String basics and parsing

- `STR.BS.1` reverse/split/join and tokenization
- `STR.BS.2` atoi / number parsing
- `STR.BS.3` compression and run-length
- `STR.BS.4` zigzag and formatting
- `STR.BS.5` case and character classes
- `STR.BS.6` big-number string arithmetic

### STR.PL · Palindromes

- `STR.PL.1` expand around center
- `STR.PL.2` DP table
- `STR.PL.3` Manacher's algorithm (cp-algorithms)
- `STR.PL.4` palindromic tree
- `STR.PL.5` palindrome pairs with trie/hash
- `STR.PL.6` shortest palindrome via KMP

### STR.AN · Anagram and permutation matching

- `STR.AN.1` frequency compare window
- `STR.AN.2` group by signature
- `STR.AN.3` substring with concatenation

### STR.MT · Pattern matching

- `STR.MT.1` KMP / prefix function
- `STR.MT.2` Z-function
- `STR.MT.3` Rabin-Karp
- `STR.MT.4` Boyer-Moore
- `STR.MT.5` Aho-Corasick for many patterns
- `STR.MT.6` regex/wildcard via DP (see DP.SQ)

### STR.HS · String hashing

- `STR.HS.1` polynomial rolling hash
- `STR.HS.2` double hashing / anti-collision
- `STR.HS.3` LCP via hash + binary search
- `STR.HS.4` duplicate substrings
- `STR.HS.5` hashing structures (tree hashing)

### STR.SF · Suffix structures

- `STR.SF.1` suffix array and LCP array
- `STR.SF.2` suffix automaton
- `STR.SF.3` suffix tree (Ukkonen)
- `STR.SF.4` distinct substring counting
- `STR.SF.5` longest repeated substring
- `STR.SF.6` Lyndon factorization and minimal rotation

### STR.SQ · Subsequence problems

- `STR.SQ.1` is-subsequence
- `STR.SQ.2` count distinct subsequences
- `STR.SQ.3` LCS and edit distance (see DP.SQ)
- `STR.SQ.4` smallest subsequence of distinct characters

### STR.GR · String greedy and lexicographic

- `STR.GR.1` remove k digits / duplicates
- `STR.GR.2` partition labels
- `STR.GR.3` reorganize string
- `STR.GR.4` custom order sorting

### STR.SW · String windows

- `STR.SW.1` String windows

### STR.TR · String + trie

- `STR.TR.1` String + trie

### STR.RP · Repetitions and periodicity

- `STR.RP.1` repeated substring
- `STR.RP.2` periods and borders
- `STR.RP.3` finding repetitions (Main-Lorentz, cp-algorithms)
- `STR.RP.4` string rotation checks


## QRY · Query, offline and advanced structure techniques

### QRY.RQ · Range queries on static arrays

- `QRY.RQ.1` prefix sums (see ARR.PS)
- `QRY.RQ.2` sparse table for RMQ (idempotent queries)
- `QRY.RQ.3` min/max stack and queue
- `QRY.RQ.4` sqrt tree

### QRY.SG · Segment trees

- `QRY.SG.1` point update, range query
- `QRY.SG.2` lazy propagation (range update)
- `QRY.SG.3` iterative/bottom-up segment tree
- `QRY.SG.4` merge-sort tree
- `QRY.SG.5` persistent segment tree
- `QRY.SG.6` segment tree beats
- `QRY.SG.7` segment tree on coordinates (compression)
- `QRY.SG.8` descent (find first index with property)

### QRY.BT · Fenwick / BIT

- `QRY.BT.1` point update prefix query
- `QRY.BT.2` range update point query
- `QRY.BT.3` inversion counting
- `QRY.BT.4` 2D BIT
- `QRY.BT.5` BIT binary descent for k-th

### QRY.SQ · Sqrt decomposition and Mo's algorithm

- `QRY.SQ.1` block decomposition
- `QRY.SQ.2` Mo's offline queries
- `QRY.SQ.3` Mo on trees
- `QRY.SQ.4` sqrt on queries

### QRY.CC · Coordinate compression

- `QRY.CC.1` compress values to ranks before BIT/segment tree

### QRY.OF · Offline processing

- `QRY.OF.1` sort queries and sweep
- `QRY.OF.2` offline DSU
- `QRY.OF.3` CDQ divide and conquer
- `QRY.OF.4` parallel binary search

### QRY.CD · CDQ and D&C on time

- `QRY.CD.1` offline dynamic problems

### QRY.PB · Parallel binary search

- `QRY.PB.1` answer many monotone queries together

### QRY.BL · Binary lifting

- `QRY.BL.1` k-th ancestor
- `QRY.BL.2` LCA
- `QRY.BL.3` jump pointers on functional graphs

### QRY.LS · Line sweep

- `QRY.LS.1` events sorted by coordinate
- `QRY.LS.2` sweep + ordered set
- `QRY.LS.3` sweep + segment tree (rectangle union)

### QRY.SM · Small-to-large merging and DSU on tree

- `QRY.SM.1` Small-to-large merging and DSU on tree

### QRY.HD · Heavy structures

- `QRY.HD.1` HLD
- `QRY.HD.2` centroid decomposition
- `QRY.HD.3` link-cut trees
- `QRY.HD.4` treaps/splay (implicit keys)
- `QRY.HD.5` persistent structures
- `QRY.HD.6` wavelet trees
- `QRY.HD.7` KD-trees

### QRY.RM · Range median / k-th / distinct counts

- `QRY.RM.1` merge-sort tree
- `QRY.RM.2` persistent segment tree
- `QRY.RM.3` wavelet tree

### QRY.TA · Techniques for amortization

- `QRY.TA.1` amortized analysis
- `QRY.TA.2` potential functions
- `QRY.TA.3` two pointers as amortization


## TRK · Optional tracks (off by default)

### TRK.SQ · SQL / Database

- `TRK.SQ.1` joins
- `TRK.SQ.2` group by and having
- `TRK.SQ.3` window functions (rank
- `TRK.SQ.4` lag/lead
- `TRK.SQ.5` running totals)
- `TRK.SQ.6` self-joins
- `TRK.SQ.7` anti-joins
- `TRK.SQ.8` recursive CTEs
- `TRK.SQ.9` pivoting
- `TRK.SQ.10` deduplication
- `TRK.SQ.11` gaps and islands

### TRK.CC · Concurrency

- `TRK.CC.1` ordering with semaphores/locks/condition variables
- `TRK.CC.2` producer-consumer
- `TRK.CC.3` bounded blocking queue
- `TRK.CC.4` dining philosophers
- `TRK.CC.5` thread-safe counters (LeetCode category concurrency)

### TRK.SH · Shell

- `TRK.SH.1` grep/sed/awk one-liners
- `TRK.SH.2` parsing files (LeetCode category shell)

### TRK.JS · JavaScript

- `TRK.JS.1` closures
- `TRK.JS.2` promises
- `TRK.JS.3` async patterns
- `TRK.JS.4` array methods (LeetCode category javascript)

### TRK.PD · Pandas

- `TRK.PD.1` dataframe filtering
- `TRK.PD.2` grouping
- `TRK.PD.3` merging (LeetCode category pandas)

### TRK.IN · Interactive problems

- `TRK.IN.1` binary search with queries, guess games, adaptive judges (LC tag interactive
- `TRK.IN.2` CF interactive, communication)
