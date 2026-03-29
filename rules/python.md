# Python 编码规则

## 命名规范

| 类型 | 风格 | 示例 |
|---|---|---|
| 函数/方法 | snake_case | `calculate_total()` |
| 类 | PascalCase | `UserAccount` |
| 常量 | UPPER_SNAKE | `MAX_CONNECTIONS` |
| 私有属性 | _leading_underscore | `_internal_state` |

## 类型注解

```python
from typing import Optional, List, Dict

def process_user(
    user_id: int,
    name: Optional[str] = None,
) -> Dict[str, any]:
    ...
```

## 错误处理

```python
# 使用具体异常
try:
    result = risky_operation()
except ConnectionError as e:
    logger.error(f"连接失败: {e}")
    raise ServiceUnavailableError("服务暂时不可用") from e
```

## 上下文管理器

```python
# 使用 with 管理资源
with open("file.txt") as f:
    content = f.read()
```

## 列表推导式

```python
# 简单转换可用推导式
squares = [x**2 for x in range(10)]

# 复杂逻辑用普通循环
results = []
for item in items:
    if item.is_valid():
        processed = complex_transform(item)
        results.append(processed)
```

## 禁止

- `from module import *`
- 裸 `except:` 语句
- 可变默认参数 `def f(x=[])`