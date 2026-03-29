# TypeScript/JavaScript 编码规则

## 命名规范

| 类型 | 风格 | 示例 |
|---|---|---|
| 函数/方法 | camelCase | `calculateTotal()` |
| 类/接口/类型 | PascalCase | `UserAccount` |
| 常量 | UPPER_SNAKE | `MAX_CONNECTIONS` |
| 私有属性 | _prefix 或 # | `_internalState` 或 `#internalState` |

## 类型定义

```typescript
// 优先使用 interface
interface User {
  id: number;
  name: string;
  email: string;
}

// 复杂类型用 type
type Result<T> =
  | { success: true; data: T }
  | { success: false; error: string };
```

## 空值处理

```typescript
// 使用可选链
const name = user?.profile?.name;

// 使用空值合并
const displayName = name ?? "匿名";

// 明确检查 null/undefined
if (value != null) {  // 同时排除 null 和 undefined
  ...
}
```

## 异步处理

```typescript
// 优先 async/await
async function fetchUser(id: number): Promise<User> {
  const response = await fetch(`/api/users/${id}`);
  if (!response.ok) {
    throw new Error(`获取用户失败: ${response.status}`);
  }
  return response.json();
}
```

## 禁止

- `var` 声明（使用 `const` 或 `let`）
- `any` 类型（使用 `unknown` 或具体类型）
- 隐式 `any`（开启 `noImplicitAny`）