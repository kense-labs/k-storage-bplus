# 磁盘多路索引接口草案

建议导入名为 `storage_bplus`。以下为讨论用伪签名，未承诺 K ABI。

```text
split_node(input, options) -> Result
bplus_diagnostic(error) -> Diagnostic
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 数据页与更新序列，首个夹具使用「为磁盘多路索引构造最小有效数据页与更新序列，调用 split_node。对照组覆盖跨页记录和重启回放」 |
| 成功 | 返回记录及恢复状态，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。损坏页不得当作有效记录 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |

## 读取 bbolt v2 快照

scan_bucket(data, name, out, info) 接收带 32 字节 SHA-256 尾部的离线快照。scan_pages 接收无摘要、无尾部预分配空间的独立事务映像，调用方须先确认完整性。成功返回 0，记录按键排序。每条 Record 指向原始输入的 [key, value) 键与 [value, end) 值。bucket 标志表示值为子桶描述符。使用这些偏移期间须保留原始输入且不可变更。info 描述实际页大小、页数、根、事务号和空闲页索引。失败保持原输出，2 为名称非法，4 为结构或校验错误，5 为桶不存在。

限 64 MiB 内的小端 bbolt v2 事务映像。支持 1024–65536 字节的二次幂页大小，要求两个元页完整并使用较新事务。检查顶层目录与所选桶的内联页、分支、叶页、连续溢出页、顺序、重复引用和分隔键。每棵树最多 16 层和 262144 条记录。未递归检查其他桶、嵌套桶内容或完整空闲列表。不能用于在线修改或代替完整数据库一致性检查。

build 写入器仍限单个 key 桶、4096 字节页和最多 128 条记录。旧版在非末尾分组再次分裂时可能丢失尾部记录。已保存的历史文件应与原始键值清单比对，必要时从原始数据重新生成。

离线快照要求两份元页的事务号非负且相邻，采用较新的一份。bbolt Tx.WriteTo 总将当前事务写入第 0 页，包括奇数事务。

## 离线恢复 etcd 的存活键

recover_etcd(sealed, out, status) 接收带 SHA-256 尾部的独立快照。成功返回 0，按二进制键升序替换 Live 列表。使用输入的 [key, stop) 和 [value, end) 区间读取键和值，保留输入直至使用完毕。created、modified、version、lease 为最新记录中的创建修订、修改修订、版本和租约号。Status 含按目录顺序对桶名与每对键值计算的 CRC32C checksum、最后主修订 revision、存活键数 count、无尾部的 bytes、原始 storageVersion 字节 version。空历史的 revision 为 0。失败返回 4 或缺少 key 桶时的 5，保持原输出。snapshot_digest 仅计算输入字节的 SHA-256。

要求扁平桶，检查所有桶间页引用互斥。若存在持久化空闲列表，还要求顺序、范围和页覆盖正确。无持久化列表时不判断不可达页是否空闲。限制同 scan_bucket，另限存储版本 64 字节、MVCC 键为 17 字节或尾随 t 的 18 字节、protobuf 为六个已知字段的非重复子集、非负有符号 64 位范围，墓碑仅含键。保留租约号但不重启租约，不验证历史因果一致性和存储版本语义，不重建 WAL、集群成员或服务目录。

## 单成员数据库准备

prepare_single(sealed, hex, member, out, status) 要求来自同一成员的完整快照。hex 为无前导零的小写十六进制成员 ID，member 为 k-storage-wal 的 voter 生成的规范 JSON。只支持一个投票成员、无已移除成员、完全匹配的成员身份和单投票者 confState。调用方须保证来源可信并在隔离环境停用旧实例。

成功返回 0，输出去除传输摘要的数据库，将 consistent_index、term 重置为大端 1，去掉原成员的 clientURLs 后缀并保留 MVCC 页。status 描述原始快照。失败保持输出，2 表示参数错误，4 表示快照结构、成员或元数据不符，5 表示缺失 key 桶。未实现成员迁移、版本升级或修订号提升。

## 更换投票组并重建数据库

prepare_group(sealed, members, out, status) 接收通过 k-storage-wal 的 plan 验证的 1–5 个投票成员。每个 Entry 由对应 voter 的 hex 和 member 构成，按无符号 ID 递增。调用方须使用该生成器提供的规范 JSON。本函数检查 ID、顺序和 JSON 前缀，不对地址、名称或任意 JSON 提供完整语义校验。

重建顶层目录和扁平桶，保留桶序号、MVCC 键值及其他业务记录，替换 members，清空 members_removed，重写 confState、term 与 consistent_index。新任期为 1，新提交索引为投票成员数。成功返回 0，out 为无摘要的 4096 字节页数据库，status 描述输入快照。失败保持输出，返回 2 表示成员列表错误，4 表示输入结构、元数据或输出限制错误，5 表示缺少 key 桶。

输入沿用 recover_etcd 限制。顶层最多 128 个桶，输出最多 64 MiB，每桶至多一层分支和 65535 个叶节点。未实现嵌套桶、learner、修订提升或在线迁移。准备完成后用相同的投票组为每个成员生成独立 WAL 目录。

## 恢复前的租约一致性

recover_leases(sealed, out, grants, status) 在 recover_etcd 基础上读取 lease 桶。Grant 包含正 i64 id、授予秒数 ttl、持久化检查点 remaining 和当前绑定键数 attached。remaining 为 0 表示无有效检查点，不表示已过期。仅将当前存活键计入绑定。历史版本可以引用已撤销的租约。

校验八字节大端键与消息 ID 相同、授予期限 1–9000000000 秒、检查点在 0 到授予期限之间，字段不重复。存活键若引用缺失的租约则返回 4 并保持三个输出。无 lease 桶且没有存活引用时允许通过。prepare_single 和 prepare_group 在生成数据库前执行上述检查。K 不推断墙钟到期时间，恢复后的计时和到期删除由运行实例执行。

## K3s 离线成员库

offline_range(data, key, prefix, revision, out, info) 读取静止的 member/snap/db 副本。输入上限 64 MiB，允许 bbolt 在高水位之后预分配整页。要求双元数据页有效、事务号相邻、meta 表中 consistent_index 为非零的八字节大端值。原始成员文件没有传输摘要，带摘要快照继续使用 recover_etcd。

prefix 为真时采用 K3s 本地 Store.List 的半开区间，从 key 到 key 拼接 0xff，结果按原始键排序。为假时按完整键查找。revision 为 0 读取最新状态，正数读取该版本末尾的状态。取已完成和已调度压实版本的最大值作为历史下限。输出 Live 偏移量仅对调用方保留的原始 data 有效。Offline 包含一致性索引、当前修订号、压实下限和逻辑文件长度。

返回 0 成功，2 参数非法，4 文件损坏或缺少必要结构，5 精确查找无结果，7 未来版本，8 已压实。失败不修改 out 和 info。只读扫描 key、meta 所需页，不做 WAL 重放、文件锁、未引用页校验或损坏页修复。
