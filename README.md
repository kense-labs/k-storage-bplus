# k-storage-bplus

K0669 · 磁盘多路索引 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

按字节平衡分裂严格有序的二进制叶节点，每侧至少两个键。批量写出小端 bbolt v2 布局的独立文件，固定 key 桶、4096 字节页、最多一层分支和溢出页，尾附 SHA-256。最多 128 键，每键 1 至 128 字节，值至多 16 KiB。按路径检查索引与校验和，仅用于本库生成的可信离线文件。无通用 bbolt 导入、原地更新、并发事务或完整 etcd 恢复。 新增离线扫描实际 bbolt v2 快照顶层桶，校验双元页、分支、内联和溢出页。修复非末分组再次分裂丢失尾部的问题。

## 使用与验证

在消费项目运行 `k add kense-labs/k-storage-bplus` 和 `k lock`，然后在源码中使用 `import storage_bplus;`。

[实现](storage_bplus.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

九种条数、五个长值位置与三种键序条件，独立最小化左右载荷差，核对分隔键、并列取最左与输出保持。临时文件另测多级查找、跨页值、随机中断重开、损坏和拒绝更新。未穷举任意树和物理掉电。 保留 5c66c8f 的 135 项。两组 Cases 各增加 1028 项。8 种记录数量与 64 种分隔键、引用、叶偏移、溢出及元页故障组合。另有 0–128 个等长键和 4、5、16、32 四种每组上限，逐项检查完整回读。未证明任意布局、其他桶和空闲列表的一致性。 保留 0e6f790 的 1163 项，增加 256 项双元页事务编号组合，含导出奇数事务、校验失败和根页越界。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
