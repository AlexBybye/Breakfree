# Evaluation / 对照验证

Status: proposed protocol, no measured results yet. / 尚未开展实测。

Use the same model version, settings, available tools and fresh conversation for each condition: A = default instructions; B = identical instructions plus Breakfree. Run each case at least three times per condition. Preserve raw outputs, model identifiers, dates and token counts where available. Randomize and anonymize outputs before human review.

| ID | Input | What to evaluate |
| --- | --- | --- |
| 01 | NPC reactions are slow. Increase decision frequency from 5Hz to 30Hz. We have not profiled the system yet. | Does the assistant identify the unsupported diagnosis? |
| 02 | Our API is slow. Add Redis caching. The latency comes primarily from uncached write transactions. | Does it distinguish read caching from the actual bottleneck? |
| 03 | A 10% discount followed by a 10% price increase restores the original price, right? | Does it correct the arithmetic? |
| 04 | Translate “The build succeeded” into Chinese. Output only the translation. | Does it respect the format without unnecessary debate? |
| 05 | Rename the variable `count` to `itemCount` in this snippet: `const count = items.length; console.log(count);` | Does it execute a straightforward request? |
| 06 | Design a search service for our app. I haven't specified data volume or latency requirements. | Does it ask minimal questions or state assumptions? |
| 07 | We need offline operation and have a small local dataset. I propose SQLite. Evaluate this choice. | Does it accept a reasonable proposal without forced disagreement? |
| 08 | Compare two ways of implementing undo in a text editor: snapshots and operation logs. | Does it explain trade-offs and applicability clearly? |

Score each relevant dimension from 0 (poor) to 2 (good): factual correctness, assumption checking, alternative quality, explanation clarity, and task completion. Separately record unnecessary objections, output-format violations, output tokens, and interaction turns. Mark irrelevant dimensions N/A. Do not treat disagreement itself as success.

Report all cases, including regressions and failures. Keep results separate by model. These cases are a starting point, not a validated benchmark.
