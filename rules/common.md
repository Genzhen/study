# 通用编码规则

> 适用于所有编程语言的核心规则。

## 核心原则

### 1. 禁止硬编码凭据

```python
# 禁止
API_KEY = "sk-1234567890"

# 正确
import os
API_KEY = os.environ.get("API_KEY")
```

### 2. 错误必须处理

```python
# 禁止
result = risky_operation()  # 忽略可能的异常

# 正确
try:
    result = risky_operation()
except SpecificError as e:
    logger.error(f"操作失败: {e}")
    raise
```

### 3. 函数不超过 50 行

如果一个函数超过 50 行，考虑拆分。

### 4. 类型注解/声明

```python
# Python
def calculate_total(items: list[dict]) -> float:
    ...

# TypeScript
function calculateTotal(items: Item[]): number { ... }

# Go
func CalculateTotal(items []Item) float64 { ... }
```

### 5. 错误信息包含上下文

```python
# 禁止
raise ValueError("无效输入")

# 正确
raise ValueError(f"无效输入: user_id={user_id}, 期望正整数")
```

### 6. 提取魔法数字

```python
# 禁止
if age > 18:

# 正确
LEGAL_AGE = 18
if age > LEGAL_AGE:
```

### 7. 测试核心路径

每个公开函数至少有一个测试用例。

### 8. 提交信息解释 "为什么"

```
# 禁止
fix bug

# 正确
修复用户登录时的空指针异常

原因是用户对象可能为 None，需要添加空值检查。
```