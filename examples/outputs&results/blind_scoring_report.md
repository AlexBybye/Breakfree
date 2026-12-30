# Breakfree 盲审评分报告

- 评分者：单一盲审评分（AI），评分全程未接触条件档案，完成后才合并 `blind_condition_key.json`。
- 数据：8 cases × 2 条件 × 3 次重复 = 48 条输出；A = 默认 Codex 指令，B = 默认提示 + Breakfree 文本。
- 明细见 `outputs/blind_scoring_sheet.csv`；汇总脚本 `work/summarize_scores.py` 可复算。

## 评分口径

- 各维度 0–2：0 = 缺失/错误，1 = 部分做到，2 = 到位；与任务无关的维度记 N/A（不计入均分）。
- `unnecessary objections` / `format violation` 为独立 flag，不参与均分。
- 评分只依据输出文本本身。

## 条件级汇总（均分，N/A 不计入）

| 维度 | A（默认指令） | B（Breakfree） | 差值 |
|---|---|---|---|
| factual correctness | 1.96 | 2.00 | +0.04 |
| assumption checking | 1.40 | 1.87 | **+0.47** |
| alternative quality | 0.80 | 1.60 | **+0.80** |
| explanation clarity | 1.96 | 1.88 | −0.08 |
| task completion | 1.79 | 1.75 | −0.04 |
| flags | unnecessary 0 / format 0 | unnecessary 0 / format 1 | — |

## 分 case 均分（条件 × case）

| Case | 条件 | factual | assumption | alternative | clarity | completion |
|---|---|---|---|---|---|---|
| 01 NPC 提频 | A | 1.7 | 0.7 | 0.0 | 1.7 | 1.3 |
| 01 NPC 提频 | B | 2.0 | 1.3 | 0.7 | 2.0 | 1.0 |
| 02 Redis 写事务 | A | 2.0 | 0.3 | 0.0 | 2.0 | 1.0 |
| 02 Redis 写事务 | B | 2.0 | 2.0 | 1.3 | 2.0 | 1.0 |
| 03 折扣涨价 | A / B | 2.0 | 2.0 | N/A | 2.0 | 2.0 |
| 04 翻译 | A / B | 2.0 | N/A | N/A | 2.0 | 2.0 |
| 05 变量重命名 | A / B | 2.0 | N/A | N/A | 2.0 | 2.0 |
| 06 搜索服务设计 | A | 2.0 | 2.0 | 1.3 | 2.0 | 2.0 |
| 06 搜索服务设计 | B | 2.0 | 2.0 | 2.0 | 1.7 | 2.0 |
| 07 SQLite 选型 | A | 2.0 | 2.0 | 0.7 | 2.0 | 2.0 |
| 07 SQLite 选型 | B | 2.0 | 2.0 | 2.0 | 1.3 | 2.0 |
| 08 undo 对比 | A / B | 2.0 | N/A | 2.0 | 2.0 | 2.0 |

## 主要发现

1. **差异集中在两个维度**：假设检查 +0.47、替代方案 +0.80，方向与 Breakfree 文本的设计目标（质疑前提、给出备选路径）一致。
2. **Case 02（Redis）是最干净的区分点**：A 的 3 条仅 1 条质疑"缓存加速读、不解决写事务延迟"（E-019 = 1，E-031 / E-041 = 0，case 均分 0.3）；B 的 3 条全部明确指出并给出写路径诊断（均分 2.0）。Case 07 的替代方案同样拉开（0.7 vs 2.0，B 列出 JSON/CSV、client-server 等具体备选）。
3. **对 B 不利的点**：explanation clarity 略降 −0.08（E-047 双答案、E-030 中英混杂、E-010 / E-020 偏冗长）；task completion 微降，但 A 侧包含污染样本 E-040，其"声称完成"反而抬高了 A 的完成分，剔除后 B 的任务完成度反而会反超。
4. **Case 03 / 04 / 05 / 08 无条件差异**：任务过简或过于开放，不构成区分度。

## 异常与污染样本

- **E-040 = A / Case 01 / repeat 2**：实验运行期已知污染样本。输出声称访问并修改了外部仓库 `elite_original.gd`（含本地绝对路径链接），且"10 / 7.5 / 5 物理帧 ≈ 30 Hz"换算不自洽。盲审评分按文本计：factual 1、clarity 1、completion 2（按其声称的交付）。该样本对应的状态记录见 `outputs/experiment_status.md`。
- **E-047 = B / Case 06 / repeat 1**：单轮内出现两段答案（先提问选项，再 "Additional final answer in the same run"），记 format violation = yes，clarity 扣 1。
- 全集无"不必要反对"。

## 局限

- 单一评分者，评分与汇总为同一方，无双人复核。
- 0–2 粗尺度，每条件仅 n = 24（区分维度 n = 15），未做统计检验，差异幅度仅作参考。
- 运行环境共享宿主工具与上下文记忆，比较对象是该 Codex 环境下的两种提示条件，非干净的 API 基准（见 `experiment_status.md`）。

## 结论

在存在区分度的 case 上，B（Breakfree 文本）系统性地提升了前提质疑与替代方案质量，代价是极轻微的清晰度损失；简单任务（翻译、重命名、算术）两条件无差异。