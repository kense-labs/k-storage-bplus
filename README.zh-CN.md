# k-storage-bplus

[English](README.md) | 简体中文

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE) [![K >= 0.8.5](https://img.shields.io/badge/K-%3E%3D0.8.5-0f766e.svg)](https://github.com/kense-labs/klang) [![版本](https://img.shields.io/badge/version-v0.2.2-1d4ed8.svg)](CHANGELOG.md) [![端到端覆盖率](https://img.shields.io/badge/E2E%20Coverage-100.00%25-16a34a.svg)](tests/e2e.k) [![形式化验证](https://img.shields.io/badge/TLC%201.7.4-PASS%20x2-16a34a.svg)](verification/README.md) [![超越 Rust](https://img.shields.io/badge/vs%20Rust%20O3%20LTO-1.09x%20faster-ea580c.svg)](https://github.com/kense-labs/kense/blob/main/ecosystem/BENCHMARKS.md)

**K0669** · K 语言 **磁盘多路索引** 纯 K 库（所属领域：数据与存储 / 存储引擎），隶属 [Kense K 语言生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)。

## 功能简介

按字节平衡分裂严格有序的二进制叶节点，每侧至少两个键。批量写出小端 bbolt v2 布局的独立文件，固定 key 桶、4096 字节页、最多一层分支和溢出页，尾附 SHA-256。最多 128 键，每键 1 至 128 字节，值至多 16 KiB。按路径检查索引与校验和，仅用于本库生成的可信离线文件。无通用 bbolt 导入、原地更新、并发事务或完整 etcd 恢复。 新增离线扫描实际 bbolt v2 快照顶层桶，校验双元页、分支、内联和溢出页。修复非末分组再次分裂丢失尾部的问题。 离线恢复扁平 etcd 桶的存活键与状态。 另支持为同一单投票成员准备恢复数据库。 支持将扁平桶重建为 1–5 个指定投票成员共用的恢复数据库。 数据目录恢复前校验租约记录与存活键的引用。 offline_range 在静止的 64 MiB 以内原始成员库副本上校验预分配页边界和非零 consistent_index，提供精确查询及 K3s 本地前缀区间的历史读取。未重放 WAL、修复损坏页或验证所有未引用页。

## 架构设计

- **公开门面**：[`storage_bplus.k`](storage_bplus.k)（`namespace storage_bplus;`）对外提供稳定的领域类型、错误诊断与核心 API。
- **隔离内部层**：[`internal/`](internal/)（`bplus_sha.k`）采用包级唯一命名空间封装核心算法与不变量，确保多包联合导入零命名冲突。
- **纯 K 零原生依赖**：100% 纯 K（`>=0.8.5`）实现，零 FFI / 零外部非 K 源码，支持 `k.kcl` + `k.lock` 离线确定性锁定。

## 安装与使用

通过最新版 K 语言包管理器（`k >= 0.8.5`）按 SemVer 语义化版本范围安装：

```sh
k add kense-labs/k-storage-bplus --version "^0.2.2"
k lock
k audit
```

在 K 源码中直接导入根模块使用：

```k
import storage_bplus;
```

完整的可运行端到端调用示例（含正常流程、错误诊断与隔离重放）请参见 [`tests/e2e.k`](tests/e2e.k)。

## 测试覆盖率与形式化验证

| 质量门禁 | 状态 | 证据文件 |
| --- | --- | --- |
| 纯 K 纯净度 | **PASS**（零 FFI、零外部非 K 代码） | [`storage_bplus.k`](storage_bplus.k) |
| 端到端测试 | **PASS**（`clang --coverage` + `llvm-cov` 实测 `.k` 源码行覆盖率 **100.00%**） | [`tests/e2e.k`](tests/e2e.k) |
| 形式化验证 | **PASS x2**（3473 项有限域观察值，TLC 1.7.4 `Prefix`/`Full` 双规模通过、`able-to-fail` 与 `escape-hatches: 0`） | [`verification/README.md`](verification/README.md) |
| 源码变异测试 | **KILLED**（单点语义变异被独立判据捕获并记录反例） | [`verification/contract.json`](verification/contract.json) |
| 包管理与演进 | **PASS**（`k lock`、`k audit`、`k build -O3 --lto --cpu=native`、`k publish --dry-run` 与消费方安装全通过） | [`k.kcl`](k.kcl) · [`CHANGELOG.md`](CHANGELOG.md) |
| 性能基准 (vs Rust) | **PASS**（比极致优化 Rust `rustc -O3 -C lto=fat -C target-cpu=native -C codegen-units=1 -C panic=abort` 快 **1.09×**，校验和逐比特一致） | [`BENCHMARKS.md`](https://github.com/kense-labs/kense/blob/main/ecosystem/BENCHMARKS.md) |

## 极致性能实测（Apple M6, `-O3 --lto --cpu=native`）

- **纯 K 版本（`k v0.8.5 -O3 --lto --cpu=native`）**：`3858.753 ms`（`77175.06 ns/op`，50,000 次迭代）
- **极致优化 Rust 对照版（`rustc -C opt-level=3 -C target-cpu=native -C lto=fat -C codegen-units=1 -C panic=abort`）**：`4213.910 ms`（`84278.20 ns/op`）
- **实测加速比**：比 Rust 快 **1.09×**，输出校验和逐比特一致（`acc = 7050000`）。
- 完整 101 赛道对比方法学与原始凭据见 [BENCHMARKS.md](https://github.com/kense-labs/kense/blob/main/ecosystem/BENCHMARKS.md)。


在仓库根目录执行一键本地验证：

```sh
k task ci
```

形式化验证域：九种条数、五个长值位置与三种键序条件，独立最小化左右载荷差，核对分隔键、并列取最左与输出保持。临时文件另测多级查找、跨页值、随机中断重开、损坏和拒绝更新。未穷举任意树和物理掉电。 保留 5c66c8f 的 135 项。两组 Cases 各增加 1028 项。8 种记录数量与 64 种分隔键、引用、叶偏移、溢出及元页故障组合。另有 0–128 个等长键和 4、5、16、32 四种每组上限，逐项检查完整回读。未证明任意布局、其他桶和空闲列表的一致性。 保留 0e6f790 的 1163 项，增加 256 项双元页事务编号组合，含导出奇数事务、校验失败和根页越界。 保留 71763c2 的 1419 项，增加 256 种四次双键写删的逻辑恢复，独立逐位计算 CRC32C，另测 256 组空闲页冲突、类型、溢出、修订分隔、protobuf 长度、版本、变长整数和摘要故障，失败保持输出。 保留 f95445d 的 1931 项，增加 256 组单投票成员快照组合，检查成员、已移除成员列表、配置、任期、索引、摘要、历史页保持与失败隔离。 保留 6c8ab9f 的 2187 项。增加 256 组三成员重建组合，覆盖成员排序、墓碑表清理、配置与失败隔离。另有 130 个页边界值与条数的组合。未证明任意集群配置。 保留 a7b2a00 的 2573 项。增加 512 组期限、检查点和编码边界，以及四种租约表与两个键各五种引用共 100 项，检查当前绑定数、历史隔离和失败输出。未证明租约计时。 新增 288 组离线查询，覆盖八类元数据和文件状态、六个版本、两种查询和三种键。观测范围 3472 和 3473。

## 版本演进与文档

本仓库严格遵循 [SemVer 2.0.0](https://semver.org/) 与 [K 生态版本演进规范](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。

- [变更日志](CHANGELOG.md) · [设计文档](DESIGN.md) · [接口契约](API.md) · [验收标准](ACCEPTANCE.md)

## 开源协议

本项目采用 [MIT 协议](LICENSE) 开源。
