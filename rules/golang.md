# Go 编码规则

## 命名规范

| 类型 | 风格 | 示例 |
|---|---|---|
| 导出函数/类型 | PascalCase | `CalculateTotal` |
| 私有函数/类型 | camelCase | `calculateTotal` |
| 常量 | PascalCase 或 UPPER_SNAKE | `MaxConnections` |
| 接口 | 动词+er | `Reader`, `Writer` |

## 错误处理

```go
// 立即处理错误
result, err := someFunction()
if err != nil {
    return fmt.Errorf("操作失败: %w", err)
}
```

## defer 使用

```go
// 资源清理使用 defer
file, err := os.Open("file.txt")
if err != nil {
    return err
}
defer file.Close()
```

## Context 传递

```go
// 第一个参数是 context
func ProcessUser(ctx context.Context, userID string) error {
    // ...
}
```

## 禁止

- 忽略错误 `_ = mayFail()`（除非明确不需要处理）
- panic 在业务代码中（只用于不可恢复的错误）
- 全局变量（除非必要）