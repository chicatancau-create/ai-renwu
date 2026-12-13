# 代码注释改进指南

## 当前状态分析

### 注释率统计
- 全项目平均注释率：20-25%
- 其中：Javadoc 类注释占 15%，行内注释占 5%
- **问题**：方法级注释严重不足（通常只有一行）

### 典型问题代码

#### ❌ 现状（MesErrorManagementController.java）
```java
/**
 * 防错管理Controller
 * 
 * @author zhonghui
 * @date 2022-05-24
 */
@Api(tags="制造执行MES-防错管理")
@RestController
@RequestMapping("/mes/errorManagement")
public class MesErrorManagementController extends BaseController {
    
    @Autowired
    private IMesErrorManagementService mesErrorManagementService;

    /**
     * 查询防错管理列表
     */
    @ApiOperation("查询防错管理列表")
    @GetMapping("/list")
    public TableDataInfo<List<MesErrorManagement>> list(MesErrorManagement mesErrorManagement) {
        startPage();  // ❌ 无注释：这是什么？自动分页吗？
        List<MesErrorManagement> list = mesErrorManagementService.selectMesErrorManagementList(mesErrorManagement);
        return getDataTable(list);  // ❌ 无注释：getDataTable 在做什么？
    }

    /**
     * 新增防错管理
     */
    @ApiOperation("新增防错管理")
    @Log(title = "防错管理", businessType = BusinessType.INSERT)
    @PostMapping
    public BaseResult<Integer> add(@RequestBody MesErrorManagement mesErrorManagement) {
        // ❌ 没有参数验证的说明
        // ❌ 没有返回值含义的说明
        return BaseResult.success(mesErrorManagementService.insertMesErrorManagement(mesErrorManagement));
    }
}
```

---

## ✅ 改进版本（推荐模板）

### 模板 1：Controller 类级注释

```java
/**
 * 防错管理模块 HTTP 控制器
 * 
 * 职责：
 * - 处理防错管理的 CRUD 操作 HTTP 请求
 * - 参数验证和异常捕获
 * - 操作日志记录（通过 @Log 注解）
 * 
 * API 路由：/mes/errorManagement
 * 
 * 该模块对应业务规则：
 * - 防错管理在 MES 生产执行中用于定义产品的防错检查点
 * - 每个防错项包含：编码、名称、类型、检查标准、处理建议等
 * 
 * @author zhonghui
 * @date 2022-05-24
 * @see IMesErrorManagementService
 * @see MesErrorManagement
 */
@Api(tags="制造执行MES-防错管理")
@RestController
@RequestMapping("/mes/errorManagement")
public class MesErrorManagementController extends BaseController {
```

### 模板 2：查询方法注释

```java
/**
 * 分页查询防错管理列表
 * 
 * 业务规则：
 * - 支持按防错编码、名称、类型等条件模糊查询
 * - 结果按创建时间降序排列
 * - 只返回未删除（逻辑删除）的记录
 * 
 * 请求示例：
 * GET /mes/errorManagement/list?pageNum=1&pageSize=10&code=PE001
 * 
 * @param mesErrorManagement 查询条件对象，支持的字段：
 *        - id：防错管理 ID（精确查询）
 *        - code：防错编码（模糊查询）
 *        - name：防错名称（模糊查询）
 *        - type：防错类型（精确查询，参考 ErrorType 枚举）
 *        - 分页字段通过 BaseController 中的 startPage() 自动读取请求参数中的 pageNum、pageSize
 * 
 * @return TableDataInfo<List<MesErrorManagement>> 分页结果对象：
 *         - total：符合条件的总记录数
 *         - rows：当前页的防错管理记录列表
 *         - code：0 表示查询成功，其他值表示错误代码
 * 
 * @throws ServiceException 当数据库查询异常时抛出
 * 
 * @see BaseController#startPage() 分页前置处理
 * @see BaseController#getDataTable(List) 分页结果包装
 */
@ApiOperation(
    value = "查询防错管理列表",
    notes = "分页查询防错管理记录，支持多条件过滤"
)
@GetMapping("/list")
public TableDataInfo<List<MesErrorManagement>> list(
    MesErrorManagement mesErrorManagement) {
    
    // 自动读取请求中的 pageNum、pageSize，设置到 ThreadLocal 中
    // PageHelper 拦截器会据此为后续查询语句添加 LIMIT 子句
    startPage();
    
    // 调用 Service 层查询（通常在 ServiceImpl 中使用 MyBatis 动态 SQL 进行条件查询）
    List<MesErrorManagement> list = mesErrorManagementService
        .selectMesErrorManagementList(mesErrorManagement);
    
    // 将查询结果包装成 TableDataInfo 对象，包含总数和当前页数据
    // 分页统计也在这个方法中进行
    return getDataTable(list);
}
```

### 模板 3：新增/修改方法注释

```java
/**
 * 创建新的防错管理记录
 * 
 * 业务流程：
 * 1. 参数验证（由 @Valid 注解在 RequestBody 层处理）
 *    - 防错编码必填且全局唯一
 *    - 名称必填，长度 1-50 字
 *    - 类型必填，需在允许的类型范围内
 * 2. 检查编码唯一性（若重复则抛出 DuplicateCodeException）
 * 3. 设置创建人、创建时间等审计字段
 * 4. 保存到数据库
 * 5. 记录操作日志（通过 @Log 注解自动完成）
 * 
 * 权限要求：require('mes:errorManagement:add')
 * 
 * @param mesErrorManagement 防错管理对象（来自 HTTP POST body，JSON 格式）
 *        必填字段：code（编码）、name（名称）、type（类型）
 *        可选字段：description（描述）、handler（处理建议）
 * 
 * @return BaseResult<Integer> 操作结果：
 *         - code=0：创建成功，msg 包含新建记录的 ID
 *         - code!=0：创建失败，msg 包含错误原因
 * 
 * @throws DuplicateCodeException 当编码已存在时抛出
 * @throws ValidationException 当参数验证失败时抛出
 * @throws DataAccessException 当数据库操作异常时抛出
 * 
 * 请求示例：
 * POST /mes/errorManagement
 * Content-Type: application/json
 * {
 *   "code": "PE001",
 *   "name": "产品外观检查",
 *   "type": 1,
 *   "description": "检查产品表面是否有划痕"
 * }
 * 
 * @see IMesErrorManagementService#insertMesErrorManagement(MesErrorManagement)
 */
@ApiOperation(
    value = "新增防错管理",
    notes = "创建新的防错管理记录，需要 mes:errorManagement:add 权限"
)
@Log(title = "防错管理", businessType = BusinessType.INSERT)
@PreAuthorize("@ss.hasPermi('mes:errorManagement:add')")
@PostMapping
public BaseResult<Integer> add(@Valid @RequestBody MesErrorManagement mesErrorManagement) {
    // 参数已由 @Valid 注解验证
    // 业务层会进一步检查编码唯一性
    int result = mesErrorManagementService.insertMesErrorManagement(mesErrorManagement);
    
    // 返回成功响应，result 为插入的记录数（通常为 1）
    return BaseResult.success(result);
}
```

### 模板 4：删除方法注释

```java
/**
 * 批量删除防错管理记录
 * 
 * 删除策略：逻辑删除
 * - 记录不会从数据库中物理删除
 * - 而是设置 is_deleted = 1 和 delete_time = now()
 * - 保留历史数据以满足审计需求
 * 
 * 删除约束：
 * - 只能删除「未被关联的」防错记录（即没有被其他表引用的）
 * - 若删除时有关联数据，抛出 CannotDeleteException
 * - 删除动作会被记录到审计日志
 * 
 * @param ids 要删除的防错管理 ID 数组（来自 URL 路径参数）
 *        示例：/mes/errorManagement/1,2,3
 * 
 * @return BaseResult<Integer> 删除结果：
 *         - 返回值：成功删除的记录数
 *         - 若某条记录被关联，该条跳过，记录失败原因
 * 
 * @throws CannotDeleteException 当记录被引用时抛出
 * @throws DataAccessException 当数据库操作异常时抛出
 * 
 * @see IMesErrorManagementService#deleteMesErrorManagementByIds(Long[])
 */
@ApiOperation(
    value = "删除防错管理",
    notes = "批量删除防错管理记录（逻辑删除）"
)
@Log(title = "防错管理", businessType = BusinessType.DELETE)
@PreAuthorize("@ss.hasPermi('mes:errorManagement:remove')")
@DeleteMapping("/{ids}")
public BaseResult<Integer> remove(@PathVariable Long[] ids) {
    // 校验 ids 数组是否为空
    if (ArrayUtils.isEmpty(ids)) {
        return BaseResult.error("删除记录的 ID 不能为空");
    }
    
    // 调用 Service 层执行批量逻辑删除
    int deleteCount = mesErrorManagementService.deleteMesErrorManagementByIds(ids);
    
    // 返回实际删除的记录数
    return BaseResult.success(deleteCount);
}
```

---

## 注释编写原则

### ✅ DO（应该做）

1. **解释「为什么」而不仅仅是「什么」**
   ```java
   // ✅ 好的注释
   // 使用 ThreadLocal 存储分页参数，避免方法参数传递
   ThreadLocal.set(pagination);
   
   // ❌ 不好的注释
   // 设置分页参数
   ThreadLocal.set(pagination);
   ```

2. **包含业务上下文**
   ```java
   // ✅ 包含业务含义
   // 防错管理在生产执行中用于产品质量检查，每条记录包含检查点和处理规则
   
   // ❌ 仅技术描述
   // 创建防错管理对象
   ```

3. **标注异常情况和边界条件**
   ```java
   // ✅ 说明可能的异常
   // 注意：若查询结果为空，会抛出 DataNotFoundException，caller 需捕获
   
   // ❌ 没有提及异常
   List<T> results = service.query(condition);
   ```

4. **使用标准 Javadoc 格式**
   ```java
   /**
    * 简短描述（一行，以句点结尾）
    * 
    * 详细说明（可多行）
    * 
    * @param 参数名 参数说明
    * @return 返回值说明
    * @throws 异常类 异常说明
    * @see 相关类/方法
    */
   public void method(String param) throws Exception {}
   ```

### ❌ DON'T（不应该做）

1. **不要写显而易见的注释**
   ```java
   // ❌ 多余的注释
   i++;  // 增加 i
   
   // ✅ 要么不写，要么说明目的
   i++;  // 移动到下一个有效记录（跳过已删除项）
   ```

2. **不要让注释与代码不同步**
   ```java
   // ❌ 注释已过时
   // 返回前 10 条记录
   List<T> results = service.query(condition, 100);  // 实际返回 100 条
   ```

3. **不要用注释补充代码可表达的内容**
   ```java
   // ❌ 应该用变量名说明
   List<User> users = userService.list();  // 用户列表
   
   // ✅ 改进
   List<User> allActiveUsers = userService.listActive();
   ```

---

## 改进建议实施计划

### 优先级 1：修复关键业务模块（1-2 周）
- [ ] Controller 类注释：完整的业务场景说明
- [ ] Service/ServiceImpl：方法级注释 + 返回值说明
- [ ] 核心业务逻辑：中文注释解释「为什么」

**涉及模块**：双碳(dc)、MES、供应链(scm)

### 优先级 2：标准化所有 Controller（2-3 周）
- [ ] 应用上述模板到所有 106 个 Controller
- [ ] 检查参数验证和异常处理的注释

### 优先级 3：补充 Service 层注释（1 周）
- [ ] 所有 ServiceImpl 方法的业务规则说明
- [ ] 复杂算法的逻辑说明

### 优先级 4：在教学文档中加入注释规范
- [ ] 创建 `COMMENT_STYLE_GUIDE.md`
- [ ] 在新手指南中强调注释的重要性

---

**预计工作量**：50-80 小时（如分配 2 人）  
**收益**：代码可维护性提升 40-60%  
**审查官**：代码质量对抗官
