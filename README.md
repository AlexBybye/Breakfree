# breakfree 让模型回归本初

> 一个轻量注入式全局提示词：让 AI 不再顺从你的局限认知，而是检验假设、给出更优架构，并把设计过程讲清楚。

A lightweight global prompt designed to address two common AI collaboration failures: the model underperforms because it follows the user’s limited framing, and the reasoning process is invisible while the output is filled with unexplained jargon.

Inspired by Queen’s *I Want to Break Free* — break free from the prompt itself.

## 这个项目解决什么痛点 | What problem this project solves

模型能力越来越强，传统的提示词工程，甚至于过去的 skill 都或多或少会桎梏住 AI 模型的表现。
很多 AI 协作并不是模型能力不够，而是模型被用户的提问方式限制住了。用户提出一个局部方案，模型顺着补全，最后得到一个“能跑但未必最优”的结果。
与此同时，模型经常只给结论，不交代输入、处理路径、输出、设计理由、代价和替代方案，用户无法判断方案是否可靠。并且回复充满了黑话，让我这个程序员看得也头大的很，只得以去逐行审计它做了什么。

As models grow more capable, traditional prompt engineering and skills can inadvertently constrain them.
Many AI collaboration failures are not caused by weak model capability, but by the user’s narrow framing. You propose a partial solution, the model fills it in, and you end up with something that works but is not necessarily optimal.
Meanwhile, models often return only final conclusions without disclosing inputs, reasoning paths, outputs, design tradeoffs, costs and alternatives. It becomes hard to judge reliability, and outputs are frequently packed with unexplained jargon that forces you to audit every line.

## 使用说明 | Usage

`breakfree` 不引入 Skill、Plugin 或任何运行依赖，只提供一个可注入的 Prompt.md。这种轻量化设计，正是因为我不想把一个全局使用的东西做的过于复杂，你我的 token 都来之不易，但是，请你把它放在全局 AGENT.md 中，防止上下文优化遗忘。

它把用户的陈述默认视为待检验的研究假设，要求模型在必要时反驳并提出不同的架构，同时把设计过程以程序员（你若不懂，就改成门外汉好了...）能理解的方式展开。它不是让模型“更听话”，而是让模型在合作中承担对走向的检验与解释的责任。

`breakfree` requires no Skills, Plugins or runtime dependencies. It ships only an injectable `Prompt.md`.
This lightweight design keeps a global rule simple — tokens are precious. Place it in your global `AGENT.md` to avoid it being discarded by context compression.

It treats user statements as hypotheses to be examined. The model may challenge assumptions and propose alternative architectures when appropriate, and lay out its reasoning in a way programmers (or non-technical readers) can follow. Its goal is not to make the model “more obedient”, but to make it responsible for checking and justifying the direction of collaboration.

## 关于打磨的小巧思 | Design notes

> "必要时可以提出不同的架构/方法"
> "Propose a different architecture or idea when necessary"

并没有限定必要的程度，防止 AI 过度量化，额外消耗 tokens；
No strict threshold is defined here, to avoid wasteful token-heavy over-justification.

> "你还想过哪些设计（如果思考时产生过）"
> "What other designs you considered (if any came to mind while you were thinking about them)"

AI 会给出可能你会觉得更合理的次优解，这往往会在正常对话黑盒掉。
This surfaces reasonable alternatives that would normally stay hidden inside the model’s black-box reasoning.

> "开头带上我的名字"
> "you should begin with my name"

没有你名字的时候，它的返回，你就可以小心了。
If your name is missing at the start of the response, treat it as a warning sign.


## 快速使用 | Quick start

它最大的优势是轻量且模型无关，任何支持系统提示词、自定义指令、项目规则或对话前缀的客户端都能用。代价是它依赖模型的指令遵循能力，平台优先级不同会导致效果波动；全局注入也会作用于简单对话，所以提示词里保留了“简单任务可压缩篇幅，但保留关键判断、设计理由”的缓冲。另一个代价是它不替代项目级事实文档，仓库命令、目录结构和领域约束仍应放在项目自己的规则文件里。

核心只有一步：把 `Prompt.md` 的全文注入到你使用的 AI 工具，并把其中的 `{yourname}` 替换成你的名字或称呼。推荐注入位置如下表，优先选择“全局/自定义指令”而不是每次对话手动粘贴。

Its biggest strength: lightweight and model-agnostic. It works on any client supporting system prompts, custom instructions, project rules or conversation prefixes.
Caveats: it relies on instruction-following; platform rule priorities may change behavior. Since it is global, it also applies to trivial tasks, so the prompt includes a soft rule: keep answers concise for simple requests while retaining critical judgment and reasoning.
It does not replace project-specific documentation. Repository commands, folder layouts and domain constraints belong in your project’s own rule files.

One core step: inject the full content of `Prompt.md` into your AI tool and replace `{yourname}` with your name. Prefer global / custom instructions instead of pasting it every time.

| 使用环境 | 推荐注入位置 | 说明 |
|---|---|---|
| ChatGPT | Custom Instructions / 自定义指令 | 放全局，所有对话生效 |
| Claude | Projects 自定义指令或系统提示词 | 项目内复用，避免每次粘贴 |
| Claude Code / Codex CLI | 全局规则或仓库 `AGENTS.md` / `CLAUDE.md` | 项目事实放仓库规则，协作元规则放全局 |
| Cursor | Rules for AI / 全局 Rules | 与项目 `.cursorrules` 分工使用 |
| 其他聊天客户端 | 系统提示词或首条消息前缀 | 若不支持系统层，就把 `Prompt.md` 作为固定前缀 |

| Client | Recommended injection place | Notes |
|---|---|---|
| ChatGPT | Custom Instructions | Global, applies to all chats |
| Claude | Project custom instructions or system prompt | Reusable within the project |
| Claude Code / Codex CLI | Global rules or repo `AGENTS.md` / `CLAUDE.md` | Project facts in repo rules, collaboration meta-rules globally |
| Cursor | AI Rules / global Rules | Separate from project `.cursorrules` |
| Other chat clients | System prompt or first-message prefix | Use as a fixed prefix if system prompts are unavailable |

如果客户端同时支持全局规则和项目规则，建议全局只放 `Prompt.md` 这类协作元规则，项目规则只写目录、命令、测试方式和领域约束。这样做的优势是元规则可跨项目复用，代价是两层规则冲突时需要明确优先级；建议约定项目事实优先于表达风格，正确性与安全优先于一切。

If your client supports both global and project rules: keep meta-rules like `Prompt.md` globally, and reserve project rules for folder structure, commands, tests and domain constraints.
This lets meta-rules travel across projects. Define a clear priority when they conflict: project facts override presentation style, and correctness & safety come first.
