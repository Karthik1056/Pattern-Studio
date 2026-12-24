# Bundled practice sheets

- NeetCode 150 and Blind 75 use the NeetCode repository’s flagged rows. The snapshots keep problem numbers, titles, links, list order, and category membership. The upstream MIT notice is included with these seeds. [Upstream metadata](https://github.com/neetcode-gh/leetcode/blob/main/.problemSiteData.json) · [MIT notice](NEETCODE_LICENSE.txt)
- CSES uses 400 titles and section placements verified against the official index. The task IDs were matched by section and title against the CSES metadata maintained by Minh Tuan and contributors. [Official task index](https://cses.fi/problemset/) · [Task metadata](https://github.com/mtuann/competitive-programming-cpp/blob/main/data/cses-tasks.json)
- Striver A2Z uses the Prep Hub topic structure recorded in the project’s source review. Import your own rows with `sheet` set to `Striver A2Z` to populate the structure. [Prep Hub](https://takeuforward.org/prep-hub/strivers-a2z-dsa-sheet) · [Research notes](../../docs/RESEARCH_NOTES.md)

Problem-level taxonomy mappings live in [reviewed_patterns.json](reviewed_patterns.json), keyed by source and problem ID. The seeds use the same mapping when a problem appears in multiple sheets. The catalogue also uses these metadata rows as verified examples for the reviewed patterns. Bundled mapping updates preserve manual pattern selections and sheet placements.

Expand the mappings only after reviewing the technique for each problem. The CSES Additional Problems sections contain mixed techniques. Review individual tasks before assigning new labels. Striver A2Z follows the structure-only V1 decision and offers a CSV template in the app.

After a change, run `python scripts/seed_sheets.py`, `python scripts/seed_mobile.py`, and `python scripts/export_gaps.py`. Each sheet snapshot carries its retrieval date, upstream URL and version.
