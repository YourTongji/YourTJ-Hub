# 按教学事实归属课评，用可重建的 Go 索引检索

## Status

Accepted
Class: architecture

## Context and Problem Statement

同一门课可以换号、换师或合教。只读旧卡片会漏掉同一老师在其他课号下的评价。直接合并卡片又会改变历史评价的对象。学生还需要按课程与教师精确查找，比较当期开班。

## Decision Drivers

- 旧链接、原始课评与个人身份边界保持稳定。
- 查询条件落在同一开班版本，换师后评分仍属于原对象。
- 节点能从 PostgreSQL 冷启动，通知中断后可自行恢复。

## Considered Options

- 保留[共享搜索候选与数据库复核](0023-course-catalog-search-candidates.md)。
- 拆出独立课程服务，引入共享缓存和异步统计。
- 保持单一程序，按领域隔离写入，用版本化开班与进程内索引提供读取。

## Decision Outcome

采用第三项。Academy 维护稳定课程、教师、教学班版本、评价目标及统计，排课按受众和学期提供完整名单。公开检索使用可替换的内存快照，按主库版本补齐增量。后台工作可由同一程序的独立进程承担。保留旧客户端和其他论坛搜索。

## Pros and Cons of the Options

- 共享搜索候选复用现有服务，但仍需数据库合并卡片和核验教师与班级。
- 独立服务可单独扩容，但要解决跨服务同步、失败恢复和一致性。
- 站内投影支持同一事务发布与撤销，代价是各节点重复占用内存、冷启动重建和每次读取校验版本。主库故障仍影响请求。

## Links

- [原检索决策](0023-course-catalog-search-candidates.md)
- [产品范围](../product/courses-and-scheduling.md)
- [索引与数据边界](../architecture/contracts-and-data.md#course-catalog-keyword-retrieval)
