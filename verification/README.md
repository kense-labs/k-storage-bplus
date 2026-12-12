# 有限域契约验证

- 实现提交 `884c53cf487f3129bea1b0b9c56351d743aae101`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为按字节平衡分裂严格有序的二进制叶节点，每侧至少两个键。批量写出小端 bbolt v2 布局的独立文件，固定 key 桶、4096 字节页、最多一层分支和溢出页，尾附 SHA-256。最多 128 键，每键 1 至 128 字节，值至多 16 KiB。按路径检查索引与校验和，仅用于本库生成的可信离线文件。无通用 bbolt 导入、原地更新、并发事务或完整 etcd 恢复。
- [独立判据及枚举](model.k) 生成 135 个观察值，期望为真的有 35 个，为假的有 100 个。
- 输入边界为九种条数、五个长值位置与三种键序条件，独立最小化左右载荷差，核对分隔键、并列取最左与输出保持。临时文件另测多级查找、跨页值、随机中断重开、损坏和拒绝更新。未穷举任意树和物理掉电。
- 契约文件 SHA-256 为 `c933e8e66bdc2364737d61af218d80ed6b16d9cb8e66f2f08d3e8e316aa44b35`。

## 结果

```text
states: 269 generated, 135 distinct, 0 left on queue, depth 2
actions (times enabled): Done=134 Evaluate=134
VERDICT: PASS
states: 271 generated, 136 distinct, 0 left on queue, depth 2
actions (times enabled): Done=135 Evaluate=135
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `cost < best` 改为 `cost <= best` 后，第 51 号观察值出现反例。预期 1，实际 1，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
