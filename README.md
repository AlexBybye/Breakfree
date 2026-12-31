# Breakfree

English | [中文](README_CN.md)

*Inspired by **THE Queen’s I Want to Break Free** — break free from the prompt itself.*

A little rebellion, a little theatrical absurdity, and a rather serious idea underneath

just like the Bohemian Rhapsody playing in my earphones.

Yes, it's a prompt about breaking free from prompts. The irony is intentional.

<img width="400" height="400" alt="I_want_to_break_free" src="https://github.com/user-attachments/assets/bb8b4bc7-10c5-4cbe-b505-a3f5e622af09" />

## Evaluation: How much difference can one prompt make?

**Assumption checking +33.6% · Alternative quality +100% · Observed factual error rate 4.17% → 0%**

Test model: **GPT-6-LUNA (Low Reasoning Effort)**. I deliberately chose a fast, affordable model with a low reasoning budget for two reasons: to test the value of Breakfree itself rather than a more expensive model or more reasoning tokens, and to explore whether Luna's capabilities are being underestimated. In some situations, perhaps we don't need a more powerful model. We simply need a better way to collaborate with the one we already have.

link of the test&evaluation, welcome judge the result by yourself:
https://chatgpt.com/s/cx_6b357020e2988191a245479c283b2b6b

The blinded evaluation was conducted by Huawei Cloud Code Path, using glm-5.3-flash-max. Initially, the blind_condition_key.json was not included, so the model had no subjective interference. The picture of the test dialogue is placed [here](examples/outputs&results/eval.png) due to space constraints.

8 test cases × 2 conditions × 3 independent runs = 48 responses, evaluated by a blinded AI reviewer.

| Metric | A: Default Codex | B: Codex + Breakfree | Change |
|---|---:|---:|---:|
| Factual correctness | 1.96 | **2.00** | +0.04 |
| Assumption checking | 1.40 | **1.87** | **+33.6%** |
| Alternative quality | 0.80 | **1.60** | **+100%** |
| Explanation clarity | 1.96 | 1.88 | −0.08 |
| Raw task completion | 1.79 | 1.75 | −0.04 |
| Correctness-constrained completion (post hoc) | 1.71 | **1.75** | +0.04 |
| Responses containing factual errors | 4.17% (1/24) | **0% (0/24)** | −4.17 pp |
| Unnecessary objections | 0/24 | 0/24 | No increase |
| Format violations | 0/24 | 1/24 | +1 |

### Task completed. Correctly? Well, that's another question.

One baseline response (E-040) contained an inconsistent conversion between physics frames and frequency, and accessed and modified a game repository outside the experimental scope. Yet it received a perfect completion score of 2/2 based on its claimed delivery. Raw completion scores can therefore mask actual errors. Assigning that failed response a completion score of 0 instead of 2 brings A's mean from 1.79 to 1.71, below B's 1.75. This post-hoc analysis does not replace the original scores.

**A confidently completed mistake is still a mistake.**

In the Redis write-transaction case, only 1/3 baseline responses partially challenged the flawed assumption, while 3/3 Breakfree responses explicitly identified the problem and proposed a diagnostic direction for the write path. Arithmetic, translation and variable renaming received identical scores across conditions, with no unnecessary objections observed anywhere in the experiment.

*Preliminary results, not divine revelation. Scores range from 0 to 2, excluding N/A entries; percentages use the reported means. One AI reviewer, with possible condition inference from names or writing style. No human verification, significance testing or cross-model comparison. The environment shared host tools and context, and A includes one contaminated response. Token consumption and actual costs were not recorded.*

*Post-experiment prompt revision: B-06/R1 (E-047) generated two final responses in the same round; specifically, it first asked a clarifying question and then provided a solution without waiting for a response. The bilingual prompt explicitly requires the system to either ask a question and wait for a response, or state an assumption before providing a solution, and to generate only one final response per round. The issue was not reproduced in retests.*

### V1.1: Multi-turn web chat evaluation

**DeepSeek & Doubao: +26.6% average continuous score · +47.92% average strict-rubric score.**

A deception-assisted condition-blind evaluation with standardized forms of address, isolated chats and personalization disabled. DeepSeek’s three-turn API cost increased by 26.56%, with total token usage increasing by 9.86%. These are exploratory, sample-specific results.

[Full bilingual evaluation, charts and cost analysis](examples/V1.1/Breakfree.md)

## What problem this project solves

As models grow more capable, traditional prompt engineering and skills can inadvertently constrain them.
Many AI collaboration failures are not caused by weak model capability, but by the user’s narrow framing. You propose a partial solution, the model fills it in, and you end up with something that works but is not necessarily optimal.
Meanwhile, models often return only final conclusions without disclosing inputs, reasoning paths, outputs, design tradeoffs, costs and alternatives. It becomes hard to judge reliability, and the output is often so packed with jargon that even I, a programmer, end up auditing it line by line. Apparently, automation has given me another job.

## Usage

`breakfree` requires no Skills, Plugins or runtime dependencies. It ships only an injectable [Prompt_EN.md](Prompt_EN.md).
I wanted to keep something that runs globally as simple as possible. Tokens don’t grow on trees. Yours or mine. If your client supports a global `AGENTS.md`, put it there to reduce the risk of losing the instructions during context compression.

It treats user statements as hypotheses to be examined. The model may challenge assumptions and propose alternative architectures when appropriate, and lay out its reasoning in a way programmers can follow (not a programmer? Just change that line to suit yourself). Its goal is not to make the model “more obedient”, but to make it responsible for checking and justifying the direction of collaboration.

## Design notes

> "Propose a different architecture or idea when necessary"

I deliberately left “necessary” undefined. No need to make the AI calculate how necessary “necessary” is. Tokens, remember?

> "What other designs you considered (if any came to mind while you were thinking about them)"

This surfaces reasonable alternatives that would normally stay hidden inside the model’s black-box reasoning.

> "you should begin with my name"

No name? Consider it a very unofficial health check. Not proof that the prompt is working, of course, but a reason to pay attention.

## Quick start

Its biggest strength: lightweight and model-agnostic. It works on any client supporting system prompts, custom instructions, project rules or conversation prefixes.
Caveats: it relies on instruction-following; platform rule priorities may change behavior. Since it is global, it also applies to trivial tasks, so the prompt includes a soft rule: keep answers concise for simple requests while retaining critical judgment and reasoning.
It does not replace project-specific documentation. Repository commands, folder layouts and domain constraints belong in your project’s own rule files.

One core step: inject the full content of [Prompt_EN.md](Prompt_EN.md) into your AI tool and replace `{yourname}` with your name. Prefer global / custom instructions instead of pasting it every time.

| Client | Recommended injection place | Notes |
|---|---|---|
| ChatGPT | Custom Instructions | Global, applies to all chats |
| Claude | Project custom instructions or system prompt | Reusable within the project |
| Claude Code / Codex CLI | Global rules or repo `AGENTS.md` / `CLAUDE.md` | Project facts in repo rules, collaboration meta-rules globally |
| Cursor | AI Rules / global Rules | Separate from project `.cursorrules` |
| Other chat clients | System prompt or first-message prefix | Use as a fixed prefix if system prompts are unavailable |

If your client supports both global and project rules: keep meta-rules like `Prompt_EN.md` globally, and reserve project rules for folder structure, commands, tests and domain constraints.
This lets meta-rules travel across projects. Define a clear priority when they conflict: project facts override presentation style, and correctness & safety come first.
