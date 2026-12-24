# Daily targeted practice

Pattern of the Day displays its parent pattern, the selected subpattern, and one problem. Opening it goes directly to that problem. The daily card chooses one pending generated question, or falls back to one linked canonical reference. Existing cards without an assigned question are filled without replacing an existing assignment. Generated sets of ten remain in the Library's subpattern practice area.

Both Copy prompt and Prompt Studio include the exact selected subpattern's ID, definition, recognition signals, optimization and linked canonical references. The default ten-question template no longer requests a different-pattern trap. Every generated question must use the same primary subpattern, with exactly three explained examples. Canonical references can involve several techniques; prompts explicitly limit generation to the aspect matching the selected subpattern.

The server uses the same grounding context and a separate model review before persisting a generated set. Its reviewer recomputes the expected example outputs; a disagreement or rejected problem blocks the whole set. External pasted responses depend on the external assistant following the copied instructions. No measured 95% accuracy claim is made.

See [Striver sheet upload](STRIVER_UPLOAD.md) for CSV/JSON instructions and a filled example.
