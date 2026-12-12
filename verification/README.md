# 有限域契约验证

- 实现提交 `44a7974fd36bd0f63125153b71cce6bf8df47523`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为按字节平衡分裂严格有序的二进制叶节点，每侧至少两个键。批量写出小端 bbolt v2 布局的独立文件，固定 key 桶、4096 字节页、最多一层分支和溢出页，尾附 SHA-256。最多 128 键，每键 1 至 128 字节，值至多 16 KiB。按路径检查索引与校验和，仅用于本库生成的可信离线文件。无通用 bbolt 导入、原地更新、并发事务或完整 etcd 恢复。 新增离线扫描实际 bbolt v2 快照顶层桶，校验双元页、分支、内联和溢出页。修复非末分组再次分裂丢失尾部的问题。
- [独立判据及枚举](model.k) 生成 1419 个观察值，期望为真的有 571 个，为假的有 848 个。
- 输入边界为九种条数、五个长值位置与三种键序条件，独立最小化左右载荷差，核对分隔键、并列取最左与输出保持。临时文件另测多级查找、跨页值、随机中断重开、损坏和拒绝更新。未穷举任意树和物理掉电。 保留 5c66c8f 的 135 项。两组 Cases 各增加 1028 项。8 种记录数量与 64 种分隔键、引用、叶偏移、溢出及元页故障组合。另有 0–128 个等长键和 4、5、16、32 四种每组上限，逐项检查完整回读。未证明任意布局、其他桶和空闲列表的一致性。 保留 0e6f790 的 1163 项，增加 256 项双元页事务编号组合，含导出奇数事务、校验失败和根页越界。
- 契约文件 SHA-256 为 `7a1d9ed2486df2f10637bc92344e5a94375ffbdd544645ae5771e14d4656552f`。

## 结果

```text
states: 2837 generated, 1419 distinct, 0 left on queue, depth 2
actions (times enabled): Done=1418 Evaluate=1418
VERDICT: PASS
states: 2839 generated, 1420 distinct, 0 left on queue, depth 2
actions (times enabled): Done=1419 Evaluate=1419
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `tx < 0 || root == free` 改为 `tx < 0 || (tx & 1) != id || root == free` 后，第 1195 号观察值出现反例。预期 1，实际 0，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
