# 第五章中介、静态调节与有调节中介：配置与验收合同

本文是第五章三个家族（MED、MOD、MODMED）的配置字段与验收层次。路径用逻辑名称；
具体路径、哈希与比对数值保存在项目级证据目录，不写入可共享 skill。
通用方法不在此重写，按需链接：[路径分类与 a·b(W)](apim-paths.md)、
[效应提取与检验族](effect-extraction-and-testing-families.md)、
[GH5 精度与 BC 区间](source-data-and-bootstrap-precision.md)、
[整簇与逐行重抽样](finite-cluster-and-bootstrap-contracts.md)、
[出图前最小合同](display-producer-contracts.md)、
[调节分析禁止项](cfps-moderation-readback.md)、[合成验收](synthetic-acceptance.md)。

## 1. 先认清模型族

第五章是**单层**观测变量模型：一行一个夫妻—年度记录，交互项在 `DEFINE` 里由观测变量
相乘得到，不是 `XWITH` 潜变量交互，也不是 APIM 双人成对结构。因此
`apim_v2_model()` 的 2×2 成员循环不适用；生成走 MplusAutomation `[[init]]` 模板路线，
静态调节在 R 中拟合。

| 家族 | 实现 | 推断 | 第五章用途 |
|---|---|---|---|
| MOD 静态调节 | R `glm`（线性或 logit）+ `sandwich::vcovCL(cluster=家庭, type="HC0")` + `lmtest::coeftest` | 聚类稳健 Wald；p<0.1 起标记 | 交互项系数表 |
| MED 普通中介（连续） | Mplus `MODEL INDIRECT ... IND`，ML，`BOOTSTRAP=1000` | `CINTERVAL(BCBOOTSTRAP)`；保存抽样重算 BC | 线性乘积间接效应 |
| MED 普通中介（二值 M、Y） | Mplus 反事实分解：`MODEL CONSTRAINT` 由阈值与斜率写 TNIE/PNDE/TNDE/PNIE/TE | 同上 | 风险差尺度的 TNIE |
| MODMED 第二阶段 | M×W 进结果方程（不含 X×M×W）；条件间接效应与 IMM 写在 `MODEL CONSTRAINT` | 连续：BC；二值：保存抽样百分位 | 高低条件差值判据 |
| MODMED 多组 | `GROUPING` 两组，组内标签；`dimm`/`dint` = 两组 IMM / 交互系数之差 | BC | 生命周期组间差值 |

既有 Mplus 模型未声明 `CLUSTER`：其 bootstrap 是逐行重抽样，不能称为夫妻聚类稳健区间。
R 侧静态调节用聚类稳健协方差。两侧推断口径不同，表注必须分开写。

模板骨架（合成变量名，`NAMES` 与 `scripts/ch5_synthetic_data.R` 的列序一致）：

| 模板 | 结构 | 分组 |
|---|---|---|
| `assets/ch5/linear_mediation_template.txt` | 连续 X→M→Y，`IND` + `ind = a1*b1` | 全样本与两组各自 `USEOBSERVATIONS` |
| `assets/ch5/counterfactual_mediation_template.txt` | 二值 M、Y 的反事实分解 | 两组各自 `USEOBSERVATIONS` |
| `assets/ch5/moderated_mediation_mg_template.txt` | 连续 W 调节 b 路径，mean±SD 取值点 | `GROUPING` 多组，`dimm`/`dint` |
| `assets/ch5/moderated_mediation_cat_template.txt` | 三分类 W 效应编码（1,0）/（0,1）/（−1,−1），按子样本量加权平均 | 每个样本文件各自的子样本量常量 |

静态调节的 R 路线在 `scripts/ch5_moderation_route.R`：`ch5_moderation_spec()` 校验配置（未知键、缺列、
角色重叠、`focal` 必须为非空且无重复的列名字符向量、连续 W 必须给显式且有限的取值点、
分类 W 必须给完整且无重复的 `level_order`；可选 `moderator_labels` 必须完整映射取值键；
输入列名不得与内部 modw_effect1 等效应编码列冲突），`ch5_fit_moderation_spec()` 拟合，
`ch5_simple_slopes(m, level, covariance = "cluster_HC0")` 用含协方差项的 delta 法算简单斜率（logit 另给 OR）；`level` 必须显式给出，没有默认值，输出表带 `level` 列。`ch5_plot_simple_slopes()` 出图，y 轴标签写明置信水平（如 `95% CI`），并返回绘制数据。
合成合同核对：连续 W 的简单斜率等于把 W 平移到取值点后重拟合的主效应，三分类 W 的等于以该类为参照的处理编码重拟合，
SE 逐位一致；去掉协方差项的 SE 会被判错。

`focal` 支持一个列名或多个唯一列名。联合规格将每个焦点与连续 W 或全部分类效应码做完整交叉，
不需要在路线外预乘其他资源的交互列。斜率按 `focal` 配置顺序逐个输出，同一焦点内部按
`probes` / `level_order` 排序；新增 `focal` 列区分行，单焦点已有数值和类别值保持不变。

```r
spec <- list(outcome = "y", focal = c("x1", "x2", "x3"), moderator = "w",
             moderator_type = "categorical", controls = "control",
             family = "gaussian", cluster = "cluster", level_order = c(1, 3, 2),
             moderator_labels = c("1" = "甲组", "3" = "乙组", "2" = "参照组"))
m <- ch5_fit_moderation_spec(spec, data)
slopes <- ch5_simple_slopes(m, level = 0.95)
```

`moderator_labels` 是可选命名字符向量，键必须完整对应 `as.character(probes)` 或
`as.character(level_order)`，映射顺序不影响结果。只有显式传入才输出 `moderator_level`，
支持中文，不猜类别含义。分类调节另输出 `moderator_code`：按 `m$wterms` 顺序排列的完整
效应码向量，以逗号分隔字符串保存，便于 CSV 导出，例如三分类为 `1,0`、`0,1`、`-1,-1`。
`moderator_code` 始终是字符向量；二分类为 `"1"` / `"-1"`，默认 CSV 类型推断会将其转为整数。
保留字符型的读回合同为 `read.csv(file, colClasses = c(moderator_code = "character"))`，
不在效应码中添加引号前缀或其他显示字符来改变原码。
该字段表示数学编码；历史表中的 `Group 1` 等显示文字仍由调用方明确映射，不能当作效应码。
多焦点图的横轴同时显示焦点和类别标签；中文 PDF 使用 Cairo，机器仍需安装含目标字形的字体。

`ch5_simple_slopes(m, level, covariance = "cluster_HC0")` 默认继续使用拟合时的完整聚类 HC0
协方差矩阵。`covariance = "model"` 使用 `stats::vcov(m$fit)` 的纯普通模型协方差。
`covariance` 必须是单个非缺失字符值，精确等于这三种选项之一；前缀缩写和多值均报错。
另一个显式取值 `covariance = "historical_ch5"` 仅用于复现第五章历史 `results_*.csv` 的 SE：
分类调节使用完整普通协方差；连续调节保留普通交叉协方差，将选定参数的对角替换为聚类方差。
连续 W 的历史方差为 `V_cluster[X,X] + w^2 * V_cluster[XW,XW] + 2*w*V_model[X,XW]`。
每个 focal 按参数名分别对齐矩阵；输出的 `covariance` 列明确标记所选口径。
缺矩阵、缺参数、非有限方差或负斜率方差均报错，绝不静默回退或把负值截断为零。

历史混用源于锁定脚本读取不在模型框架中的 `fid`：返回 `NULL` 没有触发错误处理，随后退回
普通 `vcov(model)`；连续分支又从聚类系数表取主效应和交互项的标准误。
`historical_ch5` 原样保留这个历史 SE 缺陷，不能作为新的稳健推断口径；默认值和 `model` 均不受影响。
三种选项的 CI 始终使用显式 `level` 对应的正态分位数。历史文件使用正态分位数舍入至三位小数后的固定临界值，
需要逐字段复现历史 CI 时，应在调用方明确生成该展示列；协方差选项不悄悄改变区间规则。
SE 复现不等于所有历史展示字段已复现，原缺陷及逐项对照证据保留在私有验收目录。

这条路线只接收内存里的 `data.frame`，不读文件，也不认缺失码。文件读取和缺失码处理由调用方在上游完成：
按[换源合同](family-source-swap-contract.md)第 2 节逐列声明缺失码并转成 `NA`，钉住源文件 SHA-256，再把数据框传给
`ch5_moderation_spec()`。

## 2. 显式配置字段

下列是项目配置应具备的字段要求，不是可直接传给现有函数的 API。

| 配置部分 | 必填内容 | 生成前验收 |
|---|---|---|
| source | 数据文件、SHA256、编码、缺失码、行粒度、聚类键 | 文件身份；聚类键无缺失 |
| samples | 全样本与两个子样本的筛选规则；多组用 `GROUPING` 还是 `USEOBSERVATIONS` | 两种分组路线不混用；子样本行数与筛选规则一致 |
| roles | X、M、Y、W 的源列→模型名；连续或二值；资源基准方向（谁的资源、谁的结果） | 方向逐项写明，不靠文件名后缀推断 |
| centering | 连续变量中心化基准；份额变量的平移常数；中心化在拆样本前还是后 | 用当前样本重算并记录 |
| moderators | 连续 W 的取值点；三分类 W 的效应编码类别顺序与省略类 | 效应编码行向量逐类核对；取值点不是自动 ±SD 时写明来源 |
| controls | 每个方程的控制变量集合；按结果剔除的规则（例：某结果不进某组控制） | 剔除规则显式列出；联合规格与逐一规格的控制集合分别登记 |
| template | 模板文件 SHA、`[[init]]` 迭代器与范围、`name*`/`var*` 两套列表、`filename`、`outputDirectory` | 展开数 = 迭代器乘积；无未替换标签；每行 ≤ 90 字节 |
| constants | `MODEL CONSTRAINT` 中手填的 W 均值/标准差、子样本量等 | 由当前样本重算；与旧值并列记录 |
| run | `runModels` 的 `filefilter`、`PROCESSORS`、估计器、bootstrap 次数、是否有 SEED | 只跑登记的子集；`PROCESSORS` 视为规格，不为提速改动 |
| output | 隔离输出根、预期 `.out`/`.gh5` 清单、表图口径 | 不覆盖历史输出（`replaceOutfile` 不用 `"always"` 指向原目录） |

## 3. 模板与手填常量的陷阱

1. `name*` 进文件名，`var*` 进模型语句，同一下标同时索引两者。`readModels()` 按文件名
   拼路径读取时依赖 `name*`，改变量时两套列表都要改。只改一侧时每个 `.inp` 各自仍然自洽，
   错误只体现在文件名标签上：文件名写的是 ma，模型里却是 mb。所以要在模板层检查：
   `ch5_check_template_lists(template, labels)` 按同后缀、同迭代器把 `name*`/`var*` 成对，逐下标核对
   “标签 = labels[变量]”（`labels` 缺省表示标签与变量名相同）。原因代码有 `NAME_VAR_MISMATCH`、
   `VAR_NOT_IN_LABELS`、`NAME_VAR_LENGTH_MISMATCH`、`DUPLICATE_NAME_LABEL`（同一文件名，后一个模型覆盖前一个）、
   `NO_NAME_VAR_PAIRS`（找不到任何成对列表，防止检查空过）。
2. 同名模板在不同结果目录里字节可以不同：`[[init]]` 与常量段按家族、样本被手工改过。
   复现以每个结果目录内实际存在的模板为准，不按文件名合并。
3. 模板文件名里的 `1n`/`2n` 不可靠地表示调节变量类型；判断看 `namewv#wv` 的内容与有无
   `varwv1`/`varwv3` 两列。反事实模板没有 plot `type` 迭代器。
4. `MODEL CONSTRAINT` 里的 W 取值点、三分类子样本量是从 R 的描述统计手抄进模板的。
   换源或换样本时必须重算；`ch5_fill_template()` 会拒绝缺任何一个常量标签的填充，
   合成测试另核填入值等于当前样本的均值/标准差。
5. `outputDirectory` 与 R 侧工作目录必须一致；只改一侧会把 `.inp` 写到不存在的位置。
   `prepareMplusData()` 决定 DAT 列序，模板 `NAMES` 必须逐列一致。Mplus 按位置读自由格式 DAT，列序错了不报错。
   生成后对每个 `.inp` 跑 `ch5_check_inp_columns(inp, data, dat_file)`（`data` 是写 DAT 用的 data.frame）。它检查：
   - `NAMES` 与 DAT 的列集合、列序（`NAMES_DAT_SET_MISMATCH`、`NAMES_DAT_ORDER_MISMATCH`，按 Mplus 规则不分大小写）；
   - 读回 DAT，核字段数、行数和逐列内容（`DAT_FIELD_COUNT_MISMATCH`、`DAT_ROW_COUNT_MISMATCH`、`DAT_CONTENT_MISMATCH`）；
   - `DATA: FILE` 按 `.inp` 所在目录解析后必须就是这个 DAT，按路径判，不按文件名（`DATA_FILE_MISMATCH`）；
   - `USEVARIABLES`、`CATEGORICAL`、`USEOBSERVATIONS`、`GROUPING` 引用的变量都已声明；
   - `DEFINE` 支持单变量赋值 `target = expression;` 和 `IF (condition) THEN target = expression;`。
     条件与右侧引用都必须出现在 `NAMES` 或前序 `DEFINE`；本条核完引用后才登记 target，合法派生变量可进入
     `USEVARIABLES`。支持多行、嵌套括号、不分大小写和 `_MISSING` 常量；函数名只有作为调用时才免于变量声明检查。
     其余 DEFINE 命令（如 `CENTER`、`STANDARDIZE`、`DO`、`ELSE`）及残缺语句明确报
     `UNSUPPORTED_DEFINE_SYNTAX`，不静默跳过。此守卫核变量声明与上述语句形状，不替代完整表达式语法检查，
     也不证明条件赋值覆盖每一行。IF-THEN 与缺失常量写法见[官方 DEFINE 说明](https://www.statmodel.com/HTML_UG/chapter15v8.htm)；
   - 每行不超过 90 字节（`LINE_TOO_LONG`；`createModels()` 生成时会自己折行，手改 `.inp` 时容易超）。
   `NAMES` 用 `a-b` 简写时报 `UNSUPPORTED_LIST_SYNTAX`，请逐个列出变量名。失败时抛 `ch5_swap_error`，`reasons` 里列出全部原因代码。
6. Mplus 阈值在概率式中带负号：`P(Y=1)=1/(1+EXP(τ−βx))`。反事实分解照此写；
   `ch5_counterfactual_effects()` 与模板 `MODEL CONSTRAINT` 逐式求值一致，并对大样本模拟核对。

## 4. 区间与判据

- 普通中介与连续条件中介：用 `.gh5` 保存抽样按 BC 定义重算
  （`z0 = Φ⁻¹(#{θ* < θ̂}/B)`，分位 `Φ(2z0 + z_p)`，R `quantile(type=7)`）。抽样全在点估计
  同侧时 z0 无界，区间记 NA，不补值。
- 二值条件中介差值：保存抽样百分位区间。
- 差值判据三档：95% 区间排除零 / 仅 90% 排除零 / 90% 含零（论文显示为 ✓ ◐ ✗）。
  判据按未舍入区间判，不按印刷值判。
- 静态调节：`+`（附录显示为 †）p<0.1，`*`/`**`/`***` 为 0.05/0.01/0.001。
- 抽样数要逐模型读回：请求 1000 不等于完成 1000。完成数少于请求数记为降级；完成 0 次
  且报 SE 不可算的模型原样记录，不改成成功结果。
- `.out` 打印值为 3 位，论文附录的中介点估计与区间是保存抽样复核值（5 位，更小的非零数
  用科学计数）。比对按各自印刷精度的末位半单位判定，并以同一规则重新格式化核字符串；
  `−0.000` 这类负零格回到全精度核符号。

## 5. 换源 / 换变量步骤

1. 固定新源快照、角色映射、样本规则、中心化与效应编码，写配置文件并保存 SHA。
2. 按配置重算全部手填常量；生成一个最小代表 `.inp`，核 `NAMES`、`USEVARIABLES`、
   `CATEGORICAL`、`DEFINE`、分组语句与 `MODEL CONSTRAINT`。
3. 跑合成合同（`scripts/test_ch5_mediation_moderation_20261105.R`、`test_ch5_templates_extended_20261105.R`、`test_ch5_moderation_route_20261105.R`）；新规格先过合成，再在获准窗口用 `test_ch5_native_synthetic_20261105.R --run` 过原生合成，再进真实数据。
4. 在获准的计算窗口提交一次，隔离输出根；保留进程、版本、起止时间与输入输出 SHA。
5. `readModels()` 读回，区分正常终止、估计诊断与解析成功；由 `.gh5` 重算区间与判据。
6. 重出表图并绑定来源（模型、参数名、`.gh5` 语句下标、SHA）。

不要复制旧 `.out` 当新结果，不要因削弱显著性删控制变量，不要事后改 W 取值点。

## 6. 验收层次

- `TRANSFER_VERIFIED`：明确文件集合逐件字节一致。
- `ARCHIVED_READBACK_ONLY`：读回既有 `.out`/`.gh5` 并重算区间、重出表图，没有新引擎估计。
- `R_REESTIMATED`：R 侧模型在新环境重新拟合并逐格比对。
- `FRESH_REPLAY_COMPARED`：Mplus 新估计回执与对应数值比对完成；bootstrap 无 SEED 时只比点估计
  与打印精度区间的容差带，另列诊断。
- `MANUSCRIPT_ACCEPTED`：经项目明确采纳。

各层分别记录，不线性自动升级。第五章当前各层状态见 [第五章复现映射](chapter5-replay-map.md)。
本文件只描述已经从脚本、模板、输出和审计证据确认的逻辑；`scientific_closed=false`，
不把技术复现状态写成论文结论。

### MED 和 MODMED 的原生验收输入

在技能根目录执行 `python -B scripts/ch5_native_inputs.py --check` 可核验
[历史输入补件](../assets/ch5_native_inputs_20261215.json)。补件绑定 2026-11-15
原回执和收录该回执的 Git 版本 `178dd1e979c5` 中的四份模板。摘要按 LF 计算，
兼容完整 CRLF 检出。旧回执没有记录运行时的模板摘要，补件只能证明发布版本
中的文件对应关系。历史真实数据的版本差异和重估裁定继续保留。

下一轮原生验收在同一检出目录先后两次执行
`python -B scripts/ch5_native_inputs.py --prepare`，分别保存运行前和运行后的结果。
核对 `code_sha256` 中的三份 R 脚本和四份模板一致后，将这七项并入该轮的新回执，
同时保留其他套件的摘要。该命令仅读取输入文件，模型验收仍需独立的原生运行与核对记录。
