# MCP tools/call → CLC authorization projection（2026-12-23）

授权侧投影探针：把 MCP `tools/call` 请求映射为 `std/mcp-v1:tools:call`
操作，并用 `std/mcp-v1` 的 grant 参数求值。

不是 conformance 套件；它展示哪些 MCP 语义能由 CLC 表达，哪些必须留在
carrier/gateway。

## 映射

| MCP | CLC | 说明 |
|---|---|---|
| `tools/call` + `params.name` | Operation `std/mcp-v1:tools:call`，`params.tools = <tool>` | grant 的 `tools` 是枚举 allowlist |
| 请求速率 | `params.max_requests_per_minute` | CLC 只比较静态上界；时间窗口由 carrier 执行 |
| `params.arguments` | — | `tool_args.path_prefixes` 的路径边界语义由 carrier 执行 |
| 其他 MCP 方法 | — | `initialize`/`ping`/`tools/list` 是 carrier routing |

## 实跑（`out-probe.txt`，4/4 PASS）

| case | 场景 | 结果 |
|---|---|---|
| MCP-001 | `read_file` 在 allowlist | allow |
| MCP-002 | `bash` 不在 allowlist | deny / `not_in_enum` |
| MCP-003 | 速率 20 > grant 10 | deny / `params_exceed_grant` |
| MCP-004 | 缺少 tool name | deny / `not_in_enum` |

运行：

```sh
(cd ../register && go run ./cmd/mcp-projection-probe)
```
