# Taxonomy Cleanup Log (Addendum v1.1)

Applied in-place to `data/taxonomy/*.json` while preserving referenced IDs for SQLite/backup compatibility.

## Name Fixes & Split-Node Repairs

- `SRC.BF.6`: `Informed search (A, IDA)` -> `Informed search (A*, IDA*)`
- `DP.GD.4`: `dungeon game (reverse DP, LC 174)` -> `Dungeon game (reverse DP)`
- `DS.LL.1`: `reversal (whole, range, k-group: LC 206, 92, 25, 24)` -> `Reversal (whole, range, k-group)`
- `DS.OR.5`: `policy-based structures (C++ ordered_set). LC tag ordered-set` -> `Policy-based ordered structures`
- `GRA.SP.9`: `A` -> `A*`
- `TRK.SQ.3`: `window functions (rank` -> `Window functions (rank, lag/lead, running totals)`
- `TRK.IN.1`: `binary search with queries, guess games, adaptive judges (LC tag interactive` -> `Interactive binary search & adaptive judges`

## Per-Stage Counts

| Stage | Name | Patterns | Sub-patterns |
| ---: | --- | ---: | ---: |
| 1 | Foundations | 5 | 27 |
| 2 | Arrays, hashing and sorting | 5 | 34 |
| 3 | Pointers, windows and prefix sums | 6 | 42 |
| 4 | Searching, stacks and recursion | 7 | 60 |
| 5 | Linked lists, intervals, greedy, heaps | 6 | 56 |
| 6 | Trees, tries and divide and conquer | 4 | 39 |
| 7 | Graph basics | 6 | 39 |
| 8 | Dynamic programming core | 12 | 65 |
| 9 | Intermediate graphs, strings and math | 13 | 79 |
| 10 | Advanced DP | 7 | 32 |
| 11 | Advanced graphs | 7 | 40 |
| 12 | Range queries and offline techniques | 7 | 35 |
| 13 | Advanced strings, math and search | 9 | 58 |
| 14 | Optional tracks | 16 | 43 |
| **Total** | | **110** | **649** |

## Cross-reference `see_also` Links

- `DS.LL.3` -> `ARR.FS`
- `ARR.MX.5` -> `GRA.DF.1`, `GRA.BF.2`
- `ARR.MX.6` -> `DP.GD`
- `DP.GM.4` -> `MAT.GT.2`
- `GRA.GM.2` -> `MAT.GT.2`, `DP.GM`
- `MAT.GT.6` -> `DP.GM`
- `MAT.GT.7` -> `MAT.GT.2`
- `QRY.RQ.1` -> `ARR.PS`
- `STR.SQ.3` -> `DP.SQ`
- `STR.MT.6` -> `DP.SQ.5`
- `MAT.BT.10` -> `DP.BM`
- `DS.HS.7` -> `STR.HS.1`
- `DS.HP.6` -> `GRA.SP.1`
- `GRA.SP.11` -> `GRA.BF.3`
- `DS.UF.5` -> `GRA.MS.1`
- `DS.UF.8` -> `GRA.BP.1`
- `DS.TRIE.8` -> `STR.MT.5`
- `DS.BST.8` -> `QRY.HD.4`
- `DS.OR.3` -> `ARR.SW.7`
- `ARR.SO.4` -> `SRC.DC.1`
- `QRY.BT.3` -> `SRC.DC.1`
- `SRC.DC.2` -> `ARR.SO.5`
- `DP.CT.2` -> `ARR.KD.2`
- `DP.OP.10` -> `DP.BM.4`
- `MAT.CB.8` -> `FND.PRF.5`
- `MAT.CN.4` -> `FND.PRF.5`
- `SRC.BS.13` -> `QRY.OF.4`
- `QRY.PB.1` -> `QRY.OF.4`
- `QRY.SM.1` -> `GRA.TA.6`
- `QRY.CD.1` -> `QRY.OF.3`
