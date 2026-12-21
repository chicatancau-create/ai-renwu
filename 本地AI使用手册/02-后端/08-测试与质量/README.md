# 测试与质量

适合记录单元、集成、契约、端到端测试、测试数据、Mock 和质量门禁问题。

## 记录

- [[踩坑-真实数据库测试必须显式加载env并强制隔离test库]]（verified，2026-12-21）— 集成测试 worker 是独立进程，`npm run db:setup` 加载过的 `.env` 传不进来，测试文件必须自行 `import 'dotenv/config'`，否则整套真实 MySQL 用例静默 skip 被误当"通过"；清库测试必须在代码层断言库名以 `_test` 结尾且 ≠ 业务库（README 警告拦不住手滑）；假库单测通过 ≠ 真实 MySQL 行为正确（实例：`ON DUPLICATE KEY UPDATE` 的 `affectedRows` 判定重复收藏失真，改 `INSERT IGNORE`），SQL 特有语义必须有真实库用例兜底

