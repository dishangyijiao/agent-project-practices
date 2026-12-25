# AI 应用确定性离线评测门禁实现细则

## 1. 为什么把离线评测与真实模型抽测拆成两条流水线？

直接在每次 PR 的 CI 里调用真实在线大模型存在三大致命问题：

1. **不可复现**：同一组用例今天过、明天因为模型服务端波动挂掉，工程师很快会失去对 CI 红灯的信任；
2. **账单与限频风险**：高频提交 PR 或并发重跑会迅速消耗 API 额度并触发上游 `429`；
3. **凭据暴露面大**：PR 流水线需要注入生产/付费 API Key，增加密钥泄露风险。

标准解耦方案：

| 流水线 | 触发方式 | 模型后端 | 职责 |
| --- | --- | --- | --- |
| **CI 离线评测门禁**（如 `ai-evals-ci.yml`） | PR 修改 Prompt / 检索 / AI 服务 / 共享契约时自动触发 | 确定性 Mock / 录制回放桩（`--mock --gate`） | 验证意图路由、工具调用参数、PII 脱敏、No-Fabrication、Schema 校验、成本计算与指标不低于 `baseline.json` |
| **真实模型质量巡检** | 手动 `workflow_dispatch` 或每周定时触发 | 真实测试 API Key（受限于独立预算额度） | 抽样评估真实推理质量、响应延迟与新模型版本切换对比，人工评审后再更新 `baseline.json` |

---

## 2. 离线评测门禁的最小闭环实现

1. **数据与断言分离**：将测试场景固化为版本化用例集（例如 `evals/cases/*.json`），每条用例明确声明输入上下文、期望意图/工具调用序列、禁出现词（如未脱敏 PII、编造数值）与必备断言。
2. **门禁比对算法**：跑完评测集后生成当次报告（如 `eval_report.json`），与 `eval/baseline.json` 逐项比较：
   - 任何核心率（`schema_valid_rate`、`refusal_accuracy`、`pii_scrub_rate`、`no_fabrication_rate`）低于基线阈值，直接退出码 `1`；
   - 严禁为了过 CI 在同一个功能 PR 里顺手调低 `baseline.json` 阈值（由 Code Review 与架构守卫重点把关）。
3. **高覆盖率兜底**：评测服务与指标计算逻辑本身也需具备独立单元测试，防止评测脚本自身出错导致「假绿灯」。

---

## 3. 多厂商凭据隔离属性测试范式

调用外部 CLI 或子进程工具前，构造 `build_safe_subprocess_env(base_env, target_provider)`，并配套 500 轮固定种子属性测试：

```python
# 示例：固定种子随机脏环境，断言非目标厂商密钥零透传
def test_env_guard_zero_cross_provider_leak():
    rng = random.Random(20260101)
    providers = {
        "claude": ("ANTHROPIC_API_KEY",),
        "codex": ("OPENAI_API_KEY",),
        "gemini": ("GEMINI_API_KEY", "GOOGLE_API_KEY"),
        "kimi": ("MOONSHOT_API_KEY", "KIMI_API_KEY"),
        "qwen": ("DASHSCOPE_API_KEY", "QWEN_API_KEY"),
    }
    generic_secrets = ("CLOUDFLARE_API_TOKEN", "SENTRY_AUTH_TOKEN", "AWS_SECRET_ACCESS_KEY")
    for _ in range(500):
        target = rng.choice(list(providers))
        dirty_env = {"PATH": "/usr/bin"}
        for keys in providers.values():
            for k in keys:
                dirty_env[k] = f"secret-{rng.randint(1000, 9999)}"
        for k in generic_secrets:
            dirty_env[k] = f"cloud-{rng.randint(1000, 9999)}"
        safe = build_safe_subprocess_env(dirty_env, target)
        for p, keys in providers.items():
            if p != target:
                for k in keys:
                    assert k not in safe
        for k in generic_secrets:
            assert k not in safe
```

---

## 4. PII 脱敏与计费防御边界清单

- **手机号脱敏**：正则必须同时覆盖裸 11 位与可选国际区号前缀（如 `(?<!\d)(?:\+?86[-\s]?)?1[3-9]\d{9}(?!\d)`），同时用 500 轮随机样本断言：
  - 所有带 `+86`、`86-`、`+86 ` 前缀的手机号 100% 脱敏；
  - 15–18 位纯数字订单号/流水号完整保留，不被误伤；
  - 截断后的审计文本同样满足零原始手机号/邮箱/微信号残留且长度 `<= MAX_CHARS`。
- **单价解析防御**：对 `Decimal` 单价显式检查 `price.is_finite() and price >= 0`，杜绝环境变量被误填 `NaN`、`Infinity` 或 `sNaN` 时在计费乘法处抛出未捕获 `InvalidOperation`。
