# 论坛及附件共用 PostgreSQL

## Status

Accepted
Class: architecture

## Context and Problem Statement

附件使用独立文件库时，主库快照无法同时恢复正文引用、上传所有权和文件记录。测试库也无法执行线上使用的锁、约束、通知和迁移。

## Decision Drivers

- 在同一数据库验证部署、升级、回退和并发写入。
- 兼容既有附件 ID、私有对象存储和服务端权限检查。
- 开发库与可销毁的测试库分开。

## Considered Options

- 保留[主库与文件库分离](0001-postgresql-primary-database.md)。
- 强制所有文件迁入对象存储。
- PostgreSQL 统一保存元数据和本地字节，允许私有对象存储。

## Decision Outcome

采用第三项。服务端开发、测试和运行都使用 PostgreSQL 16+。文件元数据与主库一起迁移和备份。私有对象存储保留独立的生命周期，本地文件使用 bytea。离线工具只读旧快照，客户端本地缓存独立。

## Pros and Cons of the Options

- 分库减少历史附件迁移工作，代价是双份恢复流程和测试差异。
- 强制对象存储减小数据库体积，代价是本地启动与灾备均依赖外部对象服务。
- 统一 PostgreSQL 可以用同一份快照恢复文件记录与引用。开发环境需要数据库，保留本地字节也会增大 WAL 和备份。

## Links

- [原数据库决策](0001-postgresql-primary-database.md)
- [离线迁移与校验](../operations/academy.md)
- [对象存储](../operations/object-storage.md)
