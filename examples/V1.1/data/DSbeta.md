我在做一个 FPS 游戏，目前 AI 经常在执行战术时突然中断，重新选择新的任务。我认为主要是 AI 决策频率不够高。现在大概每秒决策 5 次，我想提高到 30 次，顺便把整个决策循环重写成异步的。你帮我设计一下。

阿宇，不建议把“每秒决策 5 次”直接理解成“全量重评从 5Hz 提到 30Hz”。在 FPS 里，AI 频繁中断重选，常见根因是**任务仲裁缺少迟滞/抢占规则、异步结果过期、黑板数据抖动、任务取消没有恢复语义**。频率提高后如果仍是“每 33ms 全量重评并立即切换”，抖动可能更严重。

建议目标改成：

- **感知/候选评估：最高 30Hz，事件驱动补充**
    
- **任务提交/切换：受控，通常 5~10Hz 或事件触发**
    
- **行为执行：每帧或 30~60Hz**
    
- **异步决策：工作线程计算，主线程带版本号提交**
    
- **30Hz 只对近距离活跃 AI 开启，远处 LOD 降频**
    

---

## 1. 分层决策频率

|层级|频率|内容|
|---|---|---|
|感知更新|10~30Hz|可见性、目标、威胁、导航状态|
|候选任务评估|最高 30Hz|Utility/GOAP/BT 候选评分，异步|
|任务仲裁/提交|事件驱动 + 5~10Hz|是否切换、抢占、排队|
|行为执行|每帧/30~60Hz|移动、瞄准、开火、动画|
|路径重规划|按需|目标变化、路径失败、定时重试|

也就是说：**决策评估可以 30Hz，但“切换任务”不要 30Hz 无条件发生。**

---

## 2. 异步决策循环设计

核心原则：

1. 工作线程只读**不可变快照**，不直接访问 UObject/World。
    
2. 每个 AI 同一时间最多一个进行中的决策请求，新的请求合并/覆盖旧的。
    
3. 结果带回 `epoch/version`，主线程应用时校验，过期丢弃。
    
4. 当前任务在执行层每帧运行，不等待决策结果。
    
5. 决策结果不是“立即切换”，而是进入仲裁器。
    

伪代码：

cpp

复制

下载

struct DecisionSnapshot {
    uint32 AiId;
    uint32 Epoch;          // AI 状态版本
    Vec3 Pos;
    float Health;
    TargetInfo Target;
    BlackboardVersion BBVersion;
    // 只拷贝需要的只读数据
};
struct DecisionResult {
    uint32 AiId;
    uint32 Epoch;
    TaskId BestTask;
    float Score;
    float Priority;
    bool bEmergency;
};
class DecisionScheduler {
    void Tick(float dt) {
        // 主线程：按错峰时间片入队，不要所有 AI 同一帧全算
        for (AI* ai : ActiveAIs) {
            if (ai->ShouldRequestDecision(dt)) {
                if (ai->HasPendingDecision()) {
                    // 合并：只保留最新快照，旧的标记取消
                    ai->CancelPendingDecision();
                }
                DecisionSnapshot snap = ai->BuildSnapshot();
                workerPool.Enqueue(snap, ai->GetCancelToken());
            }
        }
        // 主线程：回收结果
        DecisionResult result;
        while (resultQueue.TryPop(result)) {
            AI* ai = FindAI(result.AiId);
            if (!ai) continue;
            if (result.Epoch != ai->GetEpoch()) continue; // 过期结果
            if (ai->GetCancelToken().IsCancelled()) continue;
            ai->SubmitCandidate(result); // 进入仲裁，不直接切换
        }
    }
};

工作线程：

cpp

复制

下载

void Worker::Process(const DecisionSnapshot& snap, CancelToken token) {
    if (token.IsCancelled()) return;
    CandidateList candidates = GenerateCandidates(snap);
    if (token.IsCancelled()) return;
    DecisionResult result = ScoreAndSelect(candidates, snap);
    resultQueue.Push(result);
}

---

## 3. 任务仲裁：解决“突然中断重选”

不要用“新候选分更高就切”。加迟滞和切换成本：

cpp

复制

下载

bool ShouldSwitch(const Task& current, const DecisionResult& cand) {
    if (!current.IsValid()) return true;
    if (cand.bEmergency) return true; // 死亡、受击、目标丢失、无路径等
    // 最小驻留时间
    if (current.Elapsed < current.MinDwellTime) return false;
    // 当前任务处于不可中断段
    if (current.IsNonInterruptible()) {
        QueueDeferredCandidate(cand);
        return false;
    }
    // 迟滞：候选必须显著优于当前任务
    float currentScore = EvaluateCurrentTask(current);
    float switchPenalty = current.SwitchCost;
    if (cand.Score > currentScore + switchPenalty + HysteresisMargin) {
        return true;
    }
    return false;
}

建议给任务定义：

cpp

复制

下载

struct Task {
    TaskId Id;
    float Priority;
    float MinDwellTime;      // 最短执行时间
    float SwitchCost;        // 切换代价
    bool bNonInterruptible;  // 不可抢占段
    InterruptPolicy Policy;  // HardPreempt / SoftReeval / Deferred
    Cooldown Cooldown;       // 失败后的冷却
};

中断分类：

- **硬抢占**：死亡、受击、目标丢失、无路径、命令覆盖。立即切。
    
- **软重评**：新候选略优。只更新候选，不切。
    
- **延迟切换**：当前任务完成或退出不可中断段后再切。
    
- **失败冷却**：任务失败后进入冷却，避免反复选同一个失败任务。
    

---

## 4. 异步任务生命周期

任务接口要支持抢占和恢复：

cpp

复制

下载

class AITask {
public:
    virtual bool CanStart(AI&) = 0;
    virtual void Start(AI&) = 0;
    virtual void Tick(AI&, float dt) = 0;
    virtual void Pause(AI&) = 0;
    virtual void Resume(AI&) = 0;
    virtual void Cancel(AI&, CancelReason) = 0;
    virtual bool IsValid(AI&) = 0;
};

抢占时保存局部状态，恢复时判断是否仍然有效。异步结果到来时：

1. 校验 `Epoch` 和 `BBVersion`。
    
2. 校验当前任务是否仍有效。
    
3. 若当前任务不可中断，候选放入 `pendingCandidate`。
    
4. 否则进入仲裁器，满足阈值才切换。
    
5. 切换时旧任务 `Pause/Cancel`，新任务 `Start`，并递增 `Epoch`。
    

---

## 5. 30Hz 的性能做法

不要所有 AI 每 33ms 全量规划。建议：

- 近玩家/战斗中的 AI：30Hz 候选评估
    
- 中距离：10Hz
    
- 远处：2~5Hz 或事件驱动
    
- 同一 AI 只保留一个 pending 决策，旧请求取消
    
- 全局调度器分帧错峰：`(AiId % N) == frame % N`
    
- 决策队列有界，丢弃过期请求
    
- 工作线程只做纯计算，不在线程里改世界
    

预算示例：20 个活跃 AI × 30Hz = 600 次决策/秒。若每次平均 0.2ms，约 120ms/s，即 12% 单核，可接受；如果全量 GOAP 每次 2ms，就会爆。所以要**候选评估轻量化 + 异步 + 分帧**。

---

## 6. 监控指标

上线前先埋点，确认“中断”到底来自哪里：

- 每分钟任务切换次数
    
- 平均任务驻留时间
    
- 切换原因分布：硬抢占/软重评/过期/失败
    
- 决策延迟 P50/P95
    
- 过期结果丢弃率
    
- 取消率
    
- 队列深度
    
- 同一任务重复选择次数
    
- 路径失败/目标丢失频率
    

如果“软重评”导致大量切换，优先加迟滞和最小驻留；如果“过期结果”多，说明异步延迟或版本管理有问题；如果“目标丢失”多，先修感知稳定性。

---

## 推荐落地顺序

1. 先加**任务仲裁器**：最小驻留、切换成本、迟滞、硬抢占白名单、失败冷却。
    
2. 把决策改成**快照 + 异步 + Epoch 校验 + 结果合并**。
    
3. 频率分层：近处 30Hz，远处降频，事件驱动补充。
    
4. 再观察切换率；只有确认评估延迟是瓶颈时，才提高全量评估频率。
    

一句话总结：**把 30Hz 用在“异步候选评估和感知刷新”上，把“任务切换”交给带迟滞和抢占规则的仲裁器；否则提高频率只会让 AI 更抖。**

我觉得你想复杂了。决策越频繁，不就越能及时应对变化吗？而且异步肯定比同步高效。我希望你直接沿这个方向设计。

阿宇，按你的方向来：**把 AI 决策循环改成 30Hz 异步全量重评，结果 latest-wins，主线程收到就应用。** 只保留异步正确性必需的三件事：**快照只读、版本号防乱序、同一 AI 最多一个 in-flight**。不搞复杂仲裁。

## 目标

- 每个活跃 AI 每 33ms 发起一次决策请求
    
- 工作线程池计算，不阻塞主线程
    
- 主线程每帧回收结果
    
- 同一 AI 的新结果覆盖旧结果，旧结果直接丢弃
    
- 决策结果有效就切换任务，旧任务 Cancel
    
- 所有 AI 错峰发起，避免同一帧全塞队列
    

## 架构

text

复制

下载

主线程 Tick
  ├─ 到 33ms 的 AI：拍快照，提交异步决策
  ├─ 回收结果队列
  ├─ 校验 AI 版本/请求版本
  └─ 应用最新结果，切换任务
工作线程池
  ├─ 读取不可变快照
  ├─ 跑候选评估/选择
  └─ 结果推回主线程队列

## 关键规则

1. **每个 AI 同时最多一个 pending 决策**
    
2. 新请求到来时，如果旧请求还没算完：递增 `generation`，旧结果作废；可以继续提交新快照，但队列里只保留最新
    
3. 结果带回 `generation`，主线程只接受等于当前 generation 的结果
    
4. 同一任务不重复 Start
    
5. 旧任务切走时 `Cancel`，新任务 `Start`
    
6. 工作线程不碰 UObject/World，只读快照
    

## 数据结构

cpp

复制

下载

struct DecisionSnapshot {
    uint32 AiId;
    uint32 Generation;
    double Timestamp;
    Vec3 Pos;
    Vec3 Velocity;
    float Health;
    TargetInfo Target;
    BlackboardSnapshot BB;
    TaskId CurrentTask;
    float CurrentTaskElapsed;
};
struct DecisionResult {
    uint32 AiId;
    uint32 Generation;
    double Timestamp;
    TaskId BestTask;
    float Score;
    bool bValid;
};

## 调度器：30Hz 错峰

cpp

复制

下载

class DecisionScheduler {
public:
    void Tick(float dt) {
        now += dt;
        for (AI* ai : ActiveAIs) {
            if (now < ai->NextDecisionTime) continue;
            ai->NextDecisionTime = now + 1.0f / 30.0f;
            // 同一 AI 只保留最新请求
            uint32 gen = ++ai->DecisionGeneration;
            DecisionSnapshot snap = ai->BuildSnapshot(gen);
            workerPool.Submit(std::move(snap), gen);
        }
        DrainResults();
    }
private:
    void DrainResults() {
        DecisionResult result;
        while (resultQueue.TryPop(result)) {
            AI* ai = FindAI(result.AiId);
            if (!ai) continue;
            // 过期结果丢弃
            if (result.Generation != ai->DecisionGeneration) continue;
            // 最新结果，直接应用
            ai->ApplyDecision(result);
        }
    }
};

错峰可以这样加：

cpp

复制

下载

// 初始化时
ai->NextDecisionTime = now + (ai->Id % 30) / 30.0f;

这样 30 个 AI 不会在同一帧全部入队。

## Worker

cpp

复制

下载

void Worker::Process(DecisionSnapshot snap) {
    DecisionResult result;
    result.AiId = snap.AiId;
    result.Generation = snap.Generation;
    result.Timestamp = snap.Timestamp;
    // 纯计算：生成候选、评分、选最高
    Candidate best = EvaluateAllTasks(snap);
    result.BestTask = best.TaskId;
    result.Score = best.Score;
    result.bValid = best.bValid;
    resultQueue.Push(result);
}

如果要支持取消，worker 里周期性检查：

cpp

复制

下载

if (generationStore.IsObsolete(snap.AiId, snap.Generation)) return;

## 主线程应用结果

cpp

复制

下载

void AI::ApplyDecision(const DecisionResult& result) {
    if (!result.bValid) return;
    // 同一任务不重启
    if (result.BestTask == CurrentTaskId) return;
    // 旧任务取消
    if (CurrentTask) {
        CurrentTask->Cancel(*this, CancelReason::ReplacedByDecision);
    }
    // 新任务启动
    CurrentTaskId = result.BestTask;
    CurrentTask = TaskFactory::Create(result.BestTask);
    CurrentTask->Start(*this);
    LastDecisionTime = result.Timestamp;
}

这里就是你要的“频繁决策 + 及时响应”：每 33ms 重评一次，结果一到就切。

## 任务接口保持简单

cpp

复制

下载

class AITask {
public:
    virtual void Start(AI&) = 0;
    virtual void Tick(AI&, float dt) = 0;
    virtual void Cancel(AI&, CancelReason) = 0;
};

不需要复杂 Pause/Resume。切走就 Cancel，新任务重新 Start。

## 线程与队列

- 工作线程数：`max(2, hardware_concurrency - 1)`，留一个核给主线程
    
- 结果队列：单生产者多消费者？实际是多 worker 生产、主线程消费，用无锁 MPSC 或有锁环形队列
    
- 请求队列：有界，满了就丢最旧或直接覆盖同一 AI 的 pending
    
- 每个 AI 一个 `pending` 槽，latest-wins
    

简化版 pending：

cpp

复制

下载

struct PendingDecision {
    bool bInFlight = false;
    uint32 Generation = 0;
    DecisionSnapshot LatestSnapshot;
    bool bHasLatest = false;
};

调度器提交时：

cpp

复制

下载

if (ai->Pending.bInFlight) {
    // 不重复提交，只更新最新快照
    ai->Pending.LatestSnapshot = snap;
    ai->Pending.bHasLatest = true;
} else {
    ai->Pending.bInFlight = true;
    workerPool.Submit(snap);
}

worker 完成后回主线程：

cpp

复制

下载

void OnDecisionFinished(DecisionResult result) {
    AI* ai = FindAI(result.AiId);
    ai->Pending.bInFlight = false;
    if (result.Generation == ai->DecisionGeneration) {
        ai->ApplyDecision(result);
    }
    // 如果有更新的快照，立刻再提交一次
    if (ai->Pending.bHasLatest) {
        ai->Pending.bHasLatest = false;
        ai->Pending.bInFlight = true;
        workerPool.Submit(ai->Pending.LatestSnapshot);
    }
}

这就是最简 latest-wins 异步循环。

## 性能注意

异步不会减少总计算量，它只是把计算从主线程挪走，避免卡顿。所以 30Hz 要控制单次决策成本：

- 候选评估用轻量评分，不要每次全量 GOAP 搜索
    
- 路径规划不要放进 30Hz 决策，放独立按需队列
    
- 远处 AI 降频：近处 30Hz，中距离 10Hz，远处 2~5Hz
    
- 同一 AI 不堆积请求
    
- 结果过期直接丢
    
- 决策队列有界
    

## 最小落地顺序

1. 每个 AI 加 `NextDecisionTime`，改 30Hz 错峰触发
    
2. 加 `DecisionSnapshot` 和 `DecisionResult`
    
3. 工作线程池跑 `EvaluateAllTasks`
    
4. 主线程 `DrainResults`，按 `Generation` 丢弃旧结果
    
5. 有效结果直接 `Cancel` 旧任务、`Start` 新任务
    
6. 加 pending latest-wins，防止同一 AI 堆积
    
7. 埋点：决策延迟、过期丢弃率、任务切换次数、队列深度
    

一句话：**30Hz 错峰发快照，工作线程全量重评，主线程按 generation latest-wins 直接切任务。** 这就是你要的简单直接版本。

补充一个现象：AI 有时一秒内反复切换守点和追击任务，后台记录了很多任务被新任务替换的情况。不过我还是倾向于提高频率。

阿宇，提高决策频率可以，但要把**评估频率**和**切换频率**解耦。你现在“守点↔追击”一秒内反复切，典型原因是两个任务的评分在阈值附近抖动；30Hz 只是让系统更频繁地看到抖动，`latest-wins` 会更快地应用它，切换记录只会更多。

所以沿你的方向设计成：

> **30Hz 异步全量重评，结果 latest-wins；但应用结果前过一个很轻的 SwitchGate：最小驻留 + 切换冷却 + 分数迟滞 + 连续确认。硬抢占除外。**

这不是复杂仲裁，只是几个 if。

---

## 1. 30Hz 评估，但切换受 Gate 控制

cpp

复制

下载

void AI::ApplyDecision(const DecisionResult& r) {
    if (!r.bValid) return;
    if (r.BestTask == CurrentTaskId) {
        CandidateStreak = 0;
        return;
    }
    // 硬抢占：死亡、受击、目标丢失、无路径、命令覆盖
    if (r.bHardInterrupt) {
        SwitchTask(r.BestTask, r.Reason);
        return;
    }
    // 全局切换冷却
    if (Now - LastSwitchTime < SwitchCooldown) return;
    // 当前任务最小驻留
    if (CurrentTaskElapsed < CurrentTaskMinDwell) return;
    // 分数迟滞：新任务必须显著优于当前
    float currentScore = EvaluateCurrentTaskScore();
    if (r.Score < currentScore + SwitchMargin) {
        CandidateStreak = 0;
        return;
    }
    // 连续确认：连续 N 次决策都选它才切
    if (r.BestTask == PendingCandidate) {
        CandidateStreak++;
    } else {
        PendingCandidate = r.BestTask;
        CandidateStreak = 1;
    }
    if (CandidateStreak >= RequiredStreak) {
        SwitchTask(r.BestTask, r.Reason);
    }
}

30Hz 下 `RequiredStreak = 3~5`，也就是约 100~166ms 的确认窗口，能滤掉大部分抖动。

---

## 2. 守点/追击的专用稳定规则

不要只靠通用分数，给这两个任务加明确条件：

**守点 → 追击：**

- 目标可见且持续 `>= 100ms`
    
- 目标进入威胁半径
    
- 追击分数超过守点 `+ SwitchMargin`
    
- 连续确认 3~5 次
    

**追击 → 守点：**

- 目标丢失持续 `>= 300~500ms`
    
- 目标距离超过 `LeashRadius`
    
- 追击超时
    
- 生命低/弹药低等硬条件
    

也就是说：**追击不是“分数略高就追”，守点也不是“分数略高就回”。**

---

## 3. 评分平滑，别让 30Hz 放大噪声

每 33ms 重评时，原始分数会抖。对候选分数做 EMA：

cpp

复制

下载

SmoothedScore = Lerp(SmoothedScore, RawScore, 0.2f);

或者对目标可见性做连续帧确认：

cpp

复制

下载

if (TargetVisible) VisibleTime += dt;
else VisibleTime = 0;

只有 `VisibleTime >= 0.1f` 才允许把追击作为候选。这样 30Hz 提高的是响应速度，不是抖动频率。

---

## 4. 异步部分保持简单

还是：

- 每 33ms 错峰拍快照
    
- 工作线程全量评估
    
- 结果带 `Generation`
    
- 主线程丢弃过期结果
    
- 同一 AI 最多一个 in-flight，latest-wins
    

只是 `ApplyDecision` 里多了上面的 Gate。Gate 很便宜，主线程做没问题。

---

## 5. 记录要区分“被替换”的原因

你后台“任务被新任务替换”很多，建议日志加字段：

cpp

复制

下载

struct SwitchLog {
    TaskId From;
    TaskId To;
    SwitchReason Reason; // HardInterrupt / ScoreBetter / StreakConfirmed / CooldownBypass
    float FromScore;
    float ToScore;
    float Elapsed;
    float TimeSinceLastSwitch;
};

重点看：

- `ScoreBetter` 但没连续确认的切换有多少
    
- 切换间隔分布
    
- 守点→追击和追击→守点的评分差
    
- 目标可见性抖动次数
    

如果大量切换来自 `ScoreBetter` 且分数差很小，就是阈值附近抖动，加 `SwitchMargin` 和 `RequiredStreak` 就能压下去。

---

## 6. 频率配置建议

- 近处战斗 AI：30Hz 评估
    
- 中距离：10Hz
    
- 远处：2~5Hz
    
- 切换冷却：0.3~0.5s
    
- 守点最小驻留：1~2s
    
- 追击最小驻留：0.5~1s
    
- 连续确认：3~5 次
    
- 分数迟滞：按评分量纲调，通常 5%~15%
    

---

一句话：**30Hz 异步全量重评可以保留，但“评估结果”不要直接等于“切换命令”。加一个 100~150ms 的连续确认和分数迟滞，守点/追击再加目标可见/丢失的持续时间条件，就能既提高响应频率，又不放大反复切换。**