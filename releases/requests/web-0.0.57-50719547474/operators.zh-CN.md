## 部署核对

- 本次仅发布 Web 单渠道 hotfix（`v0.0.57`），无数据库 schema 迁移，也不涉及移动端发版。
- 部署配置模板 `deploy/config.toml.tmpl`（及样例 `deploy/config.toml.example`）将主库 `[db.default]` 连接池由 `maxIdleConnections = 3` / `maxOpenConnections = 5` 调整为 `maxIdleConnections = 8` / `maxOpenConnections = 20`（`[db.file]` SQLite 保持 `3` / `5` 不变），随常规 Web 部署流程自动渲染生效；确认 PostgreSQL `max_connections` 余量充足（默认 100）。
- 上线后核验全站搜索、Wiki 导航与 `/courses` 课程目录并发响应正常，且不再因课程目录 2 并发硬限触发频繁 HTTP 503。
