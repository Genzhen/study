# 团队编码标准

> 本标准对人和 AI 都适用。AI Agent（Writer）必须遵循这些规则，Checker 以此为审查依据。

## 核心规则

### 规则 1: 永远不要硬编码凭据

```python
# ❌ 错误
API_KEY = "sk-abc123def456"
db.connect("postgres://admin:password@localhost:5432/mydb")

# ✅ 正确
import os
API_KEY = os.environ["API_KEY"]
db.connect(os.environ["DATABASE_URL"])
```

### 规则 2: 永远不要吞掉异常

```python
# ❌ 错误 — 不知道出了什么问题
try:
    result = do_something()
except:
    pass

# ✅ 正确 — 记录错误，让调用者决定
try:
    result = do_something()
except SpecificError as e:
    logger.error(f"操作失败: {e}", exc_info=True)
    raise
```

### 规则 3: 函数不超过 50 行

```python
# ❌ 错误 — 一个函数做了太多事
def process_order(order):
    # 验证（20行）
    # 计算价格（30行）
    # 扣库存（15行）
    # 发通知（10行）
    # 记日志（10行）
    pass  # 共 85 行

# ✅ 正确 — 拆分为职责单一的函数
def process_order(order):
    validate_order(order)
    total = calculate_total(order)
    deduct_inventory(order.items)
    notify_customer(order.id, total)
    log_order(order, total)
```

### 规则 4: 类型标注必须完整

```python
# ❌ 错误
def get_user(id):
    user = db.query(id)
    return user

# ✅ 正确
def get_user(user_id: int) -> User | None:
    """根据 ID 获取用户，不存在则返回 None。"""
    return db.query(User, user_id)
```

### 规则 5: 错误信息要说清楚哪里出了什么错

```python
# ❌ 错误
raise ValueError("Invalid input")

# ✅ 正确
raise ValueError(
    f"用户年龄不能为负数: age={age}, user_id={user_id}"
)
```

### 规则 6: 魔法数字提取为常量

```python
# ❌ 错误
if attempts > 3:
    lock_account(user)
if timeout > 30000:
    retry()

# ✅ 正确
MAX_LOGIN_ATTEMPTS = 3
REQUEST_TIMEOUT_MS = 30_000

if attempts > MAX_LOGIN_ATTEMPTS:
    lock_account(user)
if timeout > REQUEST_TIMEOUT_MS:
    retry()
```

### 规则 7: 测试覆盖核心路径

```python
# ❌ 错误 — 测试无关紧要的东西
def test_variable_name():
    assert user.name == "test"  # 无意义的测试

# ✅ 正确 — 测试行为和边界
def test_get_user_returns_none_for_nonexistent_id():
    result = get_user(user_id=99999)
    assert result is None

def test_get_user_raises_for_negative_id():
    with pytest.raises(ValueError, match="不能为负数"):
        get_user(user_id=-1)
```

### 规则 8: 提交信息要说清"为什么"

```
# ❌ 错误
fix bug
update code
WIP

# ✅ 正确
fix: 修复用户年龄为负数时计算总价溢出的问题
refactor: 提取价格计算逻辑为独立函数，减少 process_order 复杂度
feat: 添加订单超时自动取消功能
```

## 技术栈特定规则

### Python

- 使用 `pathlib` 替代 `os.path`
- 使用 f-string 替代 `.format()`
- 使用 `logging` 模块，不用 `print()`
- 数据模型用 `dataclass` 或 `pydantic`
- 异步代码使用 `asyncio`，不混用线程

### TypeScript

- 使用 `const` 优先，`let` 次之，禁止 `var`
- 使用 `interface` 定义对象形状
- 错误处理用 `Result<T, E>` 模式或 try-catch
- 使用 `zod` 验证外部输入
- 不使用 `any`，必要时用 `unknown`

### Go

- 错误必须检查，不使用 `_` 忽略
- 使用 `context.Context` 传递请求上下文
- 接口定义在使用方，不在实现方
- 使用 `errors.Is/As` 判断错误类型

## AI 生成代码的特殊规则

| 规则 | 说明 |
|---|---|
| 不要引入计划外的依赖 | 所有依赖必须事先在计划中声明 |
| 不要删除或修改现有测试 | 除非测试本身有 bug |
| 不要修改配置文件 | settings.json / .env 等需要人工确认 |
| 不要生成 mock 数据 | 使用真实的测试 fixture |
| 保持风格一致 | 新代码风格必须匹配现有代码 |
